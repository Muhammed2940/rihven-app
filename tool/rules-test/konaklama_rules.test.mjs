// Bireysel konaklama/profil (users/{uid}/konaklama/bilgi) Firestore kuralları testi.
// Yerel öykünücü; gerçek veritabanına dokunmaz. Çalıştırma: calistir.ps1
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, deleteDoc, updateDoc, serverTimestamp } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-konaklama',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();

await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  const u = (id, d) => setDoc(doc(db, 'users', id), d);
  const bir = { user_type: 'misafir', account_kind: 'bireysel', agency_id: '', user_name: 'Bireysel' };
  await u('bir1', bir);
  await u('bir2', bir);
  await u('g1', { user_type: 'misafir', agency_id: 'A', user_name: 'Hacı' });
  await u('a1', { user_type: 'acente_admin', agency_id: 'A', user_name: 'Acente' });
  await u('mg', { user_type: 'yonetici', agency_id: '', user_name: 'Yönetici' });
  await u('mu', { user_type: 'muhasebe', agency_id: '', user_name: 'Muhasebe' });
  await u('ds', { user_type: 'destek', agency_id: '', user_name: 'Destek' });
  await u('sa', { user_type: 'super_admin', agency_id: '', user_name: 'Süper' });
});

const google = (uid) => env.authenticatedContext(uid, {
  email: `${uid}@gmail.test`, email_verified: true, firebase: { sign_in_provider: 'google.com' },
}).firestore();
const sifre = (uid) => env.authenticatedContext(uid, {
  email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' },
}).firestore();
const ref = (db, uid) => doc(db, 'users', uid, 'konaklama', 'bilgi');

let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}

const sehir = (over = {}) => ({
  ad: 'Hilton', adres: 'Ajyad', telefon: '+966 12 000', oda: '512', lat: 21.42, lng: 39.82,
  giris: '2027-01-05', cikis: '2027-01-10', ...over,
});
const veri = (over = {}) => ({
  telefon: '+90 555', sehir: 'Aksaray', ulke: 'Türkiye', acil_ad: 'Ali', acil_telefon: '+90 556',
  gidis: '2027-01-05', donus: '2027-01-15', mekke: sehir(),
  medine: sehir({ lat: null, lng: null, giris: '', cikis: '' }), updated_at: serverTimestamp(), ...over,
});
const yaz = (db, uid, over) => setDoc(ref(db, uid), veri(over));

console.log('konaklama:');
await t('sahibi yazar', () => assertSucceeds(yaz(google('bir1'), 'bir1')));
await t('sahibi günceller', () => assertSucceeds(yaz(google('bir1'), 'bir1', { sehir: 'Konya' })));
await t('sahibi okur', () => assertSucceeds(getDoc(ref(google('bir1'), 'bir1'))));
await t('süper admin okur', () => assertSucceeds(getDoc(ref(sifre('sa'), 'bir1'))));
await t('destek okur', () => assertSucceeds(getDoc(ref(sifre('ds'), 'bir1'))));
for (const [ad, uid] of [['yönetici', 'mg'], ['muhasebe', 'mu'], ['acente admini', 'a1'], ['acente hacısı', 'g1']]) {
  await t(`${ad} okuyamaz`, () => assertFails(getDoc(ref(sifre(uid), 'bir1'))));
}
await t('başka bireysel okuyamaz', () => assertFails(getDoc(ref(google('bir2'), 'bir1'))));
await t('başka bireysel yazamaz', () => assertFails(yaz(google('bir2'), 'bir1')));
await t('başka bireysel silemez', () => assertFails(deleteDoc(ref(google('bir2'), 'bir1'))));
await t('destek yazamaz', () => assertFails(yaz(sifre('ds'), 'bir1')));
await t('süper admin yazamaz', () => assertFails(yaz(sifre('sa'), 'bir1')));
await t('acente hacısı (şifre oturumu) yazamaz', () => assertFails(yaz(sifre('g1'), 'g1')));
await t('girişsiz okuyamaz', () => assertFails(getDoc(ref(env.unauthenticatedContext().firestore(), 'bir1'))));
await t('fazladan alan (pasaport) reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { pasaport_no: 'U1' })));
await t('şehirde fazladan alan reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { mekke: sehir({ tc: '1' }) })));
await t('uzun otel adı reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { mekke: sehir({ ad: 'x'.repeat(81) }) })));
await t('uzun telefon reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { acil_telefon: '1'.repeat(21) })));
await t('bozuk tarih reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { gidis: 'yarın' })));
await t('aralık dışı konum reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { medine: sehir({ lat: 120 }) })));
await t('yalnız enlem reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { medine: sehir({ lng: null }) })));
await t('istemci zamanı reddedilir', () => assertFails(yaz(google('bir1'), 'bir1', { updated_at: new Date('2020-01-01') })));
await t('rol alanı users belgesinde değiştirilemez', () =>
  assertFails(updateDoc(doc(google('bir1'), 'users', 'bir1'), { user_type: 'super_admin' })));
await t('sahibi siler', () => assertSucceeds(deleteDoc(ref(google('bir1'), 'bir1'))));
await t('kayıt yokken de silme başarılı', () => assertSucceeds(deleteDoc(ref(google('bir2'), 'bir2'))));

console.log(`\n${pass} geçti, ${fail} kaldı`);
await env.cleanup();
process.exit(fail ? 1 : 0);
