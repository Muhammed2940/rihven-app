// Acente duyurusunu push olarak gönderme (POST /push/duyuru).
//
// İstek (uygulama): Authorization: Bearer <Firebase ID token>   {"id": "<notifications belge id>"}
// Yanıt: 200 {"sent": true, "name": "..."} ya da 200 {"sent": false, "reason": "no_token"}
//
// 1. ID token index.js'te doğrulanır. notifications/{id} çağıranın KENDİ token'ıyla okunur;
//    metin istekten alınmaz.
// 2. Belgeyi çağıran yazmış olmalı (created_by) ve en fazla 15 dk önce yazılmış olmalı.
// 3. Yetki firestore.rules notifications create ile aynı: genel yönetici her acente; acente admini
//    kendi acentesi; rehber kendi acentesinde yalnız atandığı seferin duyurusu
//    (trip_managers/{trip}_{uid}).
// 4. Hedef: trip_id varsa `trip_<id>`, yoksa `agency_<id>` konusu
//    (lib/common/services/notification_topic_service.dart). Kişiye özel duyuru (user_token = uid)
//    konuya GİTMEZ; kişinin fcm_token'ı varsa yalnız ona gider.
//
// Gizli: FIREBASE_SA_JSON (push.js ile aynı).

import { validId } from './push.js';

export const DUYURU_MAX_AGE_MS = 15 * 60 * 1000;

/** FCM konu adı parçası. */
const TOPIC_PART = /^[A-Za-z0-9_.~%-]{1,200}$/;

/** Firestore REST belgesini düz nesneye çevirir (yalnız gereken alanlar). */
export function flatDuyuru(doc) {
  const f = doc?.fields ?? {};
  return {
    title: f.title?.stringValue ?? '',
    message: f.message?.stringValue ?? '',
    agency_id: f.agency_id?.stringValue ?? '',
    trip_id: f.trip_id?.stringValue ?? '',
    user_token: f.user_token?.stringValue ?? '',
    created_by: f.created_by?.stringValue ?? '',
    created_at: f.created_at?.timestampValue ?? '',
  };
}

/** Belge gönderilebilir mi (yazarı ve tazeliği)? Saf fonksiyon. */
export function checkDuyuru(doc, uid, now = Date.now()) {
  if (!doc) return { ok: false, status: 404, reason: 'not_found' };
  if (!uid || doc.created_by !== uid) return { ok: false, status: 403, reason: 'not_author' };
  const t = Date.parse(doc.created_at);
  if (!Number.isFinite(t) || now - t > DUYURU_MAX_AGE_MS || t - now > 60_000) {
    return { ok: false, status: 409, reason: 'too_old' };
  }
  if (!(doc.title || doc.message) || !TOPIC_PART.test(doc.agency_id) || (doc.trip_id && !TOPIC_PART.test(doc.trip_id))) {
    return { ok: false, status: 400, reason: 'bad_doc' };
  }
  return { ok: true };
}

/** Çağıran bu duyuruyu gönderebilir mi? [tripAssigned]: rehber için trip_managers kaydı var mı. */
export function canSendDuyuru({ role, agency }, doc, tripAssigned = false) {
  if (role === 'super_admin' || role === 'yonetici') return true;
  if (!agency || agency !== doc.agency_id) return false;
  if (role === 'acente_admin') return true;
  return role === 'rehber' && !!doc.trip_id && tripAssigned === true;
}

/** Konu hedefi; kişiye özel duyuruda null (konuya gönderilmez). */
export function duyuruTopic(doc) {
  if (doc.user_token) return null;
  return doc.trip_id ? `trip_${doc.trip_id}` : `agency_${doc.agency_id}`;
}

/** FCM v1 mesajı. [target] `{topic}` ya da `{token}`. */
export function buildDuyuruMessage(id, doc, target) {
  const title = (doc.title || 'Duyuru').slice(0, 80);
  const body = doc.message.slice(0, 600);
  const tag = `duyuru_${id}`;
  return {
    ...target,
    notification: { title, body },
    data: { kind: 'duyuru', notification_id: id },
    android: {
      priority: 'HIGH',
      ttl: '604800s',
      notification: { channel_id: 'high_importance_channel', tag },
    },
    apns: {
      headers: { 'apns-priority': '10', 'apns-collapse-id': tag.slice(0, 64) },
      payload: { aps: { sound: 'default' } },
    },
  };
}

export async function handleDuyuruPush(request, env, { uid, who, idToken, firestoreGet, googleToken }) {
  const json = (status, body) =>
    new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'bad_body' });
  }
  if (!validId(body?.id)) return json(400, { error: 'bad_id' });

  // Kurallar olmayan ya da yetkisiz belgede 403 döner: ikisi de "yok" sayılır.
  const read = async (path, raw = false) => {
    try {
      return await firestoreGet(env, idToken, path, raw);
    } catch (e) {
      if (String(e.message).endsWith(' 403')) return null;
      throw e;
    }
  };

  const raw = await read(`notifications/${encodeURIComponent(body.id)}`, true);
  const doc = raw ? flatDuyuru(raw) : null;
  const c = checkDuyuru(doc, uid);
  if (!c.ok) return json(c.status, { error: c.reason });

  let tripAssigned = false;
  if (who.role === 'rehber' && doc.trip_id) {
    const tm = await read(`trip_managers/${encodeURIComponent(`${doc.trip_id}_${uid}`)}`);
    tripAssigned = !!tm && tm.agency_id === who.agency;
  }
  if (!canSendDuyuru(who, doc, tripAssigned)) return json(403, { error: 'role' });

  let target = { topic: duyuruTopic(doc) };
  if (doc.user_token) {
    const u = /^[A-Za-z0-9_-]{1,128}$/.test(doc.user_token) ? await read(`users/${doc.user_token}`) : null;
    if (!u || u.agency_id !== doc.agency_id || !u.fcm_token) return json(200, { sent: false, reason: 'no_token' });
    target = { token: u.fcm_token };
  }

  const token = await googleToken(env.FIREBASE_SA_JSON, 'https://www.googleapis.com/auth/firebase.messaging');
  const r = await fetch(`https://fcm.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/messages:send`, {
    method: 'POST',
    headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ message: buildDuyuruMessage(body.id, doc, target) }),
  });
  if (!r.ok) {
    console.error('fcm', r.status, await r.text());
    return json(502, { error: 'fcm' });
  }
  const j = await r.json();
  return json(200, { sent: true, name: j.name });
}
