// acente_girisleri/{slug}: acentenin kendi giriş adresi (web). Herkese açık okuma, yalnız genel admin yazar.
// Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, serverTimestamp } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-acente-girisleri',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();
const A = 'ag_A';
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, 'agencies', A), { name: 'Acente A' });
  await setDoc(doc(db, 'users', 'sa'), { user_type: 'super_admin', agency_id: '' });
  await setDoc(doc(db, 'users', 'yon'), { user_type: 'yonetici', agency_id: '' });
  await setDoc(doc(db, 'users', 'aa'), { user_type: 'acente_admin', agency_id: A });
  await setDoc(doc(db, 'users', 'g1'), { user_type: 'misafir', agency_id: A });
  await setDoc(doc(db, 'acente_girisleri', 'hazir-acente'), { agency_id: A, ad: 'Acente A', logo_base64: '', aktif: true, updated_at: new Date(), updated_by_uid: 'sa' });
});
const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).firestore();
const anon = () => env.unauthenticatedContext().firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const g = (uid, over = {}) => ({ agency_id: A, ad: 'Acente A', logo_base64: 'iVBORw0KGgo=', aktif: true,
  updated_at: serverTimestamp(), updated_by_uid: uid, ...over });

await t('anonim tek belge okur', () => assertSucceeds(getDoc(doc(anon(), 'acente_girisleri', 'hazir-acente'))));
await t('anonim listeler', () => assertSucceeds(getDocs(collection(anon(), 'acente_girisleri'))));
await t('süper admin yazar', () => assertSucceeds(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-a'), g('sa'))));
await t('yönetici yazar', () => assertSucceeds(setDoc(doc(as('yon'), 'acente_girisleri', 'acente-a2'), g('yon'))));
await t('süper admin günceller', () => assertSucceeds(updateDoc(doc(as('sa'), 'acente_girisleri', 'acente-a'),
  { aktif: false, updated_at: serverTimestamp(), updated_by_uid: 'sa' })));
await t('acente_admin YAZAMAZ', () => assertFails(setDoc(doc(as('aa'), 'acente_girisleri', 'acente-b'), g('aa'))));
await t('acente_admin GÜNCELLEYEMEZ', () => assertFails(updateDoc(doc(as('aa'), 'acente_girisleri', 'acente-a'),
  { ad: 'Başka', updated_at: serverTimestamp(), updated_by_uid: 'aa' })));
await t('misafir YAZAMAZ', () => assertFails(setDoc(doc(as('g1'), 'acente_girisleri', 'acente-c'), g('g1'))));
await t('anonim YAZAMAZ', () => assertFails(setDoc(doc(anon(), 'acente_girisleri', 'acente-d'), g('x'))));
await t('fazla alan RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-e'), g('sa', { renk: '#fff' }))));
await t('yanlış slug (büyük harf) RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'Acente-A'), g('sa'))));
await t('yanlış slug (tire ile biter) RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-'), g('sa'))));
await t('yanlış slug (çok kısa) RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'ab'), g('sa'))));
await t('yanlış slug (41 karakter) RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'a'.repeat(41)), g('sa'))));
await t('slug 40 karakter izinli', () => assertSucceeds(setDoc(doc(as('sa'), 'acente_girisleri', 'a'.repeat(40)), g('sa'))));
await t('var olmayan acente RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-f'), g('sa', { agency_id: 'yok' }))));
await t('başkası adına updated_by_uid RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-g'), g('sa', { updated_by_uid: 'yon' }))));
await t('istemci zamanı RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-h'), g('sa', { updated_at: new Date() }))));
await t('ad 1 karakter RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-i'), g('sa', { ad: 'A' }))));
await t('logo 350001 karakter RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-j'), g('sa', { logo_base64: 'a'.repeat(350001) }))));
await t('aktif bool değilse RED', () => assertFails(setDoc(doc(as('sa'), 'acente_girisleri', 'acente-k'), g('sa', { aktif: 'evet' }))));
await t('acente_admin SİLEMEZ', () => assertFails(deleteDoc(doc(as('aa'), 'acente_girisleri', 'acente-a'))));
await t('süper admin siler', () => assertSucceeds(deleteDoc(doc(as('sa'), 'acente_girisleri', 'acente-a'))));
await t('süper admin agencies.giris_slug yazar', () => assertSucceeds(updateDoc(doc(as('sa'), 'agencies', A), { giris_slug: 'acente-a' })));
await t('acente_admin agencies.giris_slug YAZAMAZ', () => assertFails(updateDoc(doc(as('aa'), 'agencies', A), { giris_slug: 'x-y-z' })));

console.log(`\nacente_girisleri: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
