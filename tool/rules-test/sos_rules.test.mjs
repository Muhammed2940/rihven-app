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

console.log(`\nSOS: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
