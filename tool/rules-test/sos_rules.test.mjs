// SOS – Kayboldum kuralları: Firestore sos_alerts (lib/features/sos).
// Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import {
  doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, query, where, serverTimestamp, Timestamp,
} from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-sos',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();

const A = 'ag_A', B = 'ag_B';
const ts = new Date('2026-01-01T00:00:00Z');
const admin = async (fn) => env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));

await admin(async (db) => {
  const u = (id, d) => setDoc(doc(db, 'users', id), d);
  await u('g1', { user_type: 'misafir', agency_id: A, user_name: 'Ayşe' });
  await u('g2', { user_type: 'misafir', agency_id: A, user_name: 'Fatma' });
  await u('gB', { user_type: 'misafir', agency_id: B, user_name: 'Ali' });
  await u('g0', { user_type: 'misafir', agency_id: '', user_name: 'Acentesiz' });
  await u('aa', { user_type: 'acente_admin', agency_id: A, user_name: 'Rehber A' });
  await u('aB', { user_type: 'acente_admin', agency_id: B, user_name: 'Rehber B' });
  await u('yon', { user_type: 'yonetici', agency_id: '' });
  await u('sa', { user_type: 'super_admin', agency_id: '' });
  await u('esn', { user_type: 'esnaf', agency_id: A, shop_id: 'S1' });
  const base = { uid: 'g1', agency_id: A, user_name: 'Ayşe', user_tel: '555', trip_id: 't1', trip_name: 'Mekke',
    hotel_name: 'Otel', latitude: 21.42, longitude: 39.82, accuracy: 12, location_at: ts, created_at: ts, updated_at: ts };
  await setDoc(doc(db, 'sos_alerts', 'act1'), { ...base, status: 'active' });
  await setDoc(doc(db, 'sos_alerts', 'act2'), { ...base, status: 'active' });
  await setDoc(doc(db, 'sos_alerts', 'act3'), { ...base, status: 'active' });
  await setDoc(doc(db, 'sos_alerts', 'res1'), { ...base, status: 'resolved' });
  await setDoc(doc(db, 'sos_alerts', 'actB'), { ...base, uid: 'gB', agency_id: B, status: 'active' });
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).firestore();
const anon = () => env.unauthenticatedContext().firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}

const alert = (uid, agency, over = {}) => ({
  uid, agency_id: agency, user_name: 'X', user_tel: '555', trip_id: 't1', trip_name: 'Mekke', hotel_name: 'Otel',
  status: 'active', latitude: 21.4, longitude: 39.8, accuracy: 10, location_at: Timestamp.now(),
  created_at: serverTimestamp(), updated_at: serverTimestamp(), ...over,
});
let n = 0;
const nid = () => 'new' + (++n);

console.log('--- Oluşturma');
await t('misafir kendi adına kendi acentesine açar', () => assertSucceeds(setDoc(doc(as('g1'), 'sos_alerts', nid()), alert('g1', A))));
await t('konumsuz (null) açabilir', () => assertSucceeds(setDoc(doc(as('g1'), 'sos_alerts', nid()),
  alert('g1', A, { latitude: null, longitude: null, accuracy: null, location_at: null }))));
await t('başkası adına AÇAMAZ', () => assertFails(setDoc(doc(as('g1'), 'sos_alerts', nid()), alert('g2', A))));
await t('başka acenteye AÇAMAZ', () => assertFails(setDoc(doc(as('g1'), 'sos_alerts', nid()), alert('g1', B))));
await t('acentesiz misafir AÇAMAZ', () => assertFails(setDoc(doc(as('g0'), 'sos_alerts', nid()), alert('g0', ''))));
await t('status resolved ile AÇAMAZ', () => assertFails(setDoc(doc(as('g1'), 'sos_alerts', nid()), alert('g1', A, { status: 'resolved' }))));
await t('istemci zamanıyla AÇAMAZ', () => assertFails(setDoc(doc(as('g1'), 'sos_alerts', nid()), alert('g1', A, { created_at: Timestamp.now() }))));
await t('bilinmeyen alanla AÇAMAZ', () => assertFails(setDoc(doc(as('g1'), 'sos_alerts', nid()), alert('g1', A, { acked_by: 'aa' }))));
await t('enlem aralık dışı AÇAMAZ', () => assertFails(setDoc(doc(as('g1'), 'sos_alerts', nid()), alert('g1', A, { latitude: 95 }))));
await t('acente admini (misafir değil) AÇAMAZ', () => assertFails(setDoc(doc(as('aa'), 'sos_alerts', nid()), alert('aa', A))));
await t('oturumsuz AÇAMAZ', () => assertFails(setDoc(doc(anon(), 'sos_alerts', nid()), alert('g1', A))));

console.log('--- Okuma');
await t('misafir kendi uyarısını okur', () => assertSucceeds(getDoc(doc(as('g1'), 'sos_alerts', 'act1'))));
await t('misafir kendi aktiflerini listeler', () => assertSucceeds(getDocs(query(collection(as('g1'), 'sos_alerts'),
  where('uid', '==', 'g1'), where('status', '==', 'active')))));
await t('aynı acentedeki başka misafir OKUYAMAZ', () => assertFails(getDoc(doc(as('g2'), 'sos_alerts', 'act1'))));
await t('misafir acente listesini OKUYAMAZ', () => assertFails(getDocs(query(collection(as('g2'), 'sos_alerts'), where('agency_id', '==', A)))));
await t('acente admini kendi acentesini listeler', () => assertSucceeds(getDocs(query(collection(as('aa'), 'sos_alerts'),
  where('agency_id', '==', A), where('status', '==', 'active')))));
await t('acente admini başka acenteyi OKUYAMAZ', () => assertFails(getDoc(doc(as('aB'), 'sos_alerts', 'act1'))));
await t('genel yönetici tüm aktifleri listeler', () => assertSucceeds(getDocs(query(collection(as('yon'), 'sos_alerts'), where('status', '==', 'active')))));
await t('esnaf OKUYAMAZ', () => assertFails(getDoc(doc(as('esn'), 'sos_alerts', 'act1'))));

console.log('--- Misafir güncelleme');
await t('misafir konumunu günceller', () => assertSucceeds(updateDoc(doc(as('g1'), 'sos_alerts', 'act1'),
  { latitude: 21.5, longitude: 39.9, accuracy: 8, location_at: Timestamp.now(), updated_at: serverTimestamp() })));
await t('misafir "Bulundum" ile kapatır', () => assertSucceeds(updateDoc(doc(as('g1'), 'sos_alerts', 'act1'),
  { status: 'resolved', resolved_by: 'g1', resolved_by_name: 'Ayşe', resolved_at: serverTimestamp(), resolution: 'found', updated_at: serverTimestamp() })));
await t('kapanmış uyarıda konum GÜNCELLEYEMEZ', () => assertFails(updateDoc(doc(as('g1'), 'sos_alerts', 'act1'),
  { latitude: 21.6, updated_at: serverTimestamp() })));
await t('misafir acenteyi DEĞİŞTİREMEZ', () => assertFails(updateDoc(doc(as('g1'), 'sos_alerts', 'act2'),
  { agency_id: B, updated_at: serverTimestamp() })));
await t('misafir "gördüm" YAZAMAZ', () => assertFails(updateDoc(doc(as('g1'), 'sos_alerts', 'act2'),
  { acked_by: 'g1', acked_by_name: 'x', acked_at: serverTimestamp(), updated_at: serverTimestamp() })));
await t('misafir resolution=resolved YAZAMAZ', () => assertFails(updateDoc(doc(as('g1'), 'sos_alerts', 'act2'),
  { status: 'resolved', resolved_by: 'g1', resolved_by_name: 'A', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('başka misafir GÜNCELLEYEMEZ', () => assertFails(updateDoc(doc(as('g2'), 'sos_alerts', 'act2'),
  { latitude: 21.5, updated_at: serverTimestamp() })));

console.log('--- Rehber / yönetici');
await t('acente admini "gördüm" işaretler', () => assertSucceeds(updateDoc(doc(as('aa'), 'sos_alerts', 'act2'),
  { acked_by: 'aa', acked_by_name: 'Rehber A', acked_at: serverTimestamp(), updated_at: serverTimestamp() })));
await t('acente admini çözer', () => assertSucceeds(updateDoc(doc(as('aa'), 'sos_alerts', 'act2'),
  { status: 'resolved', resolved_by: 'aa', resolved_by_name: 'Rehber A', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('çözülmüşü yeniden AÇAMAZ', () => assertFails(updateDoc(doc(as('aa'), 'sos_alerts', 'res1'),
  { status: 'active', acked_by: 'aa', acked_by_name: 'R', acked_at: serverTimestamp(), updated_at: serverTimestamp() })));
await t('acente admini konumu DEĞİŞTİREMEZ', () => assertFails(updateDoc(doc(as('aa'), 'sos_alerts', 'act3'),
  { latitude: 1, updated_at: serverTimestamp() })));
await t('başka acentenin admini ÇÖZEMEZ', () => assertFails(updateDoc(doc(as('aB'), 'sos_alerts', 'act3'),
  { status: 'resolved', resolved_by: 'aB', resolved_by_name: 'R', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('başkası adına çözüldü YAZAMAZ', () => assertFails(updateDoc(doc(as('aa'), 'sos_alerts', 'act3'),
  { status: 'resolved', resolved_by: 'aB', resolved_by_name: 'R', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));
await t('genel yönetici başka acentede çözer', () => assertSucceeds(updateDoc(doc(as('yon'), 'sos_alerts', 'actB'),
  { status: 'resolved', resolved_by: 'yon', resolved_by_name: 'Y', resolved_at: serverTimestamp(), resolution: 'resolved', updated_at: serverTimestamp() })));

console.log('--- Silme');
await t('misafir SİLEMEZ', () => assertFails(deleteDoc(doc(as('g1'), 'sos_alerts', 'act3'))));
await t('acente admini SİLEMEZ', () => assertFails(deleteDoc(doc(as('aa'), 'sos_alerts', 'act3'))));
await t('süper admin siler', () => assertSucceeds(deleteDoc(doc(as('sa'), 'sos_alerts', 'act3'))));


// ---- Çevrimdışı/mesh genişlemesi ----------------------------------------------------------
await admin(async (db) => {
  await setDoc(doc(db, 'users', 'rh1'), { user_type: 'rehber', agency_id: A, user_name: 'Rehber 1' });
  await setDoc(doc(db, 'users', 'rhB'), { user_type: 'rehber', agency_id: B, user_name: 'Rehber B' });
  await setDoc(doc(db, 'users', 'g3'), { user_type: 'misafir', agency_id: A, user_name: 'Zeynep' });
  const base = { uid: 'g1', agency_id: A, user_name: 'Ayşe', user_tel: '555', trip_id: 't1', trip_name: 'Mekke',
    hotel_name: 'Otel', latitude: 21.42, longitude: 39.82, accuracy: 12, location_at: ts, created_at: ts, updated_at: ts, status: 'active' };
  for (const id of ['rl1', 'rl2', 'rl3', 'rl4', 'rl5']) await setDoc(doc(db, 'sos_alerts', id), base);
  await setDoc(doc(db, 'sos_alerts', 'sos_aaaaaaaaaaaaaaaa'), { ...base, mesh_id: 'aaaaaaaaaaaaaaaa' });
  await setDoc(doc(db, 'sos_alerts', 'sos_bbbbbbbbbbbbbbbb'),
    { ...base, uid: 'g3', mesh_id: 'bbbbbbbbbbbbbbbb', relayed_by: 'rh1', relayed_by_name: 'Rehber 1' });
});
const M1 = '0123456789abcdef', M2 = 'fedcba9876543210', M3 = '00112233445566ff', M4 = 'a1b2c3d4e5f60718';
const sid = (m) => 'sos_' + m;
const relay = (uid, agency, by, m, over = {}) => alert(uid, agency, { mesh_id: m, relayed_by: by, relayed_by_name: 'Rehber', sos_type: 'lost', battery: 40, ...over });
const rdoc = (u, id) => doc(as(u), 'sos_alerts', id);

console.log('--- Mesh alanları (misafir)');
await t('sos_type + battery + mesh_id ile açar', () => assertSucceeds(setDoc(rdoc('g1', sid(M1)), alert('g1', A, { sos_type: 'health', battery: 55, mesh_id: M1 }))));
await t('mesh_id varken rastgele belge id AÇAMAZ', () => assertFails(setDoc(rdoc('g1', nid()), alert('g1', A, { mesh_id: M2 }))));
await t('yanlış belge id (başka mesh) AÇAMAZ', () => assertFails(setDoc(rdoc('g1', sid(M3)), alert('g1', A, { mesh_id: M2 }))));
await t('büyük harfli mesh_id AÇAMAZ', () => assertFails(setDoc(rdoc('g1', 'sos_ABCDEF0123456789'), alert('g1', A, { mesh_id: 'ABCDEF0123456789' }))));
await t('15 karakterli mesh_id AÇAMAZ', () => assertFails(setDoc(rdoc('g1', 'sos_' + M2.slice(1)), alert('g1', A, { mesh_id: M2.slice(1) }))));
await t('var olan mesh belgesini yeniden OLUŞTURAMAZ', () => assertFails(setDoc(rdoc('g1', sid(M1)), alert('g1', A, { sos_type: 'health', battery: 55, mesh_id: M1 }))));
await t('mesh_id olmadan rastgele id sürer', () => assertSucceeds(setDoc(rdoc('g1', nid()), alert('g1', A, { sos_type: 'other', battery: null }))));
await t('geçersiz sos_type AÇAMAZ', () => assertFails(setDoc(rdoc('g1', nid()), alert('g1', A, { sos_type: 'panic' }))));
await t('battery 101 AÇAMAZ', () => assertFails(setDoc(rdoc('g1', nid()), alert('g1', A, { battery: 101 }))));
await t('battery -1 AÇAMAZ', () => assertFails(setDoc(rdoc('g1', nid()), alert('g1', A, { battery: -1 }))));
await t('battery ondalık AÇAMAZ', () => assertFails(setDoc(rdoc('g1', nid()), alert('g1', A, { battery: 50.5 }))));
await t('battery 0 ve 100 açar', async () => {
  await assertSucceeds(setDoc(rdoc('g1', nid()), alert('g1', A, { battery: 0 })));
  await assertSucceeds(setDoc(rdoc('g1', nid()), alert('g1', A, { battery: 100 })));
});
await t('misafir sos_type + battery günceller', () => assertSucceeds(updateDoc(rdoc('g1', 'rl1'), { sos_type: 'separated', battery: 30, updated_at: serverTimestamp() })));
await t('misafir geçersiz battery GÜNCELLEYEMEZ', () => assertFails(updateDoc(rdoc('g1', 'rl1'), { battery: 500, updated_at: serverTimestamp() })));
await t('misafir geçersiz sos_type GÜNCELLEYEMEZ', () => assertFails(updateDoc(rdoc('g1', 'rl1'), { sos_type: 'x', updated_at: serverTimestamp() })));
await t('misafir mesh_id DEĞİŞTİREMEZ', () => assertFails(updateDoc(rdoc('g1', 'rl1'), { mesh_id: M4, updated_at: serverTimestamp() })));
await t('misafir relayed_by YAZAMAZ', () => assertFails(updateDoc(rdoc('g1', 'rl1'), { relayed_by: 'g1', updated_at: serverTimestamp() })));

console.log('--- Personel aracılığı: oluşturma');
await t('rehber acentenin hacısı adına açar', () => assertSucceeds(setDoc(rdoc('rh1', sid(M2)), relay('g2', A, 'rh1', M2))));
await t('acente admini hacı adına açar', () => assertSucceeds(setDoc(rdoc('aa', sid(M3)), relay('g2', A, 'aa', M3))));
await t('boş string alanlarla açar', () => assertSucceeds(setDoc(rdoc('rh1', sid(M4)),
  relay('g3', A, 'rh1', M4, { user_tel: '', trip_id: '', trip_name: '', hotel_name: '' }))));
await t('başka acentenin rehberi AÇAMAZ', () => assertFails(setDoc(rdoc('rhB', sid('1111111111111111')), relay('g1', A, 'rhB', '1111111111111111'))));
await t('başka acentenin hacısı adına (kendi acentesi yazılı) AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('2222222222222222')), relay('gB', A, 'rh1', '2222222222222222'))));
await t('agency_id başka acente AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('3333333333333333')), relay('gB', B, 'rh1', '3333333333333333'))));
await t('kendi adına aracılık AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('4444444444444444')), relay('rh1', A, 'rh1', '4444444444444444'))));
await t('relayed_by başkası AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('5555555555555555')), relay('g1', A, 'aa', '5555555555555555'))));
await t('yanlış belge id AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', 'sos_6666666666666666'), relay('g1', A, 'rh1', '7777777777777777'))));
await t('rastgele belge id AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', nid()), relay('g1', A, 'rh1', '8888888888888888'))));
await t('mesh_id olmadan AÇAMAZ', () => { const d = relay('g1', A, 'rh1', 'x'); delete d.mesh_id; return assertFails(setDoc(rdoc('rh1', nid()), d)); });
await t('users belgesi olmayan uid AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('9999999999999999')), relay('yok', A, 'rh1', '9999999999999999'))));
await t('uid 129 karakter AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('9999999999999990')), relay('u'.repeat(129), A, 'rh1', '9999999999999990'))));
await t('status resolved ile AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('aaaa00000000aaaa')), relay('g1', A, 'rh1', 'aaaa00000000aaaa', { status: 'resolved' }))));
await t('istemci zamanı AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('aaaa00000001aaaa')), relay('g1', A, 'rh1', 'aaaa00000001aaaa', { created_at: Timestamp.now() }))));
await t('relayed_by_name 101 karakter AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('aaaa00000002aaaa')), relay('g1', A, 'rh1', 'aaaa00000002aaaa', { relayed_by_name: 'r'.repeat(101) }))));
await t('bilinmeyen alanla AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('aaaa00000003aaaa')), relay('g1', A, 'rh1', 'aaaa00000003aaaa', { acked_by: 'rh1' }))));
await t('geçersiz enlem AÇAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('aaaa00000004aaaa')), relay('g1', A, 'rh1', 'aaaa00000004aaaa', { latitude: 100 }))));
await t('var olan belgeyi yeniden OLUŞTURAMAZ', () => assertFails(setDoc(rdoc('rh1', sid('bbbbbbbbbbbbbbbb')), relay('g3', A, 'rh1', 'bbbbbbbbbbbbbbbb'))));
await t('misafir başkası adına aracılık AÇAMAZ', () => assertFails(setDoc(rdoc('g2', sid('aaaa00000005aaaa')), relay('g1', A, 'g2', 'aaaa00000005aaaa'))));
await t('esnaf aracılık AÇAMAZ', () => assertFails(setDoc(rdoc('esn', sid('aaaa00000006aaaa')), relay('g1', A, 'esn', 'aaaa00000006aaaa'))));
await t('genel yönetici (acentesiz) aracılık AÇAMAZ', () => assertFails(setDoc(rdoc('yon', sid('aaaa00000007aaaa')), relay('g1', A, 'yon', 'aaaa00000007aaaa'))));

console.log('--- Personel aracılığı: okuma');
await t('aracı rehber kendi taşıdığı belgeyi okur', () => assertSucceeds(getDoc(rdoc('rh1', 'sos_bbbbbbbbbbbbbbbb'))));
await t('aracı rehber relayed_by sorgusuyla listeler', () => assertSucceeds(getDocs(query(collection(as('rh1'), 'sos_alerts'), where('relayed_by', '==', 'rh1')))));
await t('başka rehber taşınan belgeyi OKUYAMAZ', () => assertFails(getDoc(rdoc('rhB', 'sos_bbbbbbbbbbbbbbbb'))));
await t('rehber taşımadığı kapsam dışı belgeyi OKUYAMAZ', () => assertFails(getDoc(rdoc('rh1', 'rl2'))));

console.log('--- Personel aracılığı: güncelleme');
const loc = { latitude: 21.5, longitude: 39.9, accuracy: 9, location_at: Timestamp.now() };
await t('rehber konum/pil/tür tazeler', () => assertSucceeds(updateDoc(rdoc('rh1', 'rl2'),
  { ...loc, battery: 20, sos_type: 'health', relayed_by: 'rh1', relayed_by_name: 'Rehber 1', updated_at: serverTimestamp() })));
await t('acente admini konum tazeler', () => assertSucceeds(updateDoc(rdoc('aa', 'rl2'),
  { ...loc, relayed_by: 'aa', relayed_by_name: 'Rehber A', updated_at: serverTimestamp() })));
await t('relayed_by başkası GÜNCELLEYEMEZ', () => assertFails(updateDoc(rdoc('rh1', 'rl2'), { ...loc, relayed_by: 'aa', relayed_by_name: 'x', updated_at: serverTimestamp() })));
await t('relayed_by yazılmadan GÜNCELLEYEMEZ', () => assertFails(updateDoc(rdoc('rh1', 'rl3'), { ...loc, updated_at: serverTimestamp() })));
await t('başka acentenin rehberi GÜNCELLEYEMEZ', () => assertFails(updateDoc(rdoc('rhB', 'rl3'), { ...loc, relayed_by: 'rhB', relayed_by_name: 'x', updated_at: serverTimestamp() })));
await t('uid DEĞİŞTİREMEZ', () => assertFails(updateDoc(rdoc('rh1', 'rl3'), { uid: 'g2', relayed_by: 'rh1', relayed_by_name: 'x', updated_at: serverTimestamp() })));
await t('mesh_id DEĞİŞTİREMEZ', () => assertFails(updateDoc(rdoc('rh1', 'rl3'), { mesh_id: M4, relayed_by: 'rh1', relayed_by_name: 'x', updated_at: serverTimestamp() })));
await t('geçersiz battery GÜNCELLEYEMEZ', () => assertFails(updateDoc(rdoc('rh1', 'rl3'), { battery: 150, relayed_by: 'rh1', relayed_by_name: 'x', updated_at: serverTimestamp() })));
await t('status ile çözmeye KALKAMAZ (relay yolu)', () => assertFails(updateDoc(rdoc('rh1', 'rl3'), { status: 'resolved', relayed_by: 'rh1', relayed_by_name: 'x', updated_at: serverTimestamp() })));
await t('kapanmış uyarıyı TAZELEYEMEZ', () => assertFails(updateDoc(rdoc('rh1', 'res1'), { ...loc, relayed_by: 'rh1', relayed_by_name: 'x', updated_at: serverTimestamp() })));

console.log('--- Personel kapatma (resolution)');
const closeP = (who, name, res) => ({ status: 'resolved', resolved_by: who, resolved_by_name: name, resolved_at: serverTimestamp(), resolution: res, updated_at: serverTimestamp() });
await t('kapsam dışı rehber resolution=cancelled ile kapatır', () => assertSucceeds(updateDoc(rdoc('rh1', 'rl4'), closeP('rh1', 'Rehber 1', 'cancelled'))));
await t('acente admini resolution=cancelled ile kapatır', () => assertSucceeds(updateDoc(rdoc('aa', 'rl5'), closeP('aa', 'Rehber A', 'cancelled'))));
await t('personel resolution=found YAZAMAZ', () => assertFails(updateDoc(rdoc('aa', 'sos_aaaaaaaaaaaaaaaa'), closeP('aa', 'R', 'found'))));
await t('başka acentenin rehberi KAPATAMAZ', () => assertFails(updateDoc(rdoc('rhB', 'sos_aaaaaaaaaaaaaaaa'), closeP('rhB', 'R', 'cancelled'))));
await t('kapsam dışı rehber "gördüm" İŞARETLEYEMEZ', () => assertFails(updateDoc(rdoc('rh1', 'sos_aaaaaaaaaaaaaaaa'),
  { acked_by: 'rh1', acked_by_name: 'R', acked_at: serverTimestamp(), updated_at: serverTimestamp() })));
await t('personel başkası adına kapatamaz', () => assertFails(updateDoc(rdoc('aa', 'sos_aaaaaaaaaaaaaaaa'), closeP('rh1', 'R', 'cancelled'))));

console.log('--- agency_secrets');
const KEY = 'A'.repeat(43) + '=';
const secret = (uid, over = {}) => ({ sos_key: KEY, created_by: uid, created_at: serverTimestamp(), ...over });
const sdoc = (u, id) => doc(as(u), 'agency_secrets', id);
await t('misafir kendi acentesinin anahtarını oluşturur', () => assertSucceeds(setDoc(sdoc('g1', A), secret('g1'))));
await t('var olan anahtarı EZEMEZ', () => assertFails(setDoc(sdoc('g2', A), secret('g2'))));
await t('misafir anahtarı GÜNCELLEYEMEZ', () => assertFails(updateDoc(sdoc('g1', A), { sos_key: 'B'.repeat(43) + '=' })));
await t('acente admini de GÜNCELLEYEMEZ', () => assertFails(updateDoc(sdoc('aa', A), { sos_key: 'B'.repeat(43) + '=' })));
await t('acentedeki misafir okur', () => assertSucceeds(getDoc(sdoc('g2', A))));
await t('acentedeki rehber okur', () => assertSucceeds(getDoc(sdoc('rh1', A))));
await t('süper admin okur', () => assertSucceeds(getDoc(sdoc('sa', A))));
await t('başka acentenin misafiri OKUYAMAZ', () => assertFails(getDoc(sdoc('gB', A))));
await t('acentesiz misafir OKUYAMAZ', () => assertFails(getDoc(sdoc('g0', A))));
await t('oturumsuz OKUYAMAZ', () => assertFails(getDoc(doc(anon(), 'agency_secrets', A))));
await t('başka acente için OLUŞTURAMAZ', () => assertFails(setDoc(sdoc('g1', B), secret('g1'))));
await t('yanlış uzunlukta anahtar OLUŞTURAMAZ', () => assertFails(setDoc(sdoc('gB', B), secret('gB', { sos_key: 'kisa' }))));
await t('created_by başkası OLUŞTURAMAZ', () => assertFails(setDoc(sdoc('gB', B), secret('g1'))));
await t('istemci zamanı OLUŞTURAMAZ', () => assertFails(setDoc(sdoc('gB', B), secret('gB', { created_at: Timestamp.now() }))));
await t('fazla alanla OLUŞTURAMAZ', () => assertFails(setDoc(sdoc('gB', B), secret('gB', { x: 1 }))));
await t('misafir SİLEMEZ', () => assertFails(deleteDoc(sdoc('g1', A))));
await t('acente admini SİLEMEZ', () => assertFails(deleteDoc(sdoc('aa', A))));
await t('rehber B anahtarını oluşturur', () => assertSucceeds(setDoc(sdoc('rhB', B), secret('rhB'))));
await t('süper admin siler', () => assertSucceeds(deleteDoc(sdoc('sa', B))));

console.log(`\nSOS: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
