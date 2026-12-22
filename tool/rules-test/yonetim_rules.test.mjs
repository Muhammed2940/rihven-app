// Web yönetim paneli kuralları: leads(+olaylar), email_outbox, site_icerik, paketler, purchases/entitlements okuma.
// Sözleşme: umrerehberim-web/docs/YONETIM_SOZLESME.md. Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, serverTimestamp, Timestamp } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-yonetim',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();
const ts = new Date('2026-01-01T00:00:00Z');
const admin = async (fn) => env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));

const roller = { sa: 'super_admin', mg: 'yonetici', ds: 'destek', mh: 'muhasebe', ag: 'acente_admin', gs: 'misafir', es: 'esnaf' };
await admin(async (db) => {
  for (const [id, r] of Object.entries(roller))
    await setDoc(doc(db, 'users', id), { user_type: r, agency_id: r === 'acente_admin' || r === 'misafir' ? 'ag_A' : '', shop_id: 'S1' });
  // sosyal oturum: belgesi super_admin yazsa bile misafir sayılmalı
  await setDoc(doc(db, 'users', 'soc'), { user_type: 'super_admin', agency_id: '' });
  await setDoc(doc(db, 'leads', 'L1'), { tur: 'acente', durum: 'yeni', ad: 'A', eposta: 'a@b.co', okundu: false,
    atanan_uid: '', atanan_ad: '', son_islem: '', created_at: ts, updated_at: ts });
  await setDoc(doc(db, 'leads', 'L1', 'olaylar', 'O1'), { tip: 'sistem', metin: 'x', yazan_uid: '', yazan_ad: '', zaman: ts });
  await setDoc(doc(db, 'email_outbox', 'E1'), { kime: 'a@b.co', durum: 'bekliyor' });
  await setDoc(doc(db, 'site_icerik', 'genel'), { tr: { a: 'b' } });
  await setDoc(doc(db, 'paketler', 'umre'), { fiyat: 1 });
  await setDoc(doc(db, 'purchases', 'P1'), { uid: 'x' });
  await setDoc(doc(db, 'entitlements', 'gs'), { paket: 'full', status: 'pending_approval' });
  await setDoc(doc(db, 'entitlements', 'other'), { paket: 'umre', status: 'active' });
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).firestore();
const google = (uid) => env.authenticatedContext(uid, { email: `${uid}@gmail.test`, email_verified: true, firebase: { sign_in_provider: 'google.com' } }).firestore();
const apple = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, email_verified: true, firebase: { sign_in_provider: 'apple.com' } }).firestore();
const anon = () => env.unauthenticatedContext().firestore();
const personel = { 'super_admin': 'sa', yonetici: 'mg', destek: 'ds', muhasebe: 'mh' };
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const ok = (n, p) => t(n, () => assertSucceeds(p()));
const no = (n, p) => t(n, () => assertFails(p()));
const st = serverTimestamp;
const hepsi = { sa: as('sa'), mg: as('mg'), ds: as('ds'), mh: as('mh'), ag: as('ag'), gs: as('gs'), es: as('es'), soc: google('soc'), apl: apple('soc'), anon: anon() };

// ---- leads
const L = (db, id = 'L1') => doc(db, 'leads', id);
const upd = (o = {}) => ({ durum: 'iletisimde', okundu: true, atanan_uid: 'ds', atanan_ad: 'Destek', son_islem: 'arandı', updated_at: st(), ...o });
for (const k of ['sa', 'mg', 'ds']) {
  await ok(`leads ${k} okur`, () => getDoc(L(hepsi[k])));
  await ok(`leads ${k} listeler`, () => getDocs(collection(hepsi[k], 'leads')));
  await ok(`leads ${k} günceller`, () => updateDoc(L(hepsi[k]), upd()));
}
for (const k of ['mh', 'ag', 'gs', 'es', 'soc', 'apl', 'anon']) {
  await no(`leads ${k} okuyamaz`, () => getDoc(L(hepsi[k])));
  await no(`leads ${k} güncelleyemez`, () => updateDoc(L(hepsi[k]), upd()));
}
for (const k of ['sa', 'mg', 'ds', 'mh', 'ag', 'gs', 'soc'])
  await no(`leads ${k} oluşturamaz`, () => setDoc(L(hepsi[k], 'YENI'), { tur: 'acente', durum: 'yeni', created_at: st(), updated_at: st() }));
await no('leads: sahte alan', () => updateDoc(L(hepsi.ds), upd({ ad: 'Hack' })));
await no('leads: tur değiştirilemez', () => updateDoc(L(hepsi.ds), upd({ tur: 'esnaf' })));
await no('leads: created_at değiştirilemez', () => updateDoc(L(hepsi.ds), upd({ created_at: st() })));
await no('leads: geçersiz durum', () => updateDoc(L(hepsi.ds), upd({ durum: 'bitti' })));
await no('leads: okundu string', () => updateDoc(L(hepsi.ds), upd({ okundu: 'evet' })));
await no('leads: son_islem 201 karakter', () => updateDoc(L(hepsi.ds), upd({ son_islem: 'x'.repeat(201) })));
await ok('leads: son_islem 200 karakter', () => updateDoc(L(hepsi.ds), upd({ son_islem: 'x'.repeat(200) })));
await no('leads: atanan_ad 121 karakter', () => updateDoc(L(hepsi.ds), upd({ atanan_ad: 'x'.repeat(121) })));
await no('leads: atanan_uid sayı', () => updateDoc(L(hepsi.ds), upd({ atanan_uid: 5 })));
await no('leads: updated_at istemci zamanı', () => updateDoc(L(hepsi.ds), upd({ updated_at: Timestamp.fromMillis(Date.now() - 86400000) })));
await no('leads: updated_at hiç güncellenmedi', () => updateDoc(L(hepsi.ds), { durum: 'olumlu' }));
await no('leads: destek silemez', () => deleteDoc(L(hepsi.ds)));
await no('leads: yönetici silemez', () => deleteDoc(L(hepsi.mg)));
// ---- olaylar
const O = (db, id = 'O1') => doc(db, 'leads', 'L1', 'olaylar', id);
const olay = (uid, o = {}) => ({ tip: 'not', metin: 'Arandı', yazan_uid: uid, yazan_ad: 'Ad', zaman: st(), ...o });
for (const k of ['sa', 'mg', 'ds']) {
  await ok(`olay ${k} okur`, () => getDoc(O(hepsi[k])));
  await ok(`olay ${k} listeler`, () => getDocs(collection(hepsi[k], 'leads', 'L1', 'olaylar')));
  await ok(`olay ${k} not ekler`, () => setDoc(O(hepsi[k], 'n_' + k), olay(k)));
}
await ok('olay tip durum', () => setDoc(O(hepsi.ds, 'd1'), olay('ds', { tip: 'durum' })));
await ok('olay tip eposta', () => setDoc(O(hepsi.ds, 'e1'), olay('ds', { tip: 'eposta' })));
for (const k of ['mh', 'ag', 'gs', 'es', 'soc', 'anon']) {
  await no(`olay ${k} okuyamaz`, () => getDoc(O(hepsi[k])));
  await no(`olay ${k} ekleyemez`, () => setDoc(O(hepsi[k], 'z_' + k), olay(k)));
}
await no('olay tip sistem (yalnız sunucu)', () => setDoc(O(hepsi.ds, 'x1'), olay('ds', { tip: 'sistem' })));
await no('olay başkası adına', () => setDoc(O(hepsi.ds, 'x2'), olay('mg')));
await no('olay zaman sahte', () => setDoc(O(hepsi.ds, 'x3'), olay('ds', { zaman: Timestamp.fromMillis(Date.now() - 86400000) })));
await no('olay boş metin', () => setDoc(O(hepsi.ds, 'x4'), olay('ds', { metin: '' })));
await no('olay metin 4001', () => setDoc(O(hepsi.ds, 'x5'), olay('ds', { metin: 'x'.repeat(4001) })));
await ok('olay metin 4000', () => setDoc(O(hepsi.ds, 'x6'), olay('ds', { metin: 'x'.repeat(4000) })));
await no('olay yazan_ad 121', () => setDoc(O(hepsi.ds, 'x7'), olay('ds', { yazan_ad: 'x'.repeat(121) })));
await no('olay sahte alan', () => setDoc(O(hepsi.ds, 'x8'), { ...olay('ds'), ekstra: 1 }));
await no('olay eksik alan', () => { const o = olay('ds'); delete o.yazan_ad; return setDoc(O(hepsi.ds, 'x9'), o); });
await no('olay metin sayı', () => setDoc(O(hepsi.ds, 'x10'), olay('ds', { metin: 5 })));
await no('olay güncellenemez', () => updateDoc(O(hepsi.sa), { metin: 'değişti' }));
await no('olay destek silemez', () => deleteDoc(O(hepsi.ds, 'n_ds')));
await ok('olay süper siler', () => deleteDoc(O(hepsi.sa, 'n_sa')));

// ---- email_outbox
const E = (db, id) => doc(db, 'email_outbox', id);
const mail = (uid, o = {}) => ({ kime: 'ali@ornek.com', kime_ad: 'Ali', konu: 'Merhaba', govde: 'Metin', lead_id: 'L1', durum: 'bekliyor',
  hata: '', olusturan_uid: uid, olusturan_ad: 'Ad', created_at: st(), ...o });
for (const k of ['sa', 'mg', 'ds']) {
  await ok(`outbox ${k} ekler`, () => setDoc(E(hepsi[k], 'm_' + k), mail(k)));
  await ok(`outbox ${k} okur`, () => getDoc(E(hepsi[k], 'E1')));
}
for (const k of ['mh', 'ag', 'gs', 'es', 'soc', 'apl', 'anon']) {
  await no(`outbox ${k} ekleyemez`, () => setDoc(E(hepsi[k], 'z_' + k), mail(k)));
  await no(`outbox ${k} okuyamaz`, () => getDoc(E(hepsi[k], 'E1')));
}
await no('outbox durum gonderildi', () => setDoc(E(hepsi.ds, 'a1'), mail('ds', { durum: 'gonderildi' })));
await no('outbox hata dolu', () => setDoc(E(hepsi.ds, 'a2'), mail('ds', { hata: 'x' })));
await no('outbox başkası adına', () => setDoc(E(hepsi.ds, 'a3'), mail('mg')));
await no('outbox created_at sahte', () => setDoc(E(hepsi.ds, 'a4'), mail('ds', { created_at: Timestamp.fromMillis(Date.now() - 86400000) })));
await no('outbox sahte alan (gonderildi_at)', () => setDoc(E(hepsi.ds, 'a5'), mail('ds', { gonderildi_at: st() })));
await no('outbox eksik alan', () => { const o = mail('ds'); delete o.govde; return setDoc(E(hepsi.ds, 'a6'), o); });
await no('outbox kime geçersiz', () => setDoc(E(hepsi.ds, 'a7'), mail('ds', { kime: 'ali-ornek.com' })));
await no('outbox kime boşluklu', () => setDoc(E(hepsi.ds, 'a8'), mail('ds', { kime: 'a li@x.com' })));
await no('outbox kime 255', () => setDoc(E(hepsi.ds, 'a9'), mail('ds', { kime: 'a'.repeat(245) + '@ornek.com' })));
await no('outbox konu boş', () => setDoc(E(hepsi.ds, 'b1'), mail('ds', { konu: '' })));
await no('outbox konu 201', () => setDoc(E(hepsi.ds, 'b2'), mail('ds', { konu: 'x'.repeat(201) })));
await no('outbox govde boş', () => setDoc(E(hepsi.ds, 'b3'), mail('ds', { govde: '' })));
await no('outbox govde 20001', () => setDoc(E(hepsi.ds, 'b4'), mail('ds', { govde: 'x'.repeat(20001) })));
await ok('outbox govde 20000', () => setDoc(E(hepsi.ds, 'b5'), mail('ds', { govde: 'x'.repeat(20000) })));
await no('outbox lead_id 129', () => setDoc(E(hepsi.ds, 'b6'), mail('ds', { lead_id: 'x'.repeat(129) })));
await ok('outbox lead_id boş', () => setDoc(E(hepsi.ds, 'b7'), mail('ds', { lead_id: '' })));
await no('outbox kime_ad 121', () => setDoc(E(hepsi.ds, 'b8'), mail('ds', { kime_ad: 'x'.repeat(121) })));
await no('outbox konu sayı', () => setDoc(E(hepsi.ds, 'b9'), mail('ds', { konu: 5 })));
await no('outbox bekliyor→gonderildi atlanamaz', () => updateDoc(E(hepsi.sa, 'E1'), { durum: 'gonderildi', gonderildi_at: st(), gonderen_uid: 'sa' }));
// Panelden doğrudan gönderim (EmailJS): bekliyor|hata -> gonderiliyor -> gonderildi|hata
await admin(async (db) => {
  for (const id of ['G1', 'G2', 'G3', 'G4']) await setDoc(doc(db, 'email_outbox', id), mail('sa', { created_at: ts }));
});
for (const k of ['mh', 'ag', 'gs', 'anon']) await no(`outbox ${k} gönderime alamaz`, () => updateDoc(E(hepsi[k], 'G1'), { durum: 'gonderiliyor', gonderen_uid: k }));
await no('outbox gönderen başkası', () => updateDoc(E(hepsi.ds, 'G1'), { durum: 'gonderiliyor', gonderen_uid: 'sa' }));
await no('outbox gönderimde içerik değişmez', () => updateDoc(E(hepsi.ds, 'G1'), { durum: 'gonderiliyor', gonderen_uid: 'ds', konu: 'Başka' }));
await no('outbox gönderiliyor + gonderildi_at', () => updateDoc(E(hepsi.ds, 'G1'), { durum: 'gonderiliyor', gonderen_uid: 'ds', gonderildi_at: st() }));
await ok('outbox destek gönderime alır', () => updateDoc(E(hepsi.ds, 'G1'), { durum: 'gonderiliyor', gonderen_uid: 'ds' }));
await no('outbox gönderiliyor iki kez alınamaz', () => updateDoc(E(hepsi.mg, 'G1'), { durum: 'gonderiliyor', gonderen_uid: 'mg' }));
await no('outbox gonderildi zamanı sahte', () => updateDoc(E(hepsi.ds, 'G1'), { durum: 'gonderildi', gonderildi_at: Timestamp.fromMillis(Date.now() - 86400000) }));
await ok('outbox gonderildi', () => updateDoc(E(hepsi.ds, 'G1'), { durum: 'gonderildi', gonderildi_at: st() }));
await no('outbox gönderilmiş yeniden alınamaz', () => updateDoc(E(hepsi.ds, 'G1'), { durum: 'gonderiliyor', gonderen_uid: 'ds' }));
await ok('outbox yönetici gönderime alır', () => updateDoc(E(hepsi.mg, 'G2'), { durum: 'gonderiliyor', gonderen_uid: 'mg' }));
await no('outbox hata metni boş', () => updateDoc(E(hepsi.mg, 'G2'), { durum: 'hata', hata: '' }));
await no('outbox hata 501', () => updateDoc(E(hepsi.mg, 'G2'), { durum: 'hata', hata: 'x'.repeat(501) }));
await ok('outbox hata', () => updateDoc(E(hepsi.mg, 'G2'), { durum: 'hata', hata: 'EmailJS 400' }));
await ok('outbox hatalı yeniden denenir', () => updateDoc(E(hepsi.ds, 'G2'), { durum: 'gonderiliyor', gonderen_uid: 'ds', hata: '' }));
await ok('outbox takılan başkası hataya çeker', () => updateDoc(E(hepsi.sa, 'G2'), { durum: 'hata', hata: 'Yarım kaldı', gonderen_uid: 'sa' }));
await no('outbox bekliyor→hata atlanamaz', () => updateDoc(E(hepsi.sa, 'G3'), { durum: 'hata', hata: 'x', gonderen_uid: 'sa' }));

// ---- platform_settings/eposta (e-posta servisi bağlantısı)
await admin(async (db) => setDoc(doc(db, 'platform_settings', 'eposta'), { saglayici: 'emailjs', service_id: 's' }));
for (const k of ['sa', 'mg', 'ds']) await ok(`eposta ayarı ${k} okur`, () => getDoc(doc(hepsi[k], 'platform_settings', 'eposta')));
for (const k of ['ag', 'gs', 'es', 'soc', 'anon']) await no(`eposta ayarı ${k} okuyamaz`, () => getDoc(doc(hepsi[k], 'platform_settings', 'eposta')));
await ok('eposta ayarı süper yazar', () => setDoc(doc(hepsi.sa, 'platform_settings', 'eposta'), { service_id: 'x' }, { merge: true }));
for (const k of ['mg', 'ds']) await no(`eposta ayarı ${k} yazamaz`, () => setDoc(doc(hepsi[k], 'platform_settings', 'eposta'), { service_id: 'x' }, { merge: true }));
await no('outbox destek silemez', () => deleteDoc(E(hepsi.ds, 'E1')));
await ok('outbox süper siler', () => deleteDoc(E(hepsi.sa, 'm_sa')));

// ---- site_icerik
const S = (db, id) => doc(db, 'site_icerik', id);
const ic = (uid, o = {}) => ({ tr: { 'a.b': 'Merhaba' }, en: { 'a.b': 'Hello' }, ar: {}, updated_at: st(), updated_by_uid: uid, updated_by_ad: 'Ad', ...o });
for (const k of ['anon', 'gs', 'soc', 'sa']) await ok(`site_icerik ${k} okur`, () => getDoc(S(hepsi[k], 'genel')));
for (const k of ['sa', 'mg']) {
  await ok(`site_icerik ${k} yazar`, () => setDoc(S(hepsi[k], 'destek'), ic(k)));
  await ok(`site_icerik ${k} _yayin`, () => setDoc(S(hepsi[k], '_yayin'), { istendi_at: st(), istendi_by_ad: 'Ad', not: 'yayınla' }));
}
for (const k of ['ds', 'mh', 'ag', 'gs', 'es', 'soc', 'apl', 'anon']) {
  await no(`site_icerik ${k} yazamaz`, () => setDoc(S(hepsi[k], 'esnaf'), ic(k)));
  await no(`site_icerik ${k} _yayin yazamaz`, () => setDoc(S(hepsi[k], '_yayin'), { istendi_at: st(), istendi_by_ad: 'Ad' }));
}
await no('site_icerik sahte alan', () => setDoc(S(hepsi.mg, 'esnaf'), ic('mg', { xyz: 1 })));
await no('site_icerik tr string', () => setDoc(S(hepsi.mg, 'esnaf'), ic('mg', { tr: 'düz' })));
await no('site_icerik en liste', () => setDoc(S(hepsi.mg, 'esnaf'), ic('mg', { en: [1] })));
await no('site_icerik başkası adına', () => setDoc(S(hepsi.mg, 'esnaf'), ic('sa')));
await no('site_icerik updated_at sahte', () => setDoc(S(hepsi.mg, 'esnaf'), ic('mg', { updated_at: Timestamp.fromMillis(Date.now() - 86400000) })));
await no('site_icerik istendi_at sahte', () => setDoc(S(hepsi.mg, '_yayin'), { istendi_at: Timestamp.fromMillis(1000), istendi_by_ad: 'A' }));
await no('site_icerik not sayı', () => setDoc(S(hepsi.mg, '_yayin'), { istendi_at: st(), not: 5 }));
await no('site_icerik not 1001', () => setDoc(S(hepsi.mg, '_yayin'), { istendi_at: st(), not: 'x'.repeat(1001) }));
await ok('site_icerik yönetici günceller', () => updateDoc(S(hepsi.mg, 'destek'), { 'tr.x': 'y', updated_at: st(), updated_by_uid: 'mg', updated_by_ad: 'Ad' }));
await no('site_icerik yönetici silemez', () => deleteDoc(S(hepsi.mg, 'destek')));
await ok('site_icerik süper siler', () => deleteDoc(S(hepsi.sa, 'destek')));

// ---- paketler
const P = (db, id) => doc(db, 'paketler', id);
const tm = (a) => ({ tr: a, en: a, ar: a });
const pk = (uid, o = {}) => ({ sira: 2, aktif: true, ad: tm('Umre'), rozet: tm(''), sure_metni: tm('30 gün'), fiyat: 349.99, para: 'TRY',
  sure_gun: 30, kisi: 1, maddeler: [tm('a'), tm('b')], magaza_urun: { android: 'umre_paketi_30g', ios: 'umre_paketi_30g' },
  updated_at: st(), updated_by_uid: uid, updated_by_ad: 'Ad', ...o });
for (const k of ['anon', 'gs', 'soc', 'ds']) await ok(`paketler ${k} okur`, () => getDoc(P(hepsi[k], 'umre')));
await ok('paketler süper yazar', () => setDoc(P(hepsi.sa, 'umre'), pk('sa')));
for (const id of ['ucretsiz', 'aile', 'full']) await ok(`paketler id ${id}`, () => setDoc(P(hepsi.sa, id), pk('sa', id === 'ucretsiz' ? { fiyat: 0 } : {})));
await ok('paketler fiyat int', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { fiyat: 350 })));
await ok('paketler USD', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { para: 'USD' })));
for (const k of ['mg', 'ds', 'mh', 'ag', 'gs', 'es', 'soc', 'apl', 'anon'])
  await no(`paketler ${k} yazamaz`, () => setDoc(P(hepsi[k], 'umre'), pk(k)));
await no('paketler geçersiz id', () => setDoc(P(hepsi.sa, 'premium'), pk('sa')));
await no('paketler sahte alan', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { gizli: 1 })));
await no('paketler eksik alan (fiyat)', () => { const o = pk('sa'); delete o.fiyat; return setDoc(P(hepsi.sa, 'umre'), o); });
await no('paketler fiyat negatif', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { fiyat: -1 })));
await no('paketler fiyat string', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { fiyat: '349' })));
await no('paketler para EUR', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { para: 'EUR' })));
await no('paketler sira float', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { sira: 1.5 })));
await no('paketler sure_gun string', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { sure_gun: '30' })));
await no('paketler kisi float', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { kisi: 1.5 })));
await no('paketler aktif string', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { aktif: 'evet' })));
await no('paketler ad string', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { ad: 'Umre' })));
await no('paketler ad sahte dil', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { ad: { tr: 'a', fr: 'b' } })));
await no('paketler rozet map değil', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { rozet: 'x' })));
await no('paketler maddeler boş', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { maddeler: [] })));
await no('paketler maddeler 13', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { maddeler: Array.from({ length: 13 }, () => tm('x')) })));
await ok('paketler maddeler 12', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { maddeler: Array.from({ length: 12 }, () => tm('x')) })));
await no('paketler maddeler liste değil', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { maddeler: 'x' })));
await no('paketler updated_at sahte', () => setDoc(P(hepsi.sa, 'umre'), pk('sa', { updated_at: Timestamp.fromMillis(1000) })));
await no('paketler başkası adına', () => setDoc(P(hepsi.sa, 'umre'), pk('mg')));
await ok('paketler süper siler', () => deleteDoc(P(hepsi.sa, 'full')));
await no('paketler yönetici silemez', () => deleteDoc(P(hepsi.mg, 'umre')));

// ---- purchases / entitlements okuma
for (const k of ['sa', 'mh']) {
  await ok(`purchases ${k} okur`, () => getDoc(doc(hepsi[k], 'purchases', 'P1')));
  await ok(`entitlements ${k} okur`, () => getDoc(doc(hepsi[k], 'entitlements', 'other')));
  await ok(`entitlements ${k} listeler`, () => getDocs(collection(hepsi[k], 'entitlements')));
}
for (const k of ['mg', 'ds', 'ag', 'gs', 'es', 'soc', 'anon']) {
  await no(`purchases ${k} okuyamaz`, () => getDoc(doc(hepsi[k], 'purchases', 'P1')));
  await no(`entitlements ${k} başkasınınkini okuyamaz`, () => getDoc(doc(hepsi[k], 'entitlements', 'other')));
}
await ok('entitlements kendi hakkını okur', () => getDoc(doc(hepsi.gs, 'entitlements', 'gs')));
await no('purchases muhasebe yazamaz', () => setDoc(doc(hepsi.mh, 'purchases', 'P2'), { uid: 'x' }));
await no('entitlements muhasebe yazamaz', () => updateDoc(doc(hepsi.mh, 'entitlements', 'other'), { status: 'active' }));
await no('entitlements muhasebe oluşturamaz', () => setDoc(doc(hepsi.mh, 'entitlements', 'yeni'), { paket: 'full', status: 'active' }));

console.log(`\nyonetim: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
