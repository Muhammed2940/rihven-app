// Genel bildirim (genel_bildirimler) Firestore kuralları testi — yerel öykünücü.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDocs, deleteDoc, collection, addDoc, query, orderBy, limit, serverTimestamp } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-genel',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, 'users', 'sa'), { user_type: 'super_admin', agency_id: '' });
  await setDoc(doc(db, 'users', 'mg'), { user_type: 'yonetici', agency_id: '' });
  await setDoc(doc(db, 'users', 'a1'), { user_type: 'acente_admin', agency_id: 'ag_A' });
  await setDoc(doc(db, 'users', 'b1'), { user_type: 'misafir', agency_id: '', account_kind: 'bireysel' });
  await setDoc(doc(db, 'genel_bildirimler', 'eski'), { title: 'x', message: 'y', tur: 'duyuru', created_by: 'sa' });
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test` }).firestore();
const anon = () => env.unauthenticatedContext().firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const col = (db) => collection(db, 'genel_bildirimler');
const yeni = (uid, over = {}) => ({ title: 'Bakım', message: 'Kısa bakım', tur: 'bakim', created_by: uid, created_at: serverTimestamp(), ...over });
const liste = (db) => getDocs(query(col(db), orderBy('created_at', 'desc'), limit(30)));

await t('girişsiz okur', () => assertSucceeds(liste(anon())));
await t('bireysel okur', () => assertSucceeds(liste(as('b1'))));
await t('süper admin gönderir', () => assertSucceeds(addDoc(col(as('sa')), yeni('sa'))));
await t('yönetici gönderemez', () => assertFails(addDoc(col(as('mg')), yeni('mg'))));
await t('acente admini gönderemez', () => assertFails(addDoc(col(as('a1')), yeni('a1'))));
await t('bireysel gönderemez', () => assertFails(addDoc(col(as('b1')), yeni('b1'))));
await t('girişsiz gönderemez', () => assertFails(addDoc(col(anon()), yeni(''))));
await t('başkası adına gönderilemez', () => assertFails(addDoc(col(as('sa')), yeni('mg'))));
await t('bilinmeyen tür reddedilir', () => assertFails(addDoc(col(as('sa')), yeni('sa', { tur: 'reklam' }))));
await t('fazla alan reddedilir', () => assertFails(addDoc(col(as('sa')), yeni('sa', { link: 'http://x' }))));
await t('boş başlık reddedilir', () => assertFails(addDoc(col(as('sa')), yeni('sa', { title: '' }))));
await t('uzun mesaj reddedilir', () => assertFails(addDoc(col(as('sa')), yeni('sa', { message: 'x'.repeat(601) }))));
await t('güncellenemez', () => assertFails(setDoc(doc(as('sa'), 'genel_bildirimler', 'eski'), { title: 'z' }, { merge: true })));
await t('acente admini silemez', () => assertFails(deleteDoc(doc(as('a1'), 'genel_bildirimler', 'eski'))));
await t('süper admin siler', () => assertSucceeds(deleteDoc(doc(as('sa'), 'genel_bildirimler', 'eski'))));

console.log(`\nGenel bildirim: ${pass} geçti, ${fail} başarısız`);
await env.cleanup();
process.exit(fail ? 1 : 0);
