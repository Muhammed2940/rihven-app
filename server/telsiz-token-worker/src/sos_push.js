// SOS uyarısını rehbere / acenteye push olarak gönderme (POST /push/sos).
//
// İstek (uygulama): Authorization: Bearer <Firebase ID token>   {"id": "<sos_alerts belge id>"}
// Yanıt: 200 {"sent": true, "name": "projects/.../messages/..."}
//
// 1. ID token index.js'te doğrulanır. sos_alerts/{id} çağıranın KENDİ token'ıyla okunur
//    (kurallar hacıya kendi belgesini, personele acentesininkini / taşıdığını okutur).
// 2. Uyarı açık olmalı, çağıran sahibi (uid) ya da taşıyan personel (relayed_by) olmalı ve
//    belge en fazla 15 dk önce açılmış olmalı.
// 3. FCM HTTP v1 ile `sos_<agency_id>` konusuna gider. Konuya acentenin rehberi ve yöneticisi
//    abone olur (lib/common/services/notification_topic_service.dart). Uygulama kapalıyken
//    Android bildirimi kendisi gösterir (kanal sos_alert_channel).
//    Metinde KİŞİ ADI YOK: konuya istemci kendisi abone olabildiği için gizlilik.
//
// Gizli: FIREBASE_SA_JSON (push.js ile aynı).

import { validId } from './push.js';

export const SOS_MAX_AGE_MS = 15 * 60 * 1000;

/** Firestore REST belgesini düz nesneye çevirir (yalnız gereken alanlar). */
export function flatSos(doc) {
  const f = doc?.fields ?? {};
  return {
    uid: f.uid?.stringValue ?? '',
    relayed_by: f.relayed_by?.stringValue ?? '',
    agency_id: f.agency_id?.stringValue ?? '',
    trip_name: f.trip_name?.stringValue ?? '',
    status: f.status?.stringValue ?? '',
    created_at: f.created_at?.timestampValue ?? '',
  };
}

/**
 * Gönderilebilir mi? Saf fonksiyon (test edilir).
 * @returns {{ok:true} | {ok:false, status:number, reason:string}}
 */
export function checkSos(doc, uid, now = Date.now()) {
  if (!doc) return { ok: false, status: 404, reason: 'not_found' };
  if (!uid || (doc.uid !== uid && doc.relayed_by !== uid)) return { ok: false, status: 403, reason: 'not_owner' };
  if (doc.status !== 'active') return { ok: false, status: 409, reason: 'not_active' };
  const t = Date.parse(doc.created_at);
  if (!Number.isFinite(t) || now - t > SOS_MAX_AGE_MS || t - now > 60_000) {
    return { ok: false, status: 409, reason: 'too_old' };
  }
  // FCM konu adı kuralı.
  if (!/^[A-Za-z0-9_.~%-]{1,200}$/.test(doc.agency_id)) return { ok: false, status: 400, reason: 'bad_doc' };
  return { ok: true };
}

/** FCM v1 mesajı. Etiket uygulamanın yerel SOS bildirimiyle aynı: ekranda tek bildirim kalır. */
export function buildSosMessage(id, doc) {
  const trip = doc.trip_name.trim().slice(0, 80);
  const text = 'Grubunuzdan bir hacı yardım istiyor. Konumu görmek için dokunun.';
  const tag = `sos_${id}`;
  return {
    topic: `sos_${doc.agency_id}`,
    notification: { title: 'ACİL: SOS çağrısı', body: trip ? `${trip}: ${text}` : text },
    data: { kind: 'sos', sos_id: id },
    android: {
      priority: 'HIGH',
      ttl: '3600s',
      notification: { channel_id: 'sos_alert_channel', tag, sound: 'default' },
    },
    apns: {
      headers: { 'apns-priority': '10', 'apns-collapse-id': tag.slice(0, 64) },
      payload: { aps: { alert: { title: 'ACİL: SOS çağrısı', body: trip ? `${trip}: ${text}` : text }, sound: 'default' } },
    },
  };
}

export async function handleSosPush(request, env, { uid, idToken, firestoreGet, googleToken }) {
  const json = (status, body) =>
    new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'bad_body' });
  }
  if (!validId(body?.id)) return json(400, { error: 'bad_id' });

  const raw = await firestoreGet(env, idToken, `sos_alerts/${encodeURIComponent(body.id)}`, true);
  const doc = raw ? flatSos(raw) : null;
  const c = checkSos(doc, uid);
  if (!c.ok) return json(c.status, { error: c.reason });

  const token = await googleToken(env.FIREBASE_SA_JSON, 'https://www.googleapis.com/auth/firebase.messaging');
  const r = await fetch(`https://fcm.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/messages:send`, {
    method: 'POST',
    headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ message: buildSosMessage(body.id, doc) }),
  });
  if (!r.ok) {
    console.error('fcm', r.status, await r.text());
    return json(502, { error: 'fcm' });
  }
  const j = await r.json();
  return json(200, { sent: true, name: j.name });
}
