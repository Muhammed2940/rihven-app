// Genel bildirimi push olarak gönderme (POST /push/genel).
//
// İstek (uygulama, süper admin): Authorization: Bearer <Firebase ID token>   {"id": "<genel_bildirimler belge id>"}
// Yanıt: 200 {"sent": true, "name": "projects/.../messages/..."}
//
// 1. ID token index.js'te doğrulanır; rol users/{uid}'den (kullanıcının kendi token'ıyla) okunur,
//    yalnız super_admin geçer (resolveRole, kurallarla aynı mantık).
// 2. Metin istekten ALINMAZ: genel_bildirimler/{id} belgesi okunur (herkes okuyabilir). Belgeyi
//    bu kişi yazmış olmalı ve en fazla 15 dk önce yazılmış olmalı (eski bir kaydı yeniden
//    göndermeye karşı).
// 3. FCM HTTP v1 ile `genel` konusuna gönderilir. Bütün uygulamalar açılışta bu konuya abone
//    olur (lib/common/services/firebase_messaging_service.dart). Uygulama kapalıyken Android
//    bildirimi kendisi gösterir (kanal high_importance_channel).
//
// Gizli: FIREBASE_SA_JSON (Firebase konsolu > Proje ayarları > Hizmet hesapları > yeni özel anahtar).

export const GENEL_TOPIC = 'genel';
export const MAX_AGE_MS = 15 * 60 * 1000;

const TUR = new Set(['duyuru', 'guncelleme', 'degisiklik', 'bakim']);

/** Firestore REST belgesini düz nesneye çevirir (yalnız gereken alanlar). */
export function flatDoc(doc) {
  const f = doc?.fields ?? {};
  return {
    title: f.title?.stringValue ?? '',
    message: f.message?.stringValue ?? '',
    tur: f.tur?.stringValue ?? '',
    created_by: f.created_by?.stringValue ?? '',
    created_at: f.created_at?.timestampValue ?? '',
  };
}

/**
 * Gönderilebilir mi? Saf fonksiyon (test edilir).
 * @returns {{ok:true} | {ok:false, status:number, reason:string}}
 */
export function checkGenel(doc, uid, now = Date.now()) {
  if (!doc) return { ok: false, status: 404, reason: 'not_found' };
  if (doc.created_by !== uid) return { ok: false, status: 403, reason: 'not_author' };
  const t = Date.parse(doc.created_at);
  if (!Number.isFinite(t) || now - t > MAX_AGE_MS || t - now > 60_000) {
    return { ok: false, status: 409, reason: 'too_old' };
  }
  if (!doc.title || !doc.message || !TUR.has(doc.tur)) return { ok: false, status: 400, reason: 'bad_doc' };
  return { ok: true };
}

/** Belge kimliği: Firestore otomatik kimliği ya da kısa kimlik. */
export const validId = (id) => typeof id === 'string' && /^[A-Za-z0-9_-]{4,64}$/.test(id);

/** FCM v1 mesajı. Etiket (tag) aynı bildirimin iki kez görünmesini önler. */
export function buildGenelMessage(id, doc) {
  const title = doc.title.slice(0, 80);
  const body = doc.message.slice(0, 600);
  return {
    topic: GENEL_TOPIC,
    notification: { title, body },
    data: { kind: 'genel', genel_id: id, tur: doc.tur },
    android: {
      priority: 'HIGH',
      ttl: '604800s',
      notification: { channel_id: 'high_importance_channel', tag: `genel_${id}` },
    },
    apns: {
      headers: { 'apns-priority': '10', 'apns-collapse-id': `genel_${id}`.slice(0, 64) },
      payload: { aps: { sound: 'default' } },
    },
  };
}

export async function handleGenelPush(request, env, { uid, who, idToken, firestoreGet, googleToken }) {
  const json = (status, body) =>
    new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
  if (who.role !== 'super_admin') return json(403, { error: 'role' });
  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'bad_body' });
  }
  if (!validId(body?.id)) return json(400, { error: 'bad_id' });

  const raw = await firestoreGet(env, idToken, `genel_bildirimler/${encodeURIComponent(body.id)}`, true);
  const doc = raw ? flatDoc(raw) : null;
  const c = checkGenel(doc, uid);
  if (!c.ok) return json(c.status, { error: c.reason });

  const token = await googleToken(env.FIREBASE_SA_JSON, 'https://www.googleapis.com/auth/firebase.messaging');
  const r = await fetch(`https://fcm.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/messages:send`, {
    method: 'POST',
    headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ message: buildGenelMessage(body.id, doc) }),
  });
  if (!r.ok) {
    console.error('fcm', r.status, await r.text());
    return json(502, { error: 'fcm' });
  }
  const j = await r.json();
  return json(200, { sent: true, name: j.name });
}
