// Umre Rehberim telsiz token sunucusu (Cloudflare Worker).
//
// POST /purchase  mağaza satın almasını doğrular, paket hakkını yazar (src/odeme.js).
// POST /push/genel  süper adminin yazdığı genel bildirimi FCM ile herkese gönderir (src/push.js).
// POST /push/sos  açılan SOS uyarısını rehbere/acenteye FCM ile gönderir (src/sos_push.js).
// POST /token   Authorization: Bearer <Firebase ID token>   {"room": "...", "name": "..."}
//   → 200 {"token": "<LiveKit JWT>", "url": "wss://..."}
//
// 1. Firebase ID token'ı Google'ın açık anahtarlarıyla doğrular (iss/aud = proje).
// 2. Kullanıcının rolünü ve acentesini users/{uid} belgesinden okur. Firestore'a kullanıcının
//    KENDİ token'ıyla gider; kurallar kişinin kendi belgesini okumasına izin verir.
//    Hizmet hesabı anahtarı gerekmez.
// 3. Yetki (src/yetki.js): yönetici/rehber kendi acentesinin odasında yayıncı. Misafir dinleyici;
//    rehber ona söz verdiyse (telsiz/{id}.speaker_uid == uid) yalnız mikrofon yayınlayabilir.
// 4. LiveKit erişim token'ı üretir (HS256, 6 saat). LiveKit gizli anahtarı yalnız burada
//    (wrangler secret), uygulamaya hiç girmez.
//
// Gizliler: wrangler secret put LIVEKIT_API_KEY / LIVEKIT_API_SECRET
// Değişkenler (wrangler.toml): FIREBASE_PROJECT_ID, LIVEKIT_URL

import { createRemoteJWKSet, jwtVerify, SignJWT } from 'jose';
import { authorize, broadcastIdOf, checkBroadcast, cleanName, resolveRole } from './yetki.js';
import { googleToken, handlePurchase } from './odeme.js';
import { handleGenelPush } from './push.js';
import { handleSosPush } from './sos_push.js';

const JWKS = createRemoteJWKSet(
  new URL('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'),
);

const json = (status, body) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });

async function firestoreGet(env, idToken, path, raw = false) {
  const url = `https://firestore.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents/${path}`;
  const r = await fetch(url, { headers: { authorization: `Bearer ${idToken}` } });
  if (r.status === 404) return null;
  if (!r.ok) throw new Error(`firestore ${r.status}`);
  const doc = await r.json();
  if (raw) return doc;
  const out = {};
  for (const [k, v] of Object.entries(doc.fields ?? {})) {
    out[k] = v.stringValue ?? v.booleanValue ?? v.integerValue ?? null;
  }
  return out;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const yollar = ['/token', '/purchase', '/push/genel', '/push/sos'];
    if (!yollar.includes(url.pathname)) return json(404, { error: 'not_found' });
    if (request.method !== 'POST') return json(405, { error: 'method' });

    const auth = request.headers.get('authorization') ?? '';
    const idToken = auth.startsWith('Bearer ') ? auth.slice(7) : '';
    if (!idToken) return json(401, { error: 'no_token' });

    let claims;
    try {
      ({ payload: claims } = await jwtVerify(idToken, JWKS, {
        issuer: `https://securetoken.google.com/${env.FIREBASE_PROJECT_ID}`,
        audience: env.FIREBASE_PROJECT_ID,
      }));
    } catch {
      return json(401, { error: 'bad_token' });
    }
    const uid = claims.sub;
    if (!uid) return json(401, { error: 'bad_token' });

    if (url.pathname === '/purchase') {
      try {
        return await handlePurchase(request, env, claims);
      } catch (e) {
        console.error('purchase', e);
        return json(502, { error: 'upstream' });
      }
    }

    if (url.pathname === '/push/genel') {
      try {
        const userDoc = await firestoreGet(env, idToken, `users/${encodeURIComponent(uid)}`);
        const who = resolveRole(claims, userDoc);
        return await handleGenelPush(request, env, { uid, who, idToken, firestoreGet, googleToken });
      } catch (e) {
        console.error('push genel', e);
        return json(502, { error: 'upstream' });
      }
    }

    if (url.pathname === '/push/sos') {
      try {
        return await handleSosPush(request, env, { uid, idToken, firestoreGet, googleToken });
      } catch (e) {
        console.error('push sos', e);
        return json(502, { error: 'upstream' });
      }
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return json(400, { error: 'bad_body' });
    }

    try {
      const userDoc = await firestoreGet(env, idToken, `users/${encodeURIComponent(uid)}`);
      const who = resolveRole(claims, userDoc);
      const verdict = authorize(who, body?.room);
      if (!verdict.ok) return json(verdict.status, { error: verdict.reason });

      const doc = verdict.needsDocCheck
        ? await firestoreGet(env, idToken, `telsiz/${encodeURIComponent(broadcastIdOf(body.room))}`)
        : null;
      const final = checkBroadcast(verdict, who, doc, uid);
      if (!final.ok) return json(final.status, { error: final.reason });
      const canPublish = final.canPublish;

      const now = Math.floor(Date.now() / 1000);
      const token = await new SignJWT({
        name: cleanName(body?.name, canPublish && !verdict.needsSpeakerCheck ? 'Rehber' : 'Misafir'),
        video: {
          roomJoin: true,
          room: body.room,
          canPublish,
          canPublishSources: ['microphone'],
          canSubscribe: true,
          canPublishData: false,
        },
      })
        .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
        .setIssuer(env.LIVEKIT_API_KEY)
        .setSubject(uid)
        .setNotBefore(now - 10)
        .setExpirationTime(now + 6 * 3600)
        .sign(new TextEncoder().encode(env.LIVEKIT_API_SECRET));

      return json(200, { token, url: env.LIVEKIT_URL });
    } catch (e) {
      console.error('telsiz token', e);
      return json(502, { error: 'upstream' });
    }
  },
};
