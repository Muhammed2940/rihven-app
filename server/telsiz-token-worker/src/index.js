// Umre Rehberim telsiz token sunucusu (Cloudflare Worker).
//
// POST /purchase  mağaza satın almasını doğrular, paket hakkını yazar (src/odeme.js).
// POST /push/genel  süper adminin yazdığı genel bildirimi FCM ile herkese gönderir (src/push.js).
// POST /push/sos  açılan SOS uyarısını rehbere/acenteye FCM ile gönderir (src/sos_push.js).
// POST /push/duyuru  acente duyurusunu FCM ile gönderir (src/duyuru_push.js).
// POST /account/delete  hesabı ve bağlı verileri siler (src/account_delete.js).
// GET  /veri    hava durumu ve kur (kimlik doğrulamasız; Cron Trigger doldurur, src/veri.js).
// POST /ceviri  Workers AI çeviri (src/ceviri.js).
// POST /token   Authorization: Bearer <Firebase ID token>   {"room": "...", "name": "..."}
//   → 200 {"token": "<LiveKit JWT>", "url": "wss://..."}
//
// 1. Firebase ID token'ı Google'ın açık anahtarlarıyla doğrular (iss/aud = proje).
// 2. Kullanıcının rolünü ve acentesini users/{uid} belgesinden okur. Firestore'a kullanıcının
//    KENDİ token'ıyla gider; kurallar kişinin kendi belgesini okumasına izin verir.
//    Belge okuması kurallarca reddedilirse (henüz yok) telsiz/{id} hizmet hesabıyla okunur.
// 3. Yetki (src/yetki.js): yönetici kendi acentesinin odasında, rehber yalnız atandığı seferin
//    odasında yayıncı. Misafir dinleyici;
//    rehber ona söz verdiyse (telsiz/{id}.speaker_uid == uid) yalnız mikrofon yayınlayabilir.
// 4. LiveKit erişim token'ı üretir (HS256, 6 saat). LiveKit gizli anahtarı yalnız burada
//    (wrangler secret), uygulamaya hiç girmez.
//
// Gizliler: wrangler secret put LIVEKIT_API_KEY / LIVEKIT_API_SECRET
// Değişkenler (wrangler.toml): FIREBASE_PROJECT_ID, LIVEKIT_URL, ARKA_UC, UMRE_API_JWKS
//
// PostgreSQL geçişi (ARKA_UC = 'api', src/kimlik.js): Firebase'e dokunan uçlar (telsiz token, satın alma, push,
// hesap silme) sunucuya (umre-api) taşındı → 410 {error: 'moved', to}. Worker'da /veri ve /ceviri kalır;
// /ceviri umre-api erişim jetonunu UMRE_API_JWKS (genel anahtar) ile doğrular. Plan: README.md "Geçiş".

import { createRemoteJWKSet, SignJWT } from 'jose';
import { apiModu, kimlikDogrula, TASINAN } from './kimlik.js';
import { authorize, broadcastIdOf, checkBroadcast, checkGuideTrip, cleanName, resolveRole } from './yetki.js';
import { handleAccountDelete } from './account_delete.js';
import { handleCeviri } from './ceviri.js';
import { handleVeri, veriGuncelle } from './veri.js';
import { handleDuyuruPush } from './duyuru_push.js';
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

const denied = (e) => String(e?.message).endsWith(' 403');

/**
 * telsiz/{id}. Belge yokken kurallar (resource.data) 403 döner; o zaman hizmet hesabıyla okunur
 * ki "yok" ile "başka acentenin" ayrılsın (403'ü yok saymak önek çakışmasında oda açardı).
 */
async function broadcastDoc(env, idToken, id) {
  const path = `telsiz/${encodeURIComponent(id)}`;
  try {
    return await firestoreGet(env, idToken, path);
  } catch (e) {
    if (!denied(e) || !env.FIREBASE_SA_JSON) throw e;
    const t = await googleToken(env.FIREBASE_SA_JSON, 'https://www.googleapis.com/auth/datastore');
    return firestoreGet(env, t, path);
  }
}

export default {
  async scheduled(event, env, ctx) {
    ctx.waitUntil(veriGuncelle(env));
  },

  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/veri') {
      if (request.method !== 'GET') return json(405, { error: 'method' });
      try {
        return await handleVeri(env);
      } catch (e) {
        console.error('veri', e.message);
        return json(502, { error: 'upstream' });
      }
    }
    const yollar = ['/token', '/purchase', '/push/genel', '/push/sos', '/push/duyuru', '/account/delete', '/ceviri'];
    if (!yollar.includes(url.pathname)) return json(404, { error: 'not_found' });
    if (request.method !== 'POST') return json(405, { error: 'method' });
    if (apiModu(env) && TASINAN[url.pathname]) return json(410, { error: 'moved', to: TASINAN[url.pathname] });

    const auth = request.headers.get('authorization') ?? '';
    const idToken = auth.startsWith('Bearer ') ? auth.slice(7) : '';
    if (!idToken) return json(401, { error: 'no_token' });

    const kimlik = await kimlikDogrula(idToken, env, JWKS);
    if (!kimlik) return json(401, { error: 'bad_token' });
    const { uid, claims } = kimlik;

    if (url.pathname === '/ceviri') return handleCeviri(request, env, { uid, claims });
    // Diğer uçlar Firestore'u kullanıcının kendi Firebase jetonuyla okur: umre-api jetonu burada geçmez.
    if (kimlik.kaynak !== 'firebase') return json(401, { error: 'bad_token' });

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

    if (url.pathname === '/push/duyuru') {
      try {
        const userDoc = await firestoreGet(env, idToken, `users/${encodeURIComponent(uid)}`);
        const who = resolveRole(claims, userDoc);
        return await handleDuyuruPush(request, env, { uid, who, idToken, firestoreGet, googleToken });
      } catch (e) {
        console.error('push duyuru', e);
        return json(502, { error: 'upstream' });
      }
    }

    if (url.pathname === '/account/delete') {
      try {
        return await handleAccountDelete(request, env, { claims, googleToken });
      } catch (e) {
        console.error('account delete', e.message);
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

      if (verdict.tripId) {
        let assignment = null;
        try {
          assignment = await firestoreGet(env, idToken, `trip_managers/${encodeURIComponent(`${verdict.tripId}_${uid}`)}`);
        } catch (e) {
          if (!denied(e)) throw e; // atama yoksa kurallar 403 döner
        }
        const trip = checkGuideTrip(verdict, who, assignment);
        if (!trip.ok) return json(trip.status, { error: trip.reason });
      }

      const doc = verdict.needsDocCheck ? await broadcastDoc(env, idToken, broadcastIdOf(body.room)) : null;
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
