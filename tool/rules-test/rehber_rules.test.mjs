// Rehber rolü kuralları (tool/REHBER_SEMA.md): Firestore users/trips/hotels/rooms/events/
// notifications/sos_alerts/trip_managers + RTDB roles/guide_assignments/locations.
// Yerel öykünücüler; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import {
  doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, query, where, serverTimestamp, Timestamp,
  getCountFromServer, deleteField,
} from 'firebase/firestore';
import { ref, set, get, update, remove } from 'firebase/database';

const env = await initializeTestEnvironment({
  projectId: 'demo-rehber',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
  database: { rules: readFileSync('../../database.rules.json', 'utf8'), host: '127.0.0.1', port: 9000 },
});
await env.clearFirestore();
await env.clearDatabase();

const A = 'ag_A', B = 'ag_B';
const ts = new Date('2026-01-01T00:00:00Z');

await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  const s = (c, id, d) => setDoc(doc(db, c, id), d);
  const guest = (name, ag, over = {}) => ({ user_type: 'misafir', agency_id: ag, user_name: name, user_tc: '111', ...over });
  await s('users', 'rh', { user_type: 'rehber', agency_id: A, user_name: 'Rehber A' });
  await s('users', 'rh2', { user_type: 'rehber', agency_id: A, user_name: 'Atamasız Rehber' });
  await s('users', 'rhB', { user_type: 'rehber', agency_id: B, user_name: 'Rehber B' });
  await s('users', 'aa', { user_type: 'acente_admin', agency_id: A, user_name: 'Admin A' });
  await s('users', 'aB', { user_type: 'acente_admin', agency_id: B, user_name: 'Admin B' });
  await s('users', 'yon', { user_type: 'yonetici', agency_id: '' });
  await s('users', 'sa', { user_type: 'super_admin', agency_id: '' });
  await s('users', 'g1', guest('Ayşe', A, { mekke_seferi_id: 'tripM', medine_seferi_id: 'tripD' }));
  await s('users', 'g2', guest('Fatma', A, { medine_seferi_id: 'tripM' }));
  await s('users', 'g3', guest('Can', A, { mekke_seferi_id: 'tripX', rehber_uid: 'rh' }));
  await s('users', 'gX', guest('Deniz', A, { mekke_seferi_id: 'tripX' }));
  await s('users', 'gB', guest('Ali', B, { mekke_seferi_id: 'tripB', rehber_uid: 'rh' }));
  await s('users', 'gBM', guest('Veli', B, { mekke_seferi_id: 'tripBM' }));
  await s('agencies', A, { name: 'Acente A' });
  await s('agencies', B, { name: 'Acente B' });
  for (const [id, ag] of [['tripM', A], ['tripD', A], ['tripX', A], ['tripB', B]]) await s('trips', id, { name: id, agency_id: ag });
  const tm = (id, trip, user, ag) => s('trip_managers', id, { id, trip_id: trip, user_id: user, agency_id: ag, created_at: ts });
  await tm('tripM_rh', 'tripM', 'rh', A);
  await tm('tmEski', 'tripX', 'rh', A);       // eski rastgele kimlik: rehber yetkisi doğurmaz
  await tm('tripB_rh', 'tripB', 'rh', B);     // başka acentenin admini yazmış: yetki doğurmaz
  await tm('tripBM_rh', 'tripBM', 'rh', B);
  await s('hotels', 'hM', { name: 'Mekke Otel', trip_id: 'tripM', agency_id: A });
  await s('hotels', 'hX', { name: 'Diğer Otel', trip_id: 'tripX', agency_id: A });
  await s('rooms', 'rM1', { hotel_id: 'hM', room_number: '101', agency_id: A });
  await s('rooms', 'rX1', { hotel_id: 'hX', room_number: '201', agency_id: A });
  const ev = (id, trip, ag = A) => s('events', id, { title: id, trip_id: trip, agency_id: ag, date: ts, time: '10:00', duration: 60 });
  await ev('eM', 'tripM'); await ev('eX', 'tripX'); await ev('eGen', null); await ev('eM2', 'tripM');
  await s('notifications', 'nGen', { title: 'Genel', message: 'x', user_token: null, agency_id: A, created_at: ts });
  await s('notifications', 'nX', { title: 'X', message: 'x', user_token: null, agency_id: A, trip_id: 'tripX', created_at: ts });
  await s('notifications', 'nB', { title: 'B', message: 'x', user_token: null, agency_id: B, created_at: ts });
  await s('currencies', 'cA', { name: 'USD', value: '42', agency_id: A });
  const sos = (id, uid, trip, ag = A) => s('sos_alerts', id, { uid, agency_id: ag, user_name: uid, user_tel: '5', trip_id: trip,
    trip_name: '', hotel_name: '', status: 'active', created_at: ts, updated_at: ts });
  await sos('sM', 'g1', 'tripM'); await sos('sM2', 'g1', 'tripM'); await sos('sX', 'gX', 'tripX');
  await sos('s3', 'g3', 'tripX'); await sos('sB', 'gB', 'tripB', B);
  await s('agency_codes', 'ABCDEF', { agency_id: A, agency_name: 'Acente A', created_at: ts, expires_at: Timestamp.fromMillis(Date.now() + 86400000) });
  await s('agency_link_requests', 'bir1', { uid: 'bir1', agency_id: A, code: 'ABCDEF', user_name: 'X', email: 'x@x', created_at: ts });
  await s('login_ids', '1234567', { uid: 'yeniRh' });
  await s('login_ids', '2345678', { uid: 'yeniRh2' });
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const q = (db, col, ...w) => query(collection(db, col), ...w.map(([f, v]) => where(f, '==', v)));
const R = () => as('rh');

console.log('--- users: rehber okuma');
await t('rehber kendi belgesini okur', () => assertSucceeds(getDoc(doc(R(), 'users', 'rh'))));
await t('sefer hacısını (mekke) okur', () => assertSucceeds(getDoc(doc(R(), 'users', 'g1'))));
await t('sefer hacısını (medine_seferi_id) okur', () => assertSucceeds(getDoc(doc(R(), 'users', 'g2'))));
await t('rehber_uid ile bağlı hacıyı okur', () => assertSucceeds(getDoc(doc(R(), 'users', 'g3'))));
await t('başka seferin hacısını OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'users', 'gX'))));
await t('eski rastgele kimlikli atama yetki VERMEZ', () => assertFails(getDocs(q(R(), 'users', ['mekke_seferi_id', 'tripX']))));
await t('başka acentenin hacısını OKUYAMAZ (rehber_uid olsa da)', () => assertFails(getDoc(doc(R(), 'users', 'gB'))));
await t('başka acentenin yazdığı sabit atama yetki VERMEZ', () => assertFails(getDoc(doc(R(), 'users', 'gBM'))));
await t('liste: where mekke_seferi_id == atandığı sefer', () => assertSucceeds(getDocs(q(R(), 'users', ['mekke_seferi_id', 'tripM']))));
await t('liste: where medine_seferi_id == atandığı sefer', () => assertSucceeds(getDocs(q(R(), 'users', ['medine_seferi_id', 'tripM']))));
await t('liste: where agency_id + rehber_uid == kendisi', () => assertSucceeds(getDocs(q(R(), 'users', ['agency_id', A], ['rehber_uid', 'rh']))));
await t('liste: yalnız rehber_uid (acente filtresiz) RED', () => assertFails(getDocs(q(R(), 'users', ['rehber_uid', 'rh']))));
await t('liste: acentenin tüm hacıları RED', () => assertFails(getDocs(q(R(), 'users', ['agency_id', A]))));
await t('liste: atanmadığı sefer RED', () => assertFails(getDocs(q(R(), 'users', ['mekke_seferi_id', 'tripX']))));
await t('liste: başka acentenin seferi RED', () => assertFails(getDocs(q(R(), 'users', ['mekke_seferi_id', 'tripB']))));
await t('atamasız rehber hiçbir hacıyı OKUYAMAZ', () => assertFails(getDoc(doc(as('rh2'), 'users', 'g1'))));
await t('misafir kendi acentesinin rehberini (get) okur', () => assertSucceeds(getDoc(doc(as('g1'), 'users', 'rh'))));
await t('başka acentenin misafiri rehberi OKUYAMAZ', () => assertFails(getDoc(doc(as('gB'), 'users', 'rh'))));

console.log('--- users: rehber yazma');
await t('rehber kendi fcm_token\'ını yazar', () => assertSucceeds(updateDoc(doc(R(), 'users', 'rh'), { fcm_token: 'x', updated_at: serverTimestamp() })));
await t('rehber kendini acente_admin YAPAMAZ', () => assertFails(updateDoc(doc(R(), 'users', 'rh'), { user_type: 'acente_admin' })));
await t('rehber hacı belgesini DÜZENLEYEMEZ', () => assertFails(updateDoc(doc(R(), 'users', 'g1'), { user_name: 'Y' })));
await t('rehber hesap AÇAMAZ', () => assertFails(setDoc(doc(R(), 'users', 'yeniX'), { user_type: 'misafir', agency_id: A, user_name: 'Y' })));
await t('rehber hacı SİLEMEZ', () => assertFails(deleteDoc(doc(R(), 'users', 'g1'))));
await t('rehber login_ids OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'login_ids', '1234567'))));

console.log('--- users: rehber hesabını kim açar');
const rhDoc = (over = {}) => ({ user_type: 'rehber', agency_id: A, user_name: 'Yeni Rehber', created_at: serverTimestamp(), ...over });
await t('acente_admin kendi acentesine rehber açar (login_id ile)', () => assertSucceeds(setDoc(doc(as('aa'), 'users', 'yeniRh'), rhDoc({ login_id: '1234567' }))));
await t('acente_admin başka acenteye rehber AÇAMAZ', () => assertFails(setDoc(doc(as('aa'), 'users', 'yeniRhB'), rhDoc({ agency_id: B }))));
await t('acente_admin acente_admin AÇAMAZ (değişmedi)', () => assertFails(setDoc(doc(as('aa'), 'users', 'yeniAA'), rhDoc({ user_type: 'acente_admin' }))));
await t('rehber açarken auth_migrated YAZILAMAZ', () => assertFails(setDoc(doc(as('aa'), 'users', 'yeniRh3'), rhDoc({ auth_migrated: true }))));
await t('genel yönetici rehber açar', () => assertSucceeds(setDoc(doc(as('yon'), 'users', 'yeniRh2'), rhDoc({ login_id: '2345678' }))));
await t('genel yönetici acentesiz rehber AÇAMAZ', () => assertFails(setDoc(doc(as('yon'), 'users', 'yeniRh4'), rhDoc({ agency_id: '' }))));
await t('acente_admin rehberi düzenler', () => assertSucceeds(updateDoc(doc(as('aa'), 'users', 'rh2'), { user_name: 'Rehber 2' })));
await t('acente_admin misafiri rehbere çevirir', () => assertSucceeds(updateDoc(doc(as('aa'), 'users', 'gX'), { user_type: 'rehber' })));
await t('acente_admin rehberi acente_admin YAPAMAZ', () => assertFails(updateDoc(doc(as('aa'), 'users', 'rh2'), { user_type: 'acente_admin' })));
await t('başka acentenin admini rehberi DÜZENLEYEMEZ', () => assertFails(updateDoc(doc(as('aB'), 'users', 'rh2'), { user_name: 'Z' })));
await t('acente_admin hacıya rehber_uid verir', () => assertSucceeds(updateDoc(doc(as('aa'), 'users', 'g2'), { rehber_uid: 'rh' })));
await t('başka acentenin admini rehberi SİLEMEZ', () => assertFails(deleteDoc(doc(as('aB'), 'users', 'rh2'))));
await t('acente_admin rehberi siler', () => assertSucceeds(deleteDoc(doc(as('aa'), 'users', 'rh2'))));
await t('genel yönetici rehberi siler', () => assertSucceeds(deleteDoc(doc(as('yon'), 'users', 'yeniRh2'))));
// gX artık rehber; geri misafir yap (sonraki testler için)
await t('acente_admin rehberi misafire geri çevirir', () => assertSucceeds(updateDoc(doc(as('aa'), 'users', 'gX'), { user_type: 'misafir' })));

console.log('--- trips / hotels / rooms');
await t('rehber atandığı seferi okur', () => assertSucceeds(getDoc(doc(R(), 'trips', 'tripM'))));
await t('rehber başka seferi OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'trips', 'tripX'))));
await t('rehber başka acentenin seferini OKUYAMAZ (sabit atama olsa da)', () => assertFails(getDoc(doc(R(), 'trips', 'tripB'))));
await t('rehber acente seferlerini LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'trips', ['agency_id', A]))));
await t('rehber sefer YAZAMAZ', () => assertFails(updateDoc(doc(R(), 'trips', 'tripM'), { name: 'x' })));
await t('rehber otelleri listeler (where trip_id == atandığı)', () => assertSucceeds(getDocs(q(R(), 'hotels', ['trip_id', 'tripM']))));
await t('rehber başka seferin otellerini LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'hotels', ['trip_id', 'tripX']))));
await t('rehber acente otellerini LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'hotels', ['agency_id', A]))));
await t('rehber başka seferin otelini OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'hotels', 'hX'))));
await t('rehber otel YAZAMAZ', () => assertFails(updateDoc(doc(R(), 'hotels', 'hM'), { name: 'x' })));
await t('rehber odayı okur', () => assertSucceeds(getDoc(doc(R(), 'rooms', 'rM1'))));
await t('rehber odaları listeler (where hotel_id)', () => assertSucceeds(getDocs(q(R(), 'rooms', ['hotel_id', 'hM']))));
await t('rehber başka seferin odasını OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'rooms', 'rX1'))));
await t('rehber başka otelin odalarını LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'rooms', ['hotel_id', 'hX']))));
await t('rehber oda YAZAMAZ', () => assertFails(updateDoc(doc(R(), 'rooms', 'rM1'), { note: 'x' })));
await t('rehber kendi atamalarını listeler', () => assertSucceeds(getDocs(q(R(), 'trip_managers', ['user_id', 'rh']))));
await t('rehber acentenin atamalarını LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'trip_managers', ['agency_id', A]))));
await t('rehber kendini sefere ATAYAMAZ', () => assertFails(setDoc(doc(R(), 'trip_managers', 'tripX_rh'),
  { id: 'tripX_rh', trip_id: 'tripX', user_id: 'rh', agency_id: A, created_at: serverTimestamp() })));
await t('rehber döviz okur', () => assertSucceeds(getDocs(q(R(), 'currencies', ['agency_id', A]))));
await t('rehber döviz YAZAMAZ', () => assertFails(updateDoc(doc(R(), 'currencies', 'cA'), { value: '1' })));

console.log('--- events');
const evNew = (trip, over = {}) => ({ title: 'Yeni', trip_id: trip, agency_id: A, date: ts, time: '09:00', duration: 30, ...over });
await t('rehber etkinlikleri listeler (where trip_id)', () => assertSucceeds(getDocs(q(R(), 'events', ['trip_id', 'tripM']))));
await t('rehber acente geneli etkinlikleri listeler (trip_id == null)', () => assertSucceeds(getDocs(q(R(), 'events', ['agency_id', A], ['trip_id', null]))));
await t('rehber başka seferin etkinliklerini LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'events', ['trip_id', 'tripX']))));
await t('rehber tüm acente etkinliklerini LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'events', ['agency_id', A]))));
await t('rehber kendi seferine etkinlik ekler', () => assertSucceeds(setDoc(doc(R(), 'events', 'yeniE1'), evNew('tripM'))));
await t('rehber başka sefere etkinlik EKLEYEMEZ', () => assertFails(setDoc(doc(R(), 'events', 'yeniE2'), evNew('tripX'))));
await t('rehber acente geneli etkinlik EKLEYEMEZ', () => assertFails(setDoc(doc(R(), 'events', 'yeniE3'), evNew(null))));
await t('rehber başka acente kimliğiyle EKLEYEMEZ', () => assertFails(setDoc(doc(R(), 'events', 'yeniE4'), evNew('tripM', { agency_id: B }))));
await t('rehber kendi seferinin etkinliğini düzenler', () => assertSucceeds(updateDoc(doc(R(), 'events', 'eM'), { title: 'Değişti' })));
await t('rehber etkinliği başka sefere TAŞIYAMAZ', () => assertFails(updateDoc(doc(R(), 'events', 'eM'), { trip_id: 'tripX' })));
await t('rehber başka seferin etkinliğini DÜZENLEYEMEZ', () => assertFails(updateDoc(doc(R(), 'events', 'eX'), { title: 'x' })));
await t('rehber kendi seferinin etkinliğini siler', () => assertSucceeds(deleteDoc(doc(R(), 'events', 'eM2'))));
await t('rehber genel etkinliği SİLEMEZ', () => assertFails(deleteDoc(doc(R(), 'events', 'eGen'))));

console.log('--- notifications');
const nNew = (trip, over = {}) => ({ title: 'D', message: 'm', user_token: null, agency_id: A, trip_id: trip, created_at: serverTimestamp(), ...over });
await t('rehber acente duyurularını listeler (where agency_id)', () => assertSucceeds(getDocs(q(R(), 'notifications', ['agency_id', A]))));
await t('rehber başka acentenin duyurusunu OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'notifications', 'nB'))));
await t('rehber kendi seferine duyuru oluşturur', () => assertSucceeds(setDoc(doc(R(), 'notifications', 'yeniN1'), nNew('tripM'))));
await t('rehber başka sefere duyuru OLUŞTURAMAZ', () => assertFails(setDoc(doc(R(), 'notifications', 'yeniN2'), nNew('tripX'))));
await t('rehber acente geneli duyuru OLUŞTURAMAZ', () => { const d = nNew(''); delete d.trip_id; return assertFails(setDoc(doc(R(), 'notifications', 'yeniN3'), d)); });
await t('rehber başka acenteye duyuru OLUŞTURAMAZ', () => assertFails(setDoc(doc(R(), 'notifications', 'yeniN4'), nNew('tripM', { agency_id: B }))));
await t('rehber duyuru DÜZENLEYEMEZ', () => assertFails(updateDoc(doc(R(), 'notifications', 'yeniN1'), { title: 'x' })));
await t('rehber duyuru SİLEMEZ', () => assertFails(deleteDoc(doc(R(), 'notifications', 'yeniN1'))));

console.log('--- sos_alerts');
await t('rehber kendi seferinin uyarısını okur', () => assertSucceeds(getDoc(doc(R(), 'sos_alerts', 'sM'))));
await t('rehber kendi seferinin uyarılarını listeler (where trip_id)', () => assertSucceeds(getDocs(q(R(), 'sos_alerts', ['trip_id', 'tripM'], ['status', 'active']))));
await t('rehber rehber_uid ile bağlı hacının uyarısını okur', () => assertSucceeds(getDoc(doc(R(), 'sos_alerts', 's3'))));
await t('rehber başka seferin uyarısını OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'sos_alerts', 'sX'))));
await t('rehber acente uyarılarını LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'sos_alerts', ['agency_id', A]))));
await t('rehber başka acentenin uyarısını OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'sos_alerts', 'sB'))));
await t('rehber "gördüm" işaretler', () => assertSucceeds(updateDoc(doc(R(), 'sos_alerts', 'sM'),
  { acked_by: 'rh', acked_by_name: 'Rehber A', acked_at: serverTimestamp(), updated_at: serverTimestamp() })));
await t('rehber çözer', () => assertSucceeds(updateDoc(doc(R(), 'sos_alerts', 'sM2'),
  { status: 'resolved', resolved_by: 'rh', resolved_by_name: 'Rehber A', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('rehber bağlı hacının uyarısını çözer', () => assertSucceeds(updateDoc(doc(R(), 'sos_alerts', 's3'),
  { status: 'resolved', resolved_by: 'rh', resolved_by_name: 'Rehber A', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('rehber başka seferin uyarısını "gördüm" İŞARETLEYEMEZ', () => assertFails(updateDoc(doc(R(), 'sos_alerts', 'sX'),
  { acked_by: 'rh', acked_by_name: 'R', acked_at: serverTimestamp(), updated_at: serverTimestamp() })));
// SOS aracılığı: aynı acentenin rehberi sefer kapsamı dışında da kapatma paketini (resolved/cancelled) taşıyabilir.
await t('rehber başka seferin uyarısını aynı acente olduğu için kapatabilir (aracılık)', () => assertSucceeds(updateDoc(doc(R(), 'sos_alerts', 'sX'),
  { status: 'resolved', resolved_by: 'rh', resolved_by_name: 'R', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('rehber SOS AÇAMAZ', () => assertFails(setDoc(doc(R(), 'sos_alerts', 'yeniS'), { uid: 'rh', agency_id: A, status: 'active',
  created_at: serverTimestamp(), updated_at: serverTimestamp() })));
await t('rehber SOS SİLEMEZ', () => assertFails(deleteDoc(doc(R(), 'sos_alerts', 'sM'))));

console.log('--- katılım kodları / talepler / acente');
await t('rehber katılım kodlarını LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'agency_codes', ['agency_id', A]))));
await t('rehber katılım kodu OLUŞTURAMAZ', () => assertFails(setDoc(doc(R(), 'agency_codes', 'GHJKLM'), { agency_id: A, agency_name: 'A',
  created_at: serverTimestamp(), expires_at: Timestamp.fromMillis(Date.now() + 86400000) })));
await t('rehber katılım kodu SİLEMEZ', () => assertFails(deleteDoc(doc(R(), 'agency_codes', 'ABCDEF'))));
await t('rehber katılım taleplerini LİSTELEYEMEZ', () => assertFails(getDocs(q(R(), 'agency_link_requests', ['agency_id', A]))));
await t('rehber katılım talebini OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'agency_link_requests', 'bir1'))));
await t('rehber katılım onayı VEREMEZ', () => assertFails(updateDoc(doc(R(), 'users', 'g1'), { agency_id: A, updated_at: serverTimestamp() })));
await t('rehber acente belgesini okur', () => assertSucceeds(getDoc(doc(R(), 'agencies', A))));
await t('rehber acente belgesini YAZAMAZ', () => assertFails(updateDoc(doc(R(), 'agencies', A), { name: 'x' })));

console.log('--- var olan davranış (misafir / acente_admin / web paneli)');
const AA = () => as('aa');
await t('web: acente_admin agencies/{id} get', () => assertSucceeds(getDoc(doc(AA(), 'agencies', A))));
await t('web: acente_admin users where agency_id + user_type=misafir', () => assertSucceeds(getDocs(q(AA(), 'users', ['agency_id', A], ['user_type', 'misafir']))));
await t('web: acente_admin users count()', () => assertSucceeds(getCountFromServer(q(AA(), 'users', ['agency_id', A], ['user_type', 'misafir']))));
await t('web: acente_admin trips where agency_id', () => assertSucceeds(getDocs(q(AA(), 'trips', ['agency_id', A]))));
await t('web: acente_admin trips count()', () => assertSucceeds(getCountFromServer(q(AA(), 'trips', ['agency_id', A]))));
await t('web: acente_admin hotels where agency_id', () => assertSucceeds(getDocs(q(AA(), 'hotels', ['agency_id', A]))));
await t('web: acente_admin hotels count()', () => assertSucceeds(getCountFromServer(q(AA(), 'hotels', ['agency_id', A]))));
await t('acente_admin sabit kimlikli trip_managers yazar', () => assertSucceeds(setDoc(doc(AA(), 'trip_managers', 'tripX_rh'),
  { id: 'tripX_rh', trip_id: 'tripX', user_id: 'rh', agency_id: A, created_at: serverTimestamp() })));
await t('atamadan sonra rehber o seferin hacısını okur', () => assertSucceeds(getDoc(doc(R(), 'users', 'gX'))));
await t('acente_admin atamayı siler', () => assertSucceeds(deleteDoc(doc(AA(), 'trip_managers', 'tripX_rh'))));
await t('atama silinince rehber OKUYAMAZ', () => assertFails(getDoc(doc(R(), 'users', 'gX'))));
await t('acente_admin acentenin tüm atamalarını listeler', () => assertSucceeds(getDocs(q(AA(), 'trip_managers', ['agency_id', A]))));
await t('misafir acente seferlerini listeler', () => assertSucceeds(getDocs(q(as('g1'), 'trips', ['agency_id', A]))));
await t('misafir acente etkinliklerini listeler', () => assertSucceeds(getDocs(q(as('g1'), 'events', ['agency_id', A]))));
await t('misafir acente duyurularını listeler', () => assertSucceeds(getDocs(q(as('g1'), 'notifications', ['agency_id', A]))));
await t('misafir başka hacıyı OKUYAMAZ', () => assertFails(getDoc(doc(as('g1'), 'users', 'g2'))));
await t('misafir etkinlik YAZAMAZ', () => assertFails(setDoc(doc(as('g1'), 'events', 'yeniE9'), evNew('tripM'))));
await t('acente_admin acente SOS listesini okur', () => assertSucceeds(getDocs(q(AA(), 'sos_alerts', ['agency_id', A]))));
await t('başka acentenin rehberi A seferini OKUYAMAZ', () => assertFails(getDoc(doc(as('rhB'), 'trips', 'tripM'))));

console.log('--- uygulamanın gerçek sorguları (koordinatör listesi)');
const Q = (db, col, ...w) => q(db, col, ...w);
await t('1 trip_managers user_id + agency_id', () => assertSucceeds(getDocs(Q(R(), 'trip_managers', ['user_id', 'rh'], ['agency_id', A]))));
await t('1 başka kullanıcının atamaları RED', () => assertFails(getDocs(Q(R(), 'trip_managers', ['user_id', 'aa'], ['agency_id', A]))));
await t('3 users mekke_seferi_id + agency_id', () => assertSucceeds(getDocs(Q(R(), 'users', ['mekke_seferi_id', 'tripM'], ['agency_id', A]))));
await t('3 users medine_seferi_id + agency_id', () => assertSucceeds(getDocs(Q(R(), 'users', ['medine_seferi_id', 'tripM'], ['agency_id', A]))));
await t('3 başka sefer + agency_id RED', () => assertFails(getDocs(Q(R(), 'users', ['mekke_seferi_id', 'tripX'], ['agency_id', A]))));
await t('3 başka acente RED', () => assertFails(getDocs(Q(R(), 'users', ['mekke_seferi_id', 'tripB'], ['agency_id', B]))));
await t('4 users rehber_uid + agency_id', () => assertSucceeds(getDocs(Q(R(), 'users', ['rehber_uid', 'rh'], ['agency_id', A]))));
await t('4 başka acentede rehber_uid RED', () => assertFails(getDocs(Q(R(), 'users', ['rehber_uid', 'rh'], ['agency_id', B]))));
await t('5 hotels agency_id + trip_id', () => assertSucceeds(getDocs(Q(R(), 'hotels', ['agency_id', A], ['trip_id', 'tripM']))));
await t('5 hotels/{id} get', () => assertSucceeds(getDoc(doc(R(), 'hotels', 'hM'))));
await t('5 başka seferin otelleri RED', () => assertFails(getDocs(Q(R(), 'hotels', ['agency_id', A], ['trip_id', 'tripX']))));
await t('6 rooms agency_id + hotel_id', () => assertSucceeds(getDocs(Q(R(), 'rooms', ['agency_id', A], ['hotel_id', 'hM']))));
await t('6 başka otelin odaları RED', () => assertFails(getDocs(Q(R(), 'rooms', ['agency_id', A], ['hotel_id', 'hX']))));
await t('7 events agency_id + trip_id', () => assertSucceeds(getDocs(Q(R(), 'events', ['agency_id', A], ['trip_id', 'tripM']))));
await t('7 başka seferin etkinlikleri RED', () => assertFails(getDocs(Q(R(), 'events', ['agency_id', A], ['trip_id', 'tripX']))));
await t('8 notifications agency_id + trip_id', () => assertSucceeds(getDocs(Q(R(), 'notifications', ['agency_id', A], ['trip_id', 'tripM']))));
await t('8 başka acentenin duyuruları RED', () => assertFails(getDocs(Q(R(), 'notifications', ['agency_id', B], ['trip_id', 'tripB']))));
await t('8 duyuru oluşturma alanları {title,message,user_token,agency_id,trip_id,created_at}', () => assertSucceeds(setDoc(doc(R(), 'notifications', 'yeniN8'),
  { title: 'T', message: 'M', user_token: null, agency_id: A, trip_id: 'tripM', created_at: serverTimestamp() })));
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  const sos = (id, uid, trip, ag = A) => setDoc(doc(db, 'sos_alerts', id), { uid, agency_id: ag, user_name: uid, user_tel: '5', trip_id: trip,
    trip_name: '', hotel_name: '', status: 'active', created_at: ts, updated_at: ts });
  await sos('q9', 'g1', 'tripM'); await sos('q10', 'g3', 'tripX'); await sos('q10b', 'g3', 'tripX');
});
await t('9 sos status + agency_id + trip_id', () => assertSucceeds(getDocs(Q(R(), 'sos_alerts', ['status', 'active'], ['agency_id', A], ['trip_id', 'tripM']))));
await t('9 başka seferin sos listesi RED', () => assertFails(getDocs(Q(R(), 'sos_alerts', ['status', 'active'], ['agency_id', A], ['trip_id', 'tripX']))));
await t('10 sos status + agency_id + uid (rehber_uid bağlı hacı)', () => assertSucceeds(getDocs(Q(R(), 'sos_alerts', ['status', 'active'], ['agency_id', A], ['uid', 'g3']))));
await t('10 bağlı olmayan hacının sos listesi RED', () => assertFails(getDocs(Q(R(), 'sos_alerts', ['status', 'active'], ['agency_id', A], ['uid', 'gX']))));
await t('10 başka acentede uid sorgusu RED', () => assertFails(getDocs(Q(R(), 'sos_alerts', ['status', 'active'], ['agency_id', B], ['uid', 'gB']))));
await t('10 bağlı hacının uyarısında "gördüm"', () => assertSucceeds(updateDoc(doc(R(), 'sos_alerts', 'q10'),
  { acked_by: 'rh', acked_by_name: 'Rehber A', acked_at: serverTimestamp(), updated_at: serverTimestamp() })));
await t('10 bağlı hacının uyarısında "çözüldü"', () => assertSucceeds(updateDoc(doc(R(), 'sos_alerts', 'q10b'),
  { status: 'resolved', resolved_by: 'rh', resolved_by_name: 'Rehber A', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('acente_admin hacının rehber_uid alanını siler', () => assertSucceeds(updateDoc(doc(as('aa'), 'users', 'g2'), { rehber_uid: deleteField() })));
await t('misafir seferinin rehberinin belgesini okur', () => assertSucceeds(getDoc(doc(as('g1'), 'users', 'rh'))));

console.log('--- telsiz (rehber yalnız kendi seferi)');
const tz = (trip, over = {}) => ({ agency_id: A, trip_id: trip, live: true, speaker_uid: '', speaker_name: '', ...over });
await t('rehber kendi seferinin yayınını açar', () => assertSucceeds(setDoc(doc(R(), 'telsiz', `${A}_tripM`), tz('tripM'))));
await t('rehber yayını günceller (söz verir)', () => assertSucceeds(updateDoc(doc(R(), 'telsiz', `${A}_tripM`), { speaker_uid: 'g1', speaker_name: 'Ayşe' })));
await t('rehber başka seferin yayınını AÇAMAZ', () => assertFails(setDoc(doc(R(), 'telsiz', `${A}_tripX`), tz('tripX'))));
await t('rehber acente geneli (all) yayını AÇAMAZ', () => assertFails(setDoc(doc(R(), 'telsiz', `${A}_all`), tz('all'))));
await t('rehber başka acentenin yayınını AÇAMAZ', () => assertFails(setDoc(doc(R(), 'telsiz', `${B}_tripB`), tz('tripB', { agency_id: B }))));
await t('rehber kimliği tutmayan belge AÇAMAZ', () => assertFails(setDoc(doc(R(), 'telsiz', `${A}_xyz`), tz('tripM'))));
await t('misafir söz ister', () => assertSucceeds(setDoc(doc(as('g1'), 'telsiz', `${A}_tripM`, 'talk_requests', 'g1'),
  { uid: 'g1', name: 'Ayşe', requested_at: serverTimestamp() })));
await t('rehber söz isteklerini okur', () => assertSucceeds(getDocs(collection(R(), 'telsiz', `${A}_tripM`, 'talk_requests'))));
await t('rehber söz isteğini siler', () => assertSucceeds(deleteDoc(doc(R(), 'telsiz', `${A}_tripM`, 'talk_requests', 'g1'))));
await t('acente_admin başka seferin yayınını açar (değişmedi)', () => assertSucceeds(setDoc(doc(as('aa'), 'telsiz', `${A}_tripX`), tz('tripX'))));
await t('rehber başka seferin yayınını SİLEMEZ', () => assertFails(deleteDoc(doc(R(), 'telsiz', `${A}_tripX`))));
await t('rehber başka seferin söz isteklerini OKUYAMAZ', () => assertFails(getDocs(collection(R(), 'telsiz', `${A}_tripX`, 'talk_requests'))));
await t('rehber kendi yayınını siler', () => assertSucceeds(deleteDoc(doc(R(), 'telsiz', `${A}_tripM`))));
await t('misafir yayın AÇAMAZ (değişmedi)', () => assertFails(setDoc(doc(as('g1'), 'telsiz', `${A}_tripM`), tz('tripM'))));

// ------------------------------------------------------------------------- RTDB
console.log('--- RTDB roles / guide_assignments / locations');
await env.withSecurityRulesDisabled(async (ctx) => {
  const r = ctx.database();
  await set(ref(r, 'roles'), {
    rh: { role: 'rehber', agencyId: A }, rh2: { role: 'rehber', agencyId: A }, rhB: { role: 'rehber', agencyId: B },
    aa: { role: 'acente_admin', agencyId: A }, aB: { role: 'acente_admin', agencyId: B },
    yon: { role: 'yonetici', agencyId: '' }, sa: { role: 'super_admin', agencyId: '' },
    g1: { role: 'misafir', agencyId: A }, g2: { role: 'misafir', agencyId: A }, gX: { role: 'misafir', agencyId: A },
    gB: { role: 'misafir', agencyId: B },
  });
  const now = Date.now();
  const L = (n) => ({ latitude: 21.4, longitude: 39.8, timestamp: now, userName: n });
  await set(ref(r, 'locations'), { [A]: { g1: L('g1'), g2: L('g2'), gX: L('gX'), rh: L('rh'), aa: L('aa') }, [B]: { gB: L('gB') } });
  await set(ref(r, 'guide_assignments/rh'), { g1: true });
  await set(ref(r, 'guide_assignments/rh2'), { g2: true });
});
const rdb = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).database();
const loc = () => ({ latitude: 21.42, longitude: 39.82, timestamp: Date.now(), accuracy: 10, userName: 'R' });

await t('acente_admin rehber rolü yazar (kendi acentesi)', () => assertSucceeds(set(ref(rdb('aa'), 'roles/yeniRh'), { role: 'rehber', agencyId: A })));
await t('acente_admin başka acenteye rehber rolü YAZAMAZ', () => assertFails(set(ref(rdb('aa'), 'roles/yeniRhB'), { role: 'rehber', agencyId: B })));
await t('acente_admin acente_admin rolü YAZAMAZ', () => assertFails(set(ref(rdb('aa'), 'roles/yeniAA'), { role: 'acente_admin', agencyId: A })));
await t('acente_admin misafir rolü yazar (değişmedi)', () => assertSucceeds(set(ref(rdb('aa'), 'roles/yeniG'), { role: 'misafir', agencyId: A })));
await t('acente_admin misafiri rehbere çevirir', () => assertSucceeds(set(ref(rdb('aa'), 'roles/yeniG'), { role: 'rehber', agencyId: A })));
await t('acente_admin rehber rolünü siler', () => assertSucceeds(remove(ref(rdb('aa'), 'roles/yeniG'))));
await t('acentesiz rehber rolü OLMAZ (validate)', () => assertFails(set(ref(rdb('yon'), 'roles/yeniRh5'), { role: 'rehber', agencyId: '' })));
await t('yönetici rehber rolü yazar', () => assertSucceeds(set(ref(rdb('yon'), 'roles/yeniRh6'), { role: 'rehber', agencyId: B })));
await t('rehber kendi rolünü DEĞİŞTİREMEZ', () => assertFails(set(ref(rdb('rh'), 'roles/rh'), { role: 'acente_admin', agencyId: A })));
await t('rehber başkasına rol YAZAMAZ', () => assertFails(set(ref(rdb('rh'), 'roles/yeniX'), { role: 'misafir', agencyId: A })));

await t('acente_admin guide_assignments yazar', () => assertSucceeds(set(ref(rdb('aa'), 'guide_assignments/rh/g2'), true)));
await t('acente_admin çoklu güncelleme ile yazar', () => assertSucceeds(update(ref(rdb('aa')), { 'guide_assignments/rh/gX': true })));
await t('acente_admin başka acentenin hacısını ATAYAMAZ', () => assertFails(set(ref(rdb('aa'), 'guide_assignments/rh/gB'), true)));
await t('acente_admin başka acentenin rehberine ATAYAMAZ', () => assertFails(set(ref(rdb('aa'), 'guide_assignments/rhB/g1'), true)));
await t('başka acentenin admini ATAYAMAZ', () => assertFails(set(ref(rdb('aB'), 'guide_assignments/rh/g1'), true)));
await t('rehber olmayana atama OLMAZ', () => assertFails(set(ref(rdb('aa'), 'guide_assignments/aa/g1'), true)));
await t('true dışında değer OLMAZ', () => assertFails(set(ref(rdb('aa'), 'guide_assignments/rh/g2'), 'evet')));
await t('rehber kendine hacı ATAYAMAZ', () => assertFails(set(ref(rdb('rh'), 'guide_assignments/rh/gB'), true)));
await t('genel yönetici yazar', () => assertSucceeds(set(ref(rdb('yon'), 'guide_assignments/rhB/gB'), true)));
await t('rehber kendi atama listesini okur', () => assertSucceeds(get(ref(rdb('rh'), 'guide_assignments/rh'))));
await t('rehber başka rehberin listesini OKUYAMAZ', () => assertFails(get(ref(rdb('rh'), 'guide_assignments/rh2'))));
await t('rehber tüm guide_assignments OKUYAMAZ', () => assertFails(get(ref(rdb('rh'), 'guide_assignments'))));
await t('acente_admin kendi rehberinin listesini okur', () => assertSucceeds(get(ref(rdb('aa'), 'guide_assignments/rh'))));
await t('başka acentenin admini OKUYAMAZ', () => assertFails(get(ref(rdb('aB'), 'guide_assignments/rh'))));
await t('misafir OKUYAMAZ', () => assertFails(get(ref(rdb('g1'), 'guide_assignments/rh'))));
await t('acente_admin atamayı siler', () => assertSucceeds(remove(ref(rdb('aa'), 'guide_assignments/rh/gX'))));

await t('rehber atanmış hacının konumunu okur', () => assertSucceeds(get(ref(rdb('rh'), `locations/${A}/g1`))));
await t('rehber atanmamış hacının konumunu OKUYAMAZ', () => assertFails(get(ref(rdb('rh'), `locations/${A}/gX`))));
await t('rehber acente konum düğümünün TAMAMINI okuyamaz', () => assertFails(get(ref(rdb('rh'), `locations/${A}`))));
await t('rehber başka acentenin konumunu OKUYAMAZ', () => assertFails(get(ref(rdb('rh'), `locations/${B}/gB`))));
await t('rehber kendi konumunu yazar', () => assertSucceeds(set(ref(rdb('rh'), `locations/${A}/rh`), loc())));
await t('rehber başkasının konumunu YAZAMAZ', () => assertFails(set(ref(rdb('rh'), `locations/${A}/g1`), loc())));
await t('misafir rehberin konumunu okur', () => assertSucceeds(get(ref(rdb('g1'), `locations/${A}/rh`))));
await t('misafir başka hacının konumunu OKUYAMAZ', () => assertFails(get(ref(rdb('g1'), `locations/${A}/g2`))));
await t('acente_admin acente düğümünü okur (değişmedi)', () => assertSucceeds(get(ref(rdb('aa'), `locations/${A}`))));

console.log('--- RTDB: acente_admin çok yollu güncellemeler');
await t('kökte çok yollu update: atama true + null', () => assertSucceeds(update(ref(rdb('aa')), {
  'guide_assignments/rh/g2': true, 'guide_assignments/rh/gX': true, 'guide_assignments/rh/g1': null })));
await t('kökte çok yollu update: başka acentenin hacısı varsa tümü RED', () => assertFails(update(ref(rdb('aa')), {
  'guide_assignments/rh/g2': true, 'guide_assignments/rh/gB': true })));
await t('kökte çok yollu update: roles + guide_assignments', () => assertSucceeds(update(ref(rdb('aa')), {
  'roles/rhY': { role: 'rehber', agencyId: A }, 'guide_assignments/rh/g1': true })));
await t('rehber silinince guide_assignments/{R} null + roles null (çok yollu)', () => assertSucceeds(update(ref(rdb('aa')), {
  'guide_assignments/rh2': null, 'roles/rh2': null })));
await t('acente_admin guide_assignments/{R} düğümünü null yapar', () => assertSucceeds(set(ref(rdb('aa'), 'guide_assignments/rh'), null)));
await t('acente_admin guide_assignments/{R} düğümüne toptan YAZAMAZ (yalnız silme)', () => assertFails(set(ref(rdb('aa'), 'guide_assignments/rh'), { g1: true })));
await t('başka acentenin admini guide_assignments/{R} SİLEMEZ', () => assertFails(set(ref(rdb('aB'), 'guide_assignments/rh2'), null)));
await t('rehber kendi guide_assignments düğümünü SİLEMEZ', () => assertFails(set(ref(rdb('rhB'), 'guide_assignments/rhB'), null)));
await t('genel yönetici guide_assignments/{R} siler', () => assertSucceeds(set(ref(rdb('yon'), 'guide_assignments/rhB'), null)));

console.log(`\nRehber: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
