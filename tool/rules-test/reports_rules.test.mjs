// Kullanıcı içeriği şikayetleri: reports/{id}. Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, deleteDoc, updateDoc, addDoc, collection, serverTimestamp } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-reports',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, 'users', 'sa'), { user_type: 'super_admin', agency_id: '' });
  await setDoc(doc(db, 'users', 'a1'), { user_type: 'acente_admin', agency_id: 'A' });
  await setDoc(doc(db, 'users', 'g1'), { user_type: 'misafir', agency_id: 'A' });
  for (const b of ['b1', 'b2']) await setDoc(doc(db, 'users', b), { user_type: 'misafir', agency_id: '', account_kind: 'bireysel' });
  await setDoc(doc(db, 'reports', 'r0'), { type: 'hatim_group', target_id: 'G', reason: 'diger', reporter_uid: 'g1' });
});
const as = (uid, provider = 'password') => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: provider } }).firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const rep = (uid, over = {}) => ({
  type: 'hatim_group', target_id: 'G1', target_name: 'Grup', target_owner_uid: 'o1', reason: 'uygunsuz',
  note: '', reporter_uid: uid, created_at: serverTimestamp(), ...over,
});
const col = (db) => collection(db, 'reports');

await t('misafir şikayet eder', () => assertSucceeds(addDoc(col(as('g1')), rep('g1'))));
await t('Google bireysel şikayet eder', () => assertSucceeds(addDoc(col(as('b1', 'google.com')), rep('b1'))));
await t('Apple bireysel şikayet eder', () => assertSucceeds(addDoc(col(as('b2', 'apple.com')), rep('b2'))));
await t('notsuz ve adsız da olur', () => {
  const r = rep('g1'); delete r.note; delete r.target_name; delete r.target_owner_uid;
  return assertSucceeds(addDoc(col(as('g1')), r));
});
await t('oturumsuz şikayet edemez', () => assertFails(addDoc(col(env.unauthenticatedContext().firestore()), rep('x'))));
await t('users belgesi olmayan Auth hesabı şikayet edemez', () => assertFails(addDoc(col(as('hayalet')), rep('hayalet'))));
await t('başkası adına şikayet edemez', () => assertFails(addDoc(col(as('g1')), rep('baskasi'))));
await t('bilinmeyen sebep olmaz', () => assertFails(addDoc(col(as('g1')), rep('g1', { reason: 'spam2' }))));
await t('bilinmeyen tür olmaz', () => assertFails(addDoc(col(as('g1')), rep('g1', { type: 'user' }))));
await t('uzun not olmaz', () => assertFails(addDoc(col(as('g1')), rep('g1', { note: 'x'.repeat(301) }))));
await t('fazladan alan olmaz', () => assertFails(addDoc(col(as('g1')), rep('g1', { priority: 'high' }))));
await t('sahte zaman olmaz', () => assertFails(addDoc(col(as('g1')), rep('g1', { created_at: new Date(0) }))));
await t('boş hedef olmaz', () => assertFails(addDoc(col(as('g1')), rep('g1', { target_id: '' }))));
await t('misafir şikayetleri okuyamaz', () => assertFails(getDoc(doc(as('g1'), 'reports', 'r0'))));
await t('acente admini şikayetleri okuyamaz', () => assertFails(getDocs(col(as('a1')))));
await t('misafir kendi şikayetini silemez', () => assertFails(deleteDoc(doc(as('g1'), 'reports', 'r0'))));
await t('kimse güncelleyemez (süper admin dahil)', () => assertFails(updateDoc(doc(as('sa'), 'reports', 'r0'), { reason: 'taciz' })));
await t('süper admin şikayetleri listeler', () => assertSucceeds(getDocs(col(as('sa')))));
await t('süper admin şikayeti kapatır (siler)', () => assertSucceeds(deleteDoc(doc(as('sa'), 'reports', 'r0'))));

console.log('Hesap silme talepleri:');
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, 'users', 'mg'), { user_type: 'yonetici', agency_id: '' });
  await setDoc(doc(db, 'users', 'ds'), { user_type: 'destek', agency_id: '' });
  await setDoc(doc(db, 'users', 'g2'), { user_type: 'misafir', agency_id: 'A' });
});
const req = (uid, over = {}) => ({ uid, user_name: 'Ayşe', user_type: 'misafir', agency_id: 'A', login_id: '3747369',
  created_at: serverTimestamp(), ...over });
const dr = (db, uid) => doc(db, 'deletion_requests', uid);
await t('acente misafiri kendi silme talebini açar', () => assertSucceeds(setDoc(dr(as('g1'), 'g1'), req('g1'))));
await t('acente admini de talep açar', () =>
  assertSucceeds(setDoc(dr(as('a1'), 'a1'), req('a1', { user_type: 'acente_admin', user_name: 'Rehber' }))));
await t('başkası adına talep açamaz', () => assertFails(setDoc(dr(as('g1'), 'g2'), req('g2'))));
await t('rolünü yanlış yazamaz', () => assertFails(setDoc(dr(as('g2'), 'g2'), req('g2', { user_type: 'super_admin' }))));
await t('acentesini yanlış yazamaz', () => assertFails(setDoc(dr(as('g2'), 'g2'), req('g2', { agency_id: 'B' }))));
await t('fazladan alan olmaz', () => assertFails(setDoc(dr(as('g2'), 'g2'), req('g2', { reason: 'x' }))));
await t('Google bireysel talep açamaz (kendisi siler)', () =>
  assertFails(setDoc(dr(as('b1', 'google.com'), 'b1'), req('b1', { user_type: 'misafir', agency_id: '' }))));
await t('kendi talebini okur', () => assertSucceeds(getDoc(dr(as('g1'), 'g1'))));
await t('başkasının talebini okuyamaz', () => assertFails(getDoc(dr(as('g2'), 'g1'))));
await t('acente admini talepleri listeleyemez', () => assertFails(getDocs(collection(as('a1'), 'deletion_requests'))));
await t('genel yönetici talepleri listeler', () => assertSucceeds(getDocs(collection(as('mg'), 'deletion_requests'))));
await t('destek talepleri listeler', () => assertSucceeds(getDocs(collection(as('ds'), 'deletion_requests'))));
await t('süper admin talepleri listeler', () => assertSucceeds(getDocs(collection(as('sa'), 'deletion_requests'))));
await t('talep güncellenemez', () => assertFails(updateDoc(dr(as('g1'), 'g1'), { user_name: 'X' })));
await t('kullanıcı talebini geri çeker', () => assertSucceeds(deleteDoc(dr(as('g1'), 'g1'))));
await t('destek talebi kapatır', () => assertSucceeds(deleteDoc(dr(as('ds'), 'a1'))));

console.log(`\nreports: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
