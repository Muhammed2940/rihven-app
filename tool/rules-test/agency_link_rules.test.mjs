// Acenteye katılım: agency_codes, agency_link_requests ve users.agency_id onayı (bireysel → acente).
// Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import {
  doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, query, where, serverTimestamp, writeBatch, Timestamp,
} from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-link',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();

const A = 'ag_A', B = 'ag_B', KOD = 'HKZ7Q2', KOD2 = 'HKZ7Q3', KOD3 = 'HKZ7Q4', ESKI = 'HKZ7Q5', DOLMUS = 'HKZ7Q6', BKOD = 'HKZ7Q7';
const yarin = () => Timestamp.fromMillis(Date.now() + 86400000);
const ts = new Date('2026-01-01T00:00:00Z');
const bir = (name, over = {}) => ({
  user_name: name, user_type: 'misafir', account_kind: 'bireysel', agency_id: '', email: `${name}@gmail.test`,
  auth_provider: 'google', kvkk_version: '1', kvkk_accepted_at: ts, location_consent: false,
  created_at: ts, updated_at: ts, ...over,
});
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, 'agencies', A), { name: 'Hekzapot' });
  await setDoc(doc(db, 'agencies', B), { name: 'Başka' });
  await setDoc(doc(db, 'users', 'aA'), { user_type: 'acente_admin', agency_id: A, user_name: 'Rehber A' });
  await setDoc(doc(db, 'users', 'aB'), { user_type: 'acente_admin', agency_id: B, user_name: 'Rehber B' });
  await setDoc(doc(db, 'users', 'g1'), { user_type: 'misafir', agency_id: A, user_name: 'Hacı' });
  // Acentenin AÇTIĞI hacı belgesi: Google token aynı uid ile gelse bile acente verisi açılmamalı.
  await setDoc(doc(db, 'users', 'lnk'), { user_type: 'misafir', agency_id: A, user_name: 'Bağlı' });
  await setDoc(doc(db, 'users', 'b1'), bir('b1'));
  await setDoc(doc(db, 'users', 'b2'), bir('b2', { auth_provider: 'apple' }));
  await setDoc(doc(db, 'users', 'b3'), bir('b3'));
  await setDoc(doc(db, 'trips', 'tA'), { agency_id: A, name: 'Mekke' });
  await setDoc(doc(db, 'telsiz', `${A}_all`), { agency_id: A, trip_id: 'all', live: true });
  for (const k of [KOD, KOD2, KOD3]) {
    await setDoc(doc(db, 'agency_codes', k), { agency_id: A, agency_name: 'Hekzapot', created_at: ts, expires_at: yarin(), note: 'Ali' });
  }
  await setDoc(doc(db, 'agency_codes', BKOD), { agency_id: B, agency_name: 'Başka', created_at: ts, expires_at: yarin() });
  await setDoc(doc(db, 'agency_codes', ESKI), { agency_id: A, agency_name: 'Hekzapot', created_at: ts }); // süresiz eski kod
  await setDoc(doc(db, 'agency_codes', DOLMUS), { agency_id: A, agency_name: 'Hekzapot', created_at: ts,
    expires_at: Timestamp.fromMillis(Date.now() - 60000) });
});

const pw = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).firestore();
const google = (uid) => env.authenticatedContext(uid, {
  email: `${uid}@gmail.test`, email_verified: true, firebase: { sign_in_provider: 'google.com' },
}).firestore();
const apple = (uid) => env.authenticatedContext(uid, {
  email: `${uid}@privaterelay.appleid.com`, email_verified: true, firebase: { sign_in_provider: 'apple.com' },
}).firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const req = (uid, over = {}) => ({
  uid, agency_id: A, agency_name: 'Hekzapot', code: KOD, code_note: 'Ali', user_name: uid, email: `${uid}@gmail.test`,
  phone: '+905551112233', provider: 'google', gender: 'Erkek', birth_date: '1980-01-01', lang: 'tr',
  account_created: ts, created_at: serverTimestamp(), ...over,
});
// Talep + kodun tüketilmesi tek yazımda (uygulamanın yaptığı gibi).
const talep = (db, uid, over = {}, { sil = true } = {}) => {
  const r = req(uid, over);
  const b = writeBatch(db);
  b.set(doc(db, 'agency_link_requests', uid), r);
  if (sil) b.delete(doc(db, 'agency_codes', r.code));
  return b.commit();
};
const code = (over = {}) => ({ agency_id: A, agency_name: 'Hekzapot', created_at: serverTimestamp(), expires_at: yarin(), ...over });

console.log('Katılım kodu:');
await t('acente admini kendi acentesine kod açar', () => assertSucceeds(setDoc(doc(pw('aA'), 'agency_codes', 'ABC234'), code())));
await t('başka acente adına kod açamaz', () => assertFails(setDoc(doc(pw('aA'), 'agency_codes', 'ABC235'), code({ agency_id: B }))));
await t('süresiz kod açılamaz', () => assertFails(setDoc(doc(pw('aA'), 'agency_codes', 'ABC237'), (() => { const c = code(); delete c.expires_at; return c; })())));
await t('7 günden uzun kod açılamaz', () =>
  assertFails(setDoc(doc(pw('aA'), 'agency_codes', 'ABC238'), code({ expires_at: Timestamp.fromMillis(Date.now() + 8 * 86400000) }))));
await t('geçmiş tarihli kod açılamaz', () =>
  assertFails(setDoc(doc(pw('aA'), 'agency_codes', 'ABC239'), code({ expires_at: Timestamp.fromMillis(Date.now() - 1000) }))));
await t('notlu kod açılır', () => assertSucceeds(setDoc(doc(pw('aA'), 'agency_codes', 'ABC23A'), code({ note: 'Ahmet Yılmaz' }))));
await t('bireysel kodu tek başına silemez', () => assertFails(deleteDoc(doc(google('b3'), 'agency_codes', KOD3))));
await t('kod biçimi bozuksa açamaz', () => assertFails(setDoc(doc(pw('aA'), 'agency_codes', 'abc'), code())));
await t('misafir kod açamaz', () => assertFails(setDoc(doc(pw('g1'), 'agency_codes', 'ABC236'), code())));
await t('bireysel kodu okur (acente adını görür)', () => assertSucceeds(getDoc(doc(google('b1'), 'agency_codes', KOD))));
await t('bireysel kodları listeleyemez', () => assertFails(getDocs(collection(google('b1'), 'agency_codes'))));
await t('admin kendi kodlarını listeler', () =>
  assertSucceeds(getDocs(query(collection(pw('aA'), 'agency_codes'), where('agency_id', '==', A)))));
await t('başka acente kodu silemez', () => assertFails(deleteDoc(doc(pw('aB'), 'agency_codes', 'ABC234'))));
await t('admin kendi kodunu siler', () => assertSucceeds(deleteDoc(doc(pw('aA'), 'agency_codes', 'ABC234'))));

console.log('Katılım talebi:');
await t('kodu tüketmeden talep açılamaz', () => assertFails(talep(google('b1'), 'b1', {}, { sil: false })));
await t('Google bireysel talep açar (kod tükenir)', () => assertSucceeds(talep(google('b1'), 'b1')));
await t('kullanılan kod artık yok', async () => {
  const s = await getDoc(doc(google('b3'), 'agency_codes', KOD));
  if (s.exists()) throw new Error('kod duruyor');
});
await t('aynı kodu ikinci kişi kullanamaz', () => assertFails(talep(google('b3'), 'b3')));
await t('Apple bireysel talep açar', () => assertSucceeds(talep(apple('b2'), 'b2', { code: KOD2, provider: 'apple' })));
await t('süresi dolan kodla talep açılamaz', () => assertFails(talep(google('b3'), 'b3', { code: DOLMUS, code_note: '' })));
await t('süresiz eski kodla talep açılamaz', () => assertFails(talep(google('b3'), 'b3', { code: ESKI, code_note: '' })));
await t('kod notu sahte olamaz', () => assertFails(talep(google('b3'), 'b3', { code: KOD3, code_note: 'Başkası' })));
await t('çok uzun telefon reddedilir', () => assertFails(talep(google('b3'), 'b3', { code: KOD3, phone: '1'.repeat(31) })));
await t('kod başka acenteyi gösteriyorsa açamaz', () =>
  assertFails(talep(google('b3'), 'b3', { code: BKOD, code_note: '', agency_id: A })));
await t('olmayan kodla açamaz', () =>
  assertFails(talep(google('b3'), 'b3', { code: 'ZZZZZZ' })));
await t('başkası adına açamaz', () => assertFails(talep(google('b3'), 'b9', { code: KOD3 })));
await t('şifreli acente hacısı talep açamaz', () => assertFails(talep(pw('g1'), 'g1', { code: KOD3 })));
await t('fazladan alan olmaz', () =>
  assertFails(talep(google('b3'), 'b3', { code: KOD3, role: 'acente_admin' })));
await t('talebin üzerine yazılamaz', () => assertFails(talep(google('b1'), 'b1', { code: KOD3 })));
await t('bireysel kendi talebini okur', () => assertSucceeds(getDoc(doc(google('b1'), 'agency_link_requests', 'b1'))));
await t('acente admini talepleri listeler', () =>
  assertSucceeds(getDocs(query(collection(pw('aA'), 'agency_link_requests'), where('agency_id', '==', A)))));
await t('başka acente admini talebi okuyamaz', () => assertFails(getDoc(doc(pw('aB'), 'agency_link_requests', 'b1'))));

console.log('Onaydan önce:');
await t('bireysel acente seferini okuyamaz', () => assertFails(getDoc(doc(google('b1'), 'trips', 'tA'))));
await t('bireysel kendi acente alanını yazamaz', () => assertFails(updateDoc(doc(google('b1'), 'users', 'b1'), { agency_id: A })));
await t('başka acente admini onaylayamaz', () => assertFails(updateDoc(doc(pw('aB'), 'users', 'b1'), { agency_id: B })));
await t('talebi olmayan bireysel onaylanamaz', () => assertFails(updateDoc(doc(pw('aA'), 'users', 'b3'), { agency_id: A })));
await t('onayda başka alan değiştirilemez', () =>
  assertFails(updateDoc(doc(pw('aA'), 'users', 'b1'), { agency_id: A, user_name: 'Değişti' })));

console.log('Onay:');
await t('acente admini onaylar (agency_id)', () =>
  assertSucceeds(updateDoc(doc(pw('aA'), 'users', 'b1'), { agency_id: A, updated_at: serverTimestamp() })));
await t('admin talebi kapatır', () => assertSucceeds(deleteDoc(doc(pw('aA'), 'agency_link_requests', 'b1'))));
await t('katılan bireysel acente seferini okur', () => assertSucceeds(getDoc(doc(google('b1'), 'trips', 'tA'))));
await t('katılan bireysel telsiz yayınını okur', () => assertSucceeds(getDoc(doc(google('b1'), 'telsiz', `${A}_all`))));
await t('admin katılana sefer atar', () =>
  assertSucceeds(updateDoc(doc(pw('aA'), 'users', 'b1'), { mekke_seferi_id: 'tA' })));
await t('admin katılanın kişisel hesabını SİLEMEZ', () => assertFails(deleteDoc(doc(pw('aA'), 'users', 'b1'))));
await t('admin katılanı başka acenteye taşıyamaz', () => assertFails(updateDoc(doc(pw('aA'), 'users', 'b1'), { agency_id: B })));
await t('katılan bireysel kendini yönetici yapamaz', () =>
  assertFails(updateDoc(doc(google('b1'), 'users', 'b1'), { user_type: 'acente_admin' })));
await t('katılan bireysel başka acentenin seferini okuyamaz', async () => {
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'trips', 'tB'), { agency_id: B }));
  return assertFails(getDoc(doc(google('b1'), 'trips', 'tB')));
});

console.log('Hesap bağlama koruması (eski kural sürer):');
await t('acentenin açtığı hacı belgesine Google ile gelen acente seferini okuyamaz', () =>
  assertFails(getDoc(doc(google('lnk'), 'trips', 'tA'))));
await t('o Google oturumu talep de açamaz (bireysel belge değil)', () =>
  assertFails(talep(google('lnk'), 'lnk', { code: KOD3 })));

console.log('Ayrılma:');
await t('başka acente admini bağı koparamaz', () => assertFails(updateDoc(doc(pw('aB'), 'users', 'b1'), { agency_id: '' })));
await t('bireysel acenteden ayrılır (atamalar temizlenir)', () =>
  assertSucceeds(updateDoc(doc(google('b1'), 'users', 'b1'), { agency_id: '', mekke_seferi_id: null })));
await t('ayrılınca acente seferini okuyamaz', () => assertFails(getDoc(doc(google('b1'), 'trips', 'tA'))));
await t('acente admini de bağı koparabilir', async () => {
  await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'users', 'b2'), { agency_id: A }));
  return assertSucceeds(updateDoc(doc(pw('aA'), 'users', 'b2'), { agency_id: '' }));
});

console.log(`\nacente katılım: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
