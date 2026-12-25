// Arkadaş kodu + arkadaşlık + arkadaş sohbeti kuralları (arkadas_kodlari, arkadasliklar, sohbetler/ar_*).
// lib/features/mesajlar. Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import {
  doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, query, where, serverTimestamp, writeBatch, addDoc,
} from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-arkadas-mesaj',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();

await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  const u = (id, d) => setDoc(doc(db, 'users', id), d);
  const bireysel = (ad) => ({ user_type: 'misafir', agency_id: '', account_kind: 'bireysel', user_name: ad });
  await u('b1', bireysel('Ayşe'));
  await u('b2', bireysel('Ali'));
  await u('b3', bireysel('Üçüncü'));
  await u('h1', { user_type: 'misafir', agency_id: 'acA', user_name: 'Hacı' });
  await u('adm', { user_type: 'acente_admin', agency_id: 'acA', user_name: 'Acente' });
  await u('esn', { user_type: 'esnaf', agency_id: '', shop_id: 'S1', user_name: 'Dükkan' });
});

const as = (uid, provider = 'google.com') =>
  env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: provider } }).firestore();
const anon = () => env.unauthenticatedContext().firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}

const K1 = 'ABCD2345', K2 = 'EFGH6789', K3 = 'JKMN2345';
const kod = (uid, ad, over = {}) => ({ uid, ad, olusturuldu: serverTimestamp(), ...over });
const kodRef = (uid, k) => doc(as(uid), 'arkadas_kodlari', k);

console.log('Arkadaş mesajlaşması kuralları');
// Kodlar
await t('kendi kodunu oluşturur', () => assertSucceeds(setDoc(kodRef('b1', K1), kod('b1', 'Ayşe'))));
await t('ikinci kullanıcı kodunu oluşturur', () => assertSucceeds(setDoc(kodRef('b2', K2), kod('b2', 'Ali'))));
await t('acenteli hacı da kod oluşturur', () => assertSucceeds(setDoc(doc(as('h1', 'password'), 'arkadas_kodlari', K3), kod('h1', 'Hacı'))));
await t('başkası adına kod yazılamaz', () => assertFails(setDoc(kodRef('b3', 'PQRS2345'), kod('b1', 'Ayşe'))));
await t('başkasının adıyla kod açılamaz', () => assertFails(setDoc(kodRef('b3', 'PQRS2345'), kod('b3', 'Ayşe'))));
await t('karışan karakterli kod reddedilir', () => assertFails(setDoc(kodRef('b3', 'ABCD0OIL'), kod('b3', 'Üçüncü'))));
await t('dolu kodun üstüne yazılamaz', () => assertFails(setDoc(kodRef('b3', K1), kod('b3', 'Üçüncü'))));
await t('esnaf kod oluşturamaz', () => assertFails(setDoc(doc(as('esn', 'password'), 'arkadas_kodlari', 'PQRS2345'), kod('esn', 'Dükkan'))));
await t('girişsiz kod okuyamaz', () => assertFails(getDoc(doc(anon(), 'arkadas_kodlari', K1))));
await t('kod bilinirse tek belge okunur', () => assertSucceeds(getDoc(kodRef('b2', K1))));
await t('kodlar listelenemez', () => assertFails(getDocs(collection(as('b3'), 'arkadas_kodlari'))));
await t('başkasının kodu uid ile sorgulanamaz', () =>
  assertFails(getDocs(query(collection(as('b3'), 'arkadas_kodlari'), where('uid', '==', 'b1')))));
await t('kendi kodunu sorguyla bulur', () =>
  assertSucceeds(getDocs(query(collection(as('b1'), 'arkadas_kodlari'), where('uid', '==', 'b1')))));
await t('başkasının kodunu silemez', () => assertFails(deleteDoc(kodRef('b3', K1))));
await t('kodun sahibi değiştirilemez', () => assertFails(updateDoc(kodRef('b1', K1), { uid: 'b3' })));

// İstek
const fid = 'fr_b1_b2';
const istek = (over = {}) => ({
  uyeler: ['b1', 'b2'], adlar: { b1: 'Ayşe', b2: 'Ali' }, isteyen: 'b1', kod: K2, durum: 'bekliyor',
  olusturuldu: serverTimestamp(), guncellendi: serverTimestamp(), ...over,
});
const fRef = (uid, id = fid) => doc(as(uid), 'arkadasliklar', id);
await t('olmayan arkadaşlığı taraf okuyabilir', () => assertSucceeds(getDoc(fRef('b1'))));
await t('olmayan arkadaşlığı üçüncü kişi okuyamaz', () => assertFails(getDoc(fRef('b3'))));
await t('yanlış kodla istek atılamaz', () => assertFails(setDoc(fRef('b1'), istek({ kod: K3 }))));
await t('olmayan kodla istek atılamaz', () => assertFails(setDoc(fRef('b1'), istek({ kod: 'ZZZZ9999' }))));
await t('doğrudan kabul durumunda istek atılamaz', () => assertFails(setDoc(fRef('b1'), istek({ durum: 'kabul' }))));
await t('karşı taraf adına istek atılamaz', () => assertFails(setDoc(fRef('b1'), istek({ isteyen: 'b2' }))));
await t('sahte adla istek atılamaz', () => assertFails(setDoc(fRef('b1'), istek({ adlar: { b1: 'Ali', b2: 'Ali' } }))));
await t('kendini ekleyemez', () => assertFails(setDoc(fRef('b1', 'fr_b1_b1'),
  istek({ uyeler: ['b1', 'b1'], adlar: { b1: 'Ayşe' }, kod: K1 }))));
await t('üçüncü kişi başkaları için istek atamaz', () => assertFails(setDoc(fRef('b3'), istek())));
await t('kodu bilen istek gönderir', () => assertSucceeds(setDoc(fRef('b1'), istek())));

// Sohbet: kabul öncesi
const sid = 'ar_b1_b2';
const sohbet = (over = {}) => ({
  tur: 'arkadas', uyeler: ['b1', 'b2'], adlar: { b1: 'Ayşe', b2: 'Ali' },
  guncellendi: serverTimestamp(), son_mesaj: { metin: '', gonderen: '' }, okundu: {}, ...over,
});
const sRef = (uid, id = sid) => doc(as(uid), 'sohbetler', id);
await t('kabul olmadan sohbet açılamaz', () => assertFails(setDoc(sRef('b1'), sohbet())));
await t('isteyen kendi isteğini kabul edemez', () =>
  assertFails(updateDoc(fRef('b1'), { durum: 'kabul', guncellendi: serverTimestamp() })));
await t('üçüncü kişi kabul edemez', () =>
  assertFails(updateDoc(fRef('b3'), { durum: 'kabul', guncellendi: serverTimestamp() })));
await t('üçüncü kişi isteği okuyamaz', () => assertFails(getDoc(fRef('b3'))));
await t('üçüncü kişi isteği silemez', () => assertFails(deleteDoc(fRef('b3'))));
await t('istek listesi (array-contains) okunur', () =>
  assertSucceeds(getDocs(query(collection(as('b2'), 'arkadasliklar'), where('uyeler', 'array-contains', 'b2')))));
await t('başkasının istek listesi okunamaz', () =>
  assertFails(getDocs(query(collection(as('b3'), 'arkadasliklar'), where('uyeler', 'array-contains', 'b2')))));
await t('kabul ederken adlar değiştirilemez', () =>
  assertFails(updateDoc(fRef('b2'), { durum: 'kabul', guncellendi: serverTimestamp(), 'adlar.b1': 'x' })));
await t('karşı taraf kabul eder', () =>
  assertSucceeds(updateDoc(fRef('b2'), { durum: 'kabul', guncellendi: serverTimestamp() })));

// Sohbet ve mesajlar
await t('olmayan sohbeti üçüncü kişi okuyamaz', () => assertFails(getDoc(sRef('b3'))));
await t('olmayan sohbeti taraf okur (oluştur akışı)', () => assertSucceeds(getDoc(sRef('b1'))));
await t('üçüncü kişi sohbet açamaz', () => assertFails(setDoc(sRef('b3'), sohbet())));
await t('farklı adlarla sohbet açılamaz', () => assertFails(setDoc(sRef('b1'), sohbet({ adlar: { b1: 'x', b2: 'y' } }))));
await t('arkadaş sohbetine agency_id eklenemez', () => assertFails(setDoc(sRef('b1'), sohbet({ agency_id: '' }))));
await t('arkadaşlar sohbet açar', () => assertSucceeds(setDoc(sRef('b1'), sohbet())));

const msj = (uid, over = {}) => ({ gonderen: uid, gonderen_ad: 'Ad', tur: 'yazi', metin: 'Selam', zaman: serverTimestamp(), ...over });
const gonder = (uid, m = msj(uid)) => {
  const db = as(uid);
  const b = writeBatch(db);
  b.set(doc(collection(db, 'sohbetler', sid, 'mesajlar')), m);
  b.update(doc(db, 'sohbetler', sid), {
    son_mesaj: { metin: 'Selam', gonderen: uid }, guncellendi: serverTimestamp(), [`okundu.${uid}`]: serverTimestamp(),
  });
  return b.commit();
};
await t('arkadaş mesaj gönderir', () => assertSucceeds(gonder('b1')));
await t('karşı taraf yanıtlar', () => assertSucceeds(gonder('b2')));
await t('konum gönderilir', () => assertSucceeds(gonder('b1', msj('b1', { tur: 'konum', lat: 21.4, lng: 39.8 }))));
await t('konum sayı değilse reddedilir', () => assertFails(gonder('b1', msj('b1', { tur: 'konum', lat: 'a', lng: 39.8 }))));
await t('başkası adına mesaj atılamaz', () => assertFails(gonder('b1', msj('b2'))));
await t('boş mesaj reddedilir', () => assertFails(gonder('b1', msj('b1', { metin: '' }))));
await t('2000 karakteri aşan mesaj reddedilir', () => assertFails(gonder('b1', msj('b1', { metin: 'a'.repeat(2001) }))));
await t('istemci zamanı reddedilir', () => assertFails(gonder('b1', msj('b1', { zaman: new Date() }))));
await t('üçüncü kişi sohbeti okuyamaz', () => assertFails(getDoc(sRef('b3'))));
await t('üçüncü kişi mesajları okuyamaz', () => assertFails(getDocs(collection(as('b3'), 'sohbetler', sid, 'mesajlar'))));
await t('üçüncü kişi yazamaz', () => assertFails(gonder('b3')));
await t('acente yetkilisi arkadaş sohbetini okuyamaz', () => assertFails(getDoc(sRef('adm'))));
await t('acentesiz liste: uyeler + tur sorgusu', () => assertSucceeds(getDocs(query(collection(as('b1'), 'sohbetler'),
  where('uyeler', 'array-contains', 'b1'), where('tur', '==', 'arkadas')))));
await t('acentesiz kullanıcı tur filtresiz listeleyemez', () =>
  assertFails(getDocs(query(collection(as('b1'), 'sohbetler'), where('uyeler', 'array-contains', 'b1')))));
await t('başkasının sohbetlerini listeleyemez', () => assertFails(getDocs(query(collection(as('b3'), 'sohbetler'),
  where('uyeler', 'array-contains', 'b1'), where('tur', '==', 'arkadas')))));

let benimMid, onunMid;
await env.withSecurityRulesDisabled(async (ctx) => {
  const c = collection(ctx.firestore(), 'sohbetler', sid, 'mesajlar');
  benimMid = (await addDoc(c, msj('b1'))).id;
  onunMid = (await addDoc(c, msj('b2'))).id;
});
const mRef = (uid, id) => doc(as(uid), 'sohbetler', sid, 'mesajlar', id);
await t('mesaj düzenlenemez', () => assertFails(updateDoc(mRef('b1', benimMid), { metin: 'değişti' })));
await t('karşı tarafın mesajını silemez', () => assertFails(deleteDoc(mRef('b1', onunMid))));
await t('kendi mesajını siler', () => assertSucceeds(deleteDoc(mRef('b1', benimMid))));

// Arkadaşlık bitince
await t('taraf arkadaşlıktan çıkarır', () => assertSucceeds(deleteDoc(fRef('b2'))));
await t('silinen arkadaşlıkta mesaj eklenemez', () => assertFails(gonder('b1')));
await t('silinen arkadaşlıkta yalnız mesaj belgesi de eklenemez', () =>
  assertFails(addDoc(collection(as('b1'), 'sohbetler', sid, 'mesajlar'), msj('b1'))));
await t('silinen arkadaşlıkta son_mesaj yazılamaz', () => assertFails(updateDoc(sRef('b1'),
  { son_mesaj: { metin: 'x', gonderen: 'b1' }, guncellendi: serverTimestamp() })));
await t('eski sohbet okunur kalır', () => assertSucceeds(getDocs(collection(as('b1'), 'sohbetler', sid, 'mesajlar'))));
await t('eski sohbette okundu yazılabilir', () =>
  assertSucceeds(updateDoc(sRef('b1'), { 'okundu.b1': serverTimestamp() })));
await t('kod yenilenince eski kodla istek atılamaz', async () => {
  await assertSucceeds(deleteDoc(kodRef('b2', K2)));
  await assertFails(setDoc(fRef('b1'), istek()));
});

console.log(`\narkadaş mesaj: ${pass} geçti, ${fail} hata`);
await env.cleanup();
if (fail) process.exit(1);
