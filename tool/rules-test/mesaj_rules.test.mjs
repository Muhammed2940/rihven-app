// Mesajlaşma kuralları: sohbetler (acente grubu + birebir) ve mesajlar alt koleksiyonu.
// lib/features/mesajlar. Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import {
  doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, query, where, serverTimestamp, writeBatch, addDoc,
} from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-mesaj',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();

const A = 'acA', B = 'acB';
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  const u = (id, d) => setDoc(doc(db, 'users', id), d);
  await u('g1', { user_type: 'misafir', agency_id: A, user_name: 'Ayşe' });
  await u('g2', { user_type: 'misafir', agency_id: A, user_name: 'Ali' });
  await u('g3', { user_type: 'misafir', agency_id: B, user_name: 'Başka' });
  await u('adm', { user_type: 'acente_admin', agency_id: A, user_name: 'Acente' });
  await u('esn', { user_type: 'esnaf', agency_id: A, shop_id: 'S1' });
  await u('bos', { user_type: 'misafir', agency_id: '', user_name: 'Acentesiz' });
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}

const grup = (ag) => ({ tur: 'grup', agency_id: ag, guncellendi: serverTimestamp(), son_mesaj: { metin: '', gonderen: '' }, okundu: {} });
const dm = (a, b, ag = A) => ({
  tur: 'dm', agency_id: ag, uyeler: [a, b].sort(), adlar: { [a]: 'x', [b]: 'y' },
  guncellendi: serverTimestamp(), son_mesaj: { metin: '', gonderen: '' }, okundu: {},
});
const msj = (uid, over = {}) => ({ gonderen: uid, gonderen_ad: 'Ad', tur: 'yazi', metin: 'Selam', zaman: serverTimestamp(), ...over });

console.log('Mesajlaşma kuralları');
await t('olmayan grup belgesi okunabilir (oluştur akışı)', () => assertSucceeds(getDoc(doc(as('g1'), 'sohbetler', 'ag_' + A))));
await t('acentesiz kullanıcı grup okuyamaz', () => assertFails(getDoc(doc(as('bos'), 'sohbetler', 'ag_' + A))));
await t('başka acentenin grubunu açamaz', () => assertFails(setDoc(doc(as('g3'), 'sohbetler', 'ag_' + A), grup(A))));
await t('esnaf grup açamaz', () => assertFails(setDoc(doc(as('esn'), 'sohbetler', 'ag_' + A), grup(A))));
await t('hacı kendi acente grubunu açar', () => assertSucceeds(setDoc(doc(as('g1'), 'sohbetler', 'ag_' + A), grup(A))));
await t('B acentesi A grubunu okuyamaz', () => assertFails(getDoc(doc(as('g3'), 'sohbetler', 'ag_' + A))));
await t('esnaf A grubunu okuyamaz', () => assertFails(getDoc(doc(as('esn'), 'sohbetler', 'ag_' + A))));

const gid = 'ag_' + A;
const gonder = (uid, sid, m = msj(uid), son = { metin: 'Selam', gonderen: uid }) => {
  const db = as(uid);
  const b = writeBatch(db);
  b.set(doc(collection(db, 'sohbetler', sid, 'mesajlar')), m);
  b.update(doc(db, 'sohbetler', sid), { son_mesaj: son, guncellendi: serverTimestamp(), [`okundu.${uid}`]: serverTimestamp() });
  return b.commit();
};
await t('grup üyesi mesaj gönderir', () => assertSucceeds(gonder('g2', gid)));
await t('başkası adına gönderilemez', () => assertFails(gonder('g2', gid, msj('g1'))));
await t('B acentesi A grubuna yazamaz', () => assertFails(gonder('g3', gid)));
await t('2000 karakteri aşan mesaj reddedilir', () => assertFails(gonder('g1', gid, msj('g1', { metin: 'a'.repeat(2001) }))));
await t('konum mesajı (lat/lng sayı)', () => assertSucceeds(gonder('g1', gid, msj('g1', { tur: 'konum', metin: 'Konumum', lat: 21.4, lng: 39.8 }))));
await t('konum mesajı lat yoksa reddedilir', () => assertFails(gonder('g1', gid, msj('g1', { tur: 'konum' }))));
await t('bilinmeyen alan reddedilir', () => assertFails(gonder('g1', gid, msj('g1', { foto: 'x' }))));
await t('grup mesajları okunur', () => assertSucceeds(getDocs(collection(as('g1'), 'sohbetler', gid, 'mesajlar'))));
await t('B acentesi grup mesajlarını okuyamaz', () => assertFails(getDocs(collection(as('g3'), 'sohbetler', gid, 'mesajlar'))));
await t('okundu: kendi anahtarı', () => assertSucceeds(updateDoc(doc(as('g1'), 'sohbetler', gid), { 'okundu.g1': serverTimestamp() })));
await t('okundu: başkasının anahtarı yazılamaz', () => assertFails(updateDoc(doc(as('g1'), 'sohbetler', gid), { 'okundu.g2': serverTimestamp() })));
await t('agency_id değiştirilemez', () => assertFails(updateDoc(doc(as('g1'), 'sohbetler', gid), { agency_id: B })));
await t('son_mesaj başkası adına yazılamaz', () => assertFails(updateDoc(doc(as('g1'), 'sohbetler', gid), {
  son_mesaj: { metin: 'x', gonderen: 'g2' }, guncellendi: serverTimestamp() })));

// Birebir
const did = 'dm_' + ['g1', 'g2'].sort().join('_');
await t('aynı acentedeki iki hacı birebir açar', () => assertSucceeds(setDoc(doc(as('g1'), 'sohbetler', did), dm('g1', 'g2'))));
await t('farklı acenteyle birebir açılamaz', () => assertFails(setDoc(doc(as('g1'), 'sohbetler', 'dm_' + ['g1', 'g3'].sort().join('_')), dm('g1', 'g3'))));
await t('üçüncü kişi adına birebir açılamaz', () => assertFails(setDoc(doc(as('adm'), 'sohbetler', did), dm('g1', 'g2'))));
await t('kimlik uyeler ile uyuşmalı', () => assertFails(setDoc(doc(as('g1'), 'sohbetler', 'dm_yanlis'), dm('g1', 'g2'))));
await t('üye birebire yazar', () => assertSucceeds(gonder('g2', did)));
await t('üye olmayan (aynı acente) birebiri okuyamaz', () => assertFails(getDoc(doc(as('adm'), 'sohbetler', did))));
await t('üye olmayan birebir mesajlarını okuyamaz', () => assertFails(getDocs(collection(as('adm'), 'sohbetler', did, 'mesajlar'))));
await t('üye olmayan birebire yazamaz', () => assertFails(gonder('adm', did)));
await t('birebir listesi (array-contains) okunur', () =>
  assertSucceeds(getDocs(query(collection(as('g1'), 'sohbetler'), where('uyeler', 'array-contains', 'g1')))));

// Silme
let mid;
await env.withSecurityRulesDisabled(async (ctx) => {
  const r = await addDoc(collection(ctx.firestore(), 'sohbetler', gid, 'mesajlar'), msj('g2'));
  mid = r.id;
});
await t('başkasının grup mesajını hacı silemez', () => assertFails(deleteDoc(doc(as('g1'), 'sohbetler', gid, 'mesajlar', mid))));
await t('acente yetkilisi grup mesajını siler', () => assertSucceeds(deleteDoc(doc(as('adm'), 'sohbetler', gid, 'mesajlar', mid))));
await t('mesaj düzenlenemez', async () => {
  let m2;
  await env.withSecurityRulesDisabled(async (ctx) => { m2 = (await addDoc(collection(ctx.firestore(), 'sohbetler', gid, 'mesajlar'), msj('g1'))).id; });
  await assertFails(updateDoc(doc(as('g1'), 'sohbetler', gid, 'mesajlar', m2), { metin: 'değişti' }));
});

console.log('--- internetsiz gönderilip sonra çıkan mesaj (yazildi)');
{
  const gid = 'ag_' + A;
  const { Timestamp } = await import('firebase/firestore');
  const once = Timestamp.fromMillis(Date.now() - 3 * 3600 * 1000);
  await t('ağ kimliği + yazildi ile yazılır', () =>
    assertSucceeds(setDoc(doc(as('g1'), 'sohbetler', gid, 'mesajlar', 'x0123456789abcdef'), msj('g1', { yazildi: once }))));
  await t('yazildi rastgele kimlikle yazılamaz', () =>
    assertFails(setDoc(doc(as('g1'), 'sohbetler', gid, 'mesajlar', 'rastgele123'), msj('g1', { yazildi: once }))));
  await t('yazildi gelecekte olamaz', () =>
    assertFails(setDoc(doc(as('g1'), 'sohbetler', gid, 'mesajlar', 'x1123456789abcdef'),
      msj('g1', { yazildi: Timestamp.fromMillis(Date.now() + 3600 * 1000) }))));
  await t('yazildi 8 günden eski olamaz', () =>
    assertFails(setDoc(doc(as('g1'), 'sohbetler', gid, 'mesajlar', 'x2123456789abcdef'),
      msj('g1', { yazildi: Timestamp.fromMillis(Date.now() - 9 * 86400 * 1000) }))));
  await t('yazildi zaman damgası olmalı', () =>
    assertFails(setDoc(doc(as('g1'), 'sohbetler', gid, 'mesajlar', 'x3123456789abcdef'), msj('g1', { yazildi: 'dün' }))));
  await t('başkası adına ağ mesajı yazılamaz', () =>
    assertFails(setDoc(doc(as('g2'), 'sohbetler', gid, 'mesajlar', 'x4123456789abcdef'), msj('g1', { yazildi: once }))));
}

console.log(`\nmesaj: ${pass} geçti, ${fail} hata`);
await env.cleanup();
if (fail) process.exit(1);
