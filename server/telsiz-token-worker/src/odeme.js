// Mağaza satın alması doğrulama ve paket hakkı yazma (POST /purchase).
//
// İstek (uygulama): Authorization: Bearer <Firebase ID token>
//   {"platform": "ios", "productId": "umre_paketi_30g", "transactionId": "2000000..."}
//   {"platform": "android", "productId": "umre_paketi_30g", "purchaseToken": "..."}
// Yanıt: 200 {"paket": "umre", "paid_until": "2026-12-28T..Z", "already": false}
//
// 1. Kullanıcı: Firebase ID token (index.js doğrular) + yalnız bireysel (Google/Apple) oturum.
// 2. Satın alma Apple / Google'a SORULUR (uygulamanın gönderdiği veriye güvenilmez):
//    - iOS: App Store Server API GET /inApps/v1/transactions/{id} (önce canlı, yoksa sandbox).
//      appAccountToken == accountUuid(uid) olmalı (uygulama satın alırken gönderir).
//    - Android: Play Developer API purchases.products.get; obfuscatedExternalAccountId ==
//      accountHash(uid) olmalı.
// 3. Tek atomik Firestore yazımı (hizmet hesabıyla; kurallar uygulanmaz):
//    purchases/{platform_işlem} (YOKSA oluştur: aynı satın alma ikinci kez kullanılamaz)
//    + entitlements/{uid} (okunduğu sürümden beri değişmediyse; süre üstüne eklenir).
//    Aynı kişi aynı satın almayı tekrar gönderirse (ağ koptu, yeniden deneme) "already" döner.
//
// Gizliler (wrangler secret put): FIREBASE_SA_JSON, PLAY_SA_JSON, ASC_ISSUER_ID, ASC_KEY_ID,
// ASC_PRIVATE_KEY. Değişkenler: FIREBASE_PROJECT_ID, ANDROID_PACKAGE, IOS_BUNDLE_ID.

import { importPKCS8, SignJWT } from 'jose';
import {
  accountHash, accountUuid, checkAppleTransaction, checkPlayPurchase, nextEntitlement, PRODUCTS, purchaseDocId,
} from './odeme_kural.js';

const tokenCache = new Map();

/** Google hizmet hesabıyla OAuth erişim belirteci (önbellekli). */
export async function googleToken(saJson, scope) {
  const key = scope + '|' + saJson.length;
  const c = tokenCache.get(key);
  if (c && c.exp > Date.now() + 60000) return c.token;
  const sa = JSON.parse(saJson);
  const now = Math.floor(Date.now() / 1000);
  const assertion = await new SignJWT({ scope })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT', kid: sa.private_key_id })
    .setIssuer(sa.client_email)
    .setAudience(sa.token_uri ?? 'https://oauth2.googleapis.com/token')
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(await importPKCS8(sa.private_key, 'RS256'));
  const r = await fetch(sa.token_uri ?? 'https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
  });
  if (!r.ok) throw new Error(`google token ${r.status}`);
  const j = await r.json();
  tokenCache.set(key, { token: j.access_token, exp: Date.now() + (j.expires_in ?? 3600) * 1000 });
  return j.access_token;
}

// ------------------------------------------------------------------ Apple

async function appleJwt(env) {
  const now = Math.floor(Date.now() / 1000);
  return new SignJWT({ bid: env.IOS_BUNDLE_ID })
    .setProtectedHeader({ alg: 'ES256', kid: env.ASC_KEY_ID, typ: 'JWT' })
    .setIssuer(env.ASC_ISSUER_ID)
    .setAudience('appstoreconnect-v1')
    .setIssuedAt(now)
    .setExpirationTime(now + 1200)
    .sign(await importPKCS8(env.ASC_PRIVATE_KEY.replace(/\\n/g, '\n'), 'ES256'));
}

function decodeJws(jws) {
  const part = String(jws).split('.')[1];
  if (!part) return null;
  const b64 = part.replace(/-/g, '+').replace(/_/g, '/');
  return JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(b64), (c) => c.charCodeAt(0))));
}

async function appleTransaction(env, transactionId) {
  const jwt = await appleJwt(env);
  for (const host of ['https://api.storekit.itunes.apple.com', 'https://api.storekit-sandbox.itunes.apple.com']) {
    const r = await fetch(`${host}/inApps/v1/transactions/${encodeURIComponent(transactionId)}`, {
      headers: { authorization: `Bearer ${jwt}` },
    });
    if (r.status === 404) continue; // canlıda yoksa sandbox (TestFlight / inceleme)
    if (!r.ok) throw new Error(`apple ${r.status}`);
    const j = await r.json();
    return decodeJws(j.signedTransactionInfo);
  }
  return null;
}

// ------------------------------------------------------------------ Google Play

async function playPurchase(env, productId, purchaseToken) {
  const token = await googleToken(env.PLAY_SA_JSON, 'https://www.googleapis.com/auth/androidpublisher');
  const url = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${env.ANDROID_PACKAGE}`
    + `/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`;
  const r = await fetch(url, { headers: { authorization: `Bearer ${token}` } });
  if (r.status === 404 || r.status === 400 || r.status === 410) return null;
  if (!r.ok) throw new Error(`play ${r.status}`);
  return r.json();
}

// ------------------------------------------------------------------ Firestore (hizmet hesabı)

const fsBase = (env) => `https://firestore.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents`;
const docName = (env, path) => `projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents/${path}`;

async function fsToken(env) {
  return googleToken(env.FIREBASE_SA_JSON, 'https://www.googleapis.com/auth/datastore');
}

/** Belge (alanlar + updateTime) ya da null. */
async function fsGet(env, path) {
  const r = await fetch(`${fsBase(env)}/${path}`, { headers: { authorization: `Bearer ${await fsToken(env)}` } });
  if (r.status === 404) return null;
  if (!r.ok) throw new Error(`firestore get ${r.status}`);
  return r.json();
}

function readEntitlement(doc) {
  const f = doc?.fields;
  if (!f) return null;
  return {
    paket: f.paket?.stringValue ?? '',
    status: f.status?.stringValue ?? '',
    paidUntilMs: f.paid_until?.timestampValue ? Date.parse(f.paid_until.timestampValue) : 0,
  };
}

// ------------------------------------------------------------------ Uç nokta

const json = (status, body) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });

export async function handlePurchase(request, env, claims) {
  const provider = claims.firebase?.sign_in_provider;
  if (provider !== 'google.com' && provider !== 'apple.com') return json(403, { error: 'not_individual' });
  const uid = claims.sub;

  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'bad_body' });
  }
  const { platform, productId } = body ?? {};
  if (!PRODUCTS[productId]) return json(400, { error: 'unknown_product' });

  // 1) Mağazaya sor.
  let storeId;
  if (platform === 'ios') {
    if (!body.transactionId) return json(400, { error: 'no_transaction' });
    const tx = await appleTransaction(env, body.transactionId);
    const bad = checkAppleTransaction(tx, {
      bundleId: env.IOS_BUNDLE_ID, productId, appAccountToken: await accountUuid(uid),
    });
    if (bad) return json(bad === 'not_found' ? 404 : 403, { error: bad });
    storeId = tx.transactionId;
  } else if (platform === 'android') {
    if (!body.purchaseToken) return json(400, { error: 'no_token' });
    const p = await playPurchase(env, productId, body.purchaseToken);
    const bad = checkPlayPurchase(p, { accountId: await accountHash(uid) });
    if (bad) return json(bad === 'not_found' ? 404 : bad === 'pending' ? 202 : 403, { error: bad });
    storeId = p.orderId;
  } else {
    return json(400, { error: 'bad_platform' });
  }

  // 2) Aynı satın alma daha önce işlendi mi?
  const pid = purchaseDocId(platform, storeId);
  const prev = await fsGet(env, `purchases/${pid}`);
  const entDoc = await fsGet(env, `entitlements/${uid}`);
  const current = readEntitlement(entDoc);
  if (prev) {
    if (prev.fields?.uid?.stringValue !== uid) return json(409, { error: 'used_by_other' });
    return json(200, {
      paket: current?.paket ?? '', paid_until: current ? new Date(current.paidUntilMs).toISOString() : null, already: true,
    });
  }

  // 3) Yeni hak + atomik yazım.
  const next = nextEntitlement(current, productId, Date.now());
  if (!next.ok) return json(409, { error: next.reason });
  const until = new Date(next.paidUntilMs).toISOString();
  const writes = [
    {
      update: {
        name: docName(env, `purchases/${pid}`),
        fields: {
          uid: { stringValue: uid },
          platform: { stringValue: platform },
          product: { stringValue: productId },
          store_id: { stringValue: String(storeId) },
          paket: { stringValue: next.paket },
          paid_until: { timestampValue: until },
        },
      },
      currentDocument: { exists: false },
      updateTransforms: [{ fieldPath: 'created_at', setToServerValue: 'REQUEST_TIME' }],
    },
    {
      update: {
        name: docName(env, `entitlements/${uid}`),
        fields: {
          paket: { stringValue: next.paket },
          status: { stringValue: 'active' },
          paid_until: { timestampValue: until },
          source: { stringValue: platform === 'ios' ? 'app_store' : 'google_play' },
        },
      },
      // Okuduğumuzdan beri başka yazım olduysa (eşzamanlı iki satın alma) reddedilir; uygulama yeniden dener.
      currentDocument: entDoc ? { updateTime: entDoc.updateTime } : { exists: false },
      updateTransforms: [{ fieldPath: 'updated_at', setToServerValue: 'REQUEST_TIME' }],
    },
  ];
  const r = await fetch(`${fsBase(env)}:commit`, {
    method: 'POST',
    headers: { authorization: `Bearer ${await fsToken(env)}`, 'content-type': 'application/json' },
    body: JSON.stringify({ writes }),
  });
  if (r.status === 409 || r.status === 400) {
    const t = await r.text();
    if (/FAILED_PRECONDITION|ALREADY_EXISTS/.test(t)) return json(409, { error: 'retry' });
    throw new Error(`firestore commit ${r.status} ${t.slice(0, 200)}`);
  }
  if (!r.ok) throw new Error(`firestore commit ${r.status}`);
  return json(200, { paket: next.paket, paid_until: until, already: false });
}
