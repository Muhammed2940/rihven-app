// Telsiz oda yetkisi: firestore.rules'taki rol/acente mantığının aynısı (saf fonksiyonlar, test edilir).

export const ROOT_EMAIL = '10000000146@umrerehberim.app';
// Kök hesabın Auth uid'si (firestore.rules isRoot ile aynı). E-posta tek başına yetmez.
export const ROOT_UID = 'dulhBAG4clY2PY2x41kfXclAJij2';
const PUBLISHERS = new Set(['super_admin', 'yonetici', 'acente_admin']);
const GLOBAL = new Set(['super_admin', 'yonetici']);

/**
 * Firebase ID token yükü + users/{uid} belgesinden rol ve acente.
 * Kurallardaki gibi: kök e-posta (parola girişi) süper admin; Google/Apple oturumu her zaman
 * acentesiz misafir (hesap bağlama yönetici yetkisi açmaz).
 */
export function resolveRole(claims, userDoc) {
  const provider = claims?.firebase?.sign_in_provider ?? '';
  if (provider === 'password' && claims?.email === ROOT_EMAIL && (claims?.sub ?? claims?.user_id) === ROOT_UID) return { role: 'super_admin', agency: '' };
  // Google/Apple: rol her zaman misafir; acente YALNIZ kendi bireysel belgesindeki (acente onaylı
  // katılım). Acentenin açtığı hacı belgesi sosyal token'a acente vermez (hesap bağlama saldırısı).
  if (provider === 'google.com' || provider === 'apple.com') {
    const agency = userDoc?.account_kind === 'bireysel' ? String(userDoc?.agency_id ?? '') : '';
    return { role: 'misafir', agency };
  }
  return { role: String(userDoc?.user_type ?? ''), agency: String(userDoc?.agency_id ?? '') };
}

/** `telsiz_<acente>_<sefer|all>` → belge id'si `<acente>_<sefer|all>`; geçersizse null. */
export function broadcastIdOf(room) {
  if (typeof room !== 'string' || !/^telsiz_[A-Za-z0-9_-]{3,200}$/.test(room)) return null;
  return room.slice('telsiz_'.length);
}

/**
 * Odaya katılım ön kararı (oda adına göre). Acente kimliği alt çizgi içerebildiği için
 * önek tek başına yetmez: genel yönetici dışındakilerde sunucu ayrıca telsiz/{id} belgesinin
 * agency_id'sini birebir karşılaştırır ([checkBroadcast]).
 * @returns {{ok:false, status:number, reason:string} | {ok:true, canPublish:boolean, needsSpeakerCheck:boolean, needsDocCheck:boolean}}
 * needsSpeakerCheck: misafir; mikrofon yetkisi telsiz/{id}.speaker_uid == uid ise verilir.
 */
export function authorize({ role, agency }, room) {
  const bid = broadcastIdOf(room);
  if (!bid) return { ok: false, status: 400, reason: 'bad_room' };
  if (GLOBAL.has(role)) return { ok: true, canPublish: true, needsSpeakerCheck: false, needsDocCheck: false };
  if (!agency) return { ok: false, status: 403, reason: 'no_agency' };
  // Acente kimliği alt çizgi içerebilir: oda acente önekiyle başlamalı.
  if (!bid.startsWith(agency + '_') || bid.length === agency.length + 1) {
    return { ok: false, status: 403, reason: 'other_agency' };
  }
  if (PUBLISHERS.has(role)) return { ok: true, canPublish: true, needsSpeakerCheck: false, needsDocCheck: true };
  if (role === 'rehber') {
    // Rehber yalnız atandığı seferin odasında yayıncı ([checkGuideTrip]); acente geneli oda kapalı.
    const tripId = bid.slice(agency.length + 1);
    if (tripId === 'all') return { ok: false, status: 403, reason: 'not_assigned' };
    return { ok: true, canPublish: true, needsSpeakerCheck: false, needsDocCheck: true, tripId };
  }
  if (role === 'misafir') return { ok: true, canPublish: false, needsSpeakerCheck: true, needsDocCheck: true };
  return { ok: false, status: 403, reason: 'role' };
}

/**
 * Rehber (verdict.tripId dolu): trip_managers/{sefer}_{uid} belgesi olmalı ve rehberin kendi
 * acentesinin yazdığı belge olmalı (firestore.rules tripOf ile aynı).
 */
export function checkGuideTrip(verdict, { agency }, assignment) {
  if (!verdict.tripId) return { ok: true };
  if (!assignment || assignment.agency_id !== agency) return { ok: false, status: 403, reason: 'not_assigned' };
  return { ok: true };
}

/**
 * telsiz/{id} belgesiyle son karar. [doc] null: belge yok (rehber henüz yayına başlamadı).
 * - Rehber (yayıncı): belge yoksa oda öneki yeter (ilk bağlantıda belge sonra yazılır);
 *   varsa agency_id birebir aynı olmalı.
 * - Misafir: belge olmalı, canlı olmalı, agency_id aynı olmalı; mikrofon yalnız söz verildiyse.
 * @returns {{ok:false, status:number, reason:string} | {ok:true, canPublish:boolean}}
 */
export function checkBroadcast(verdict, { agency }, doc, uid) {
  if (!verdict.needsDocCheck) return { ok: true, canPublish: verdict.canPublish };
  if (doc && doc.agency_id !== agency) return { ok: false, status: 403, reason: 'other_agency' };
  if (!verdict.needsSpeakerCheck) return { ok: true, canPublish: verdict.canPublish };
  if (!doc || doc.live !== true) return { ok: false, status: 403, reason: 'not_live' };
  return { ok: true, canPublish: doc.speaker_uid === uid };
}

/** Görünen ad: kontrol karakterleri atılır, 60 karakter. */
export function cleanName(name, fallback) {
  const s = String(name ?? '').replace(/[\u0000-\u001f\u007f]/g, '').trim();
  return (s || fallback).slice(0, 60);
}
