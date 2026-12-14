// Web panelleri: ilk_sifreler (giriş bilgisi gönderme), acente_ucretleri yeni biçimi (paket + kişi başı, 'yok'),
// acente yetkilisinin kendi ücret/borç kayıtlarını okuması, muhasebe kaydı silme. Yerel öykünücü.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, deleteDoc, collection, query, where, serverTimestamp } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-webpanel',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();
const admin = async (fn) => env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));
const st = serverTimestamp;

await admin(async (db) => {
  const u = (id, t, a, extra = {}) => setDoc(doc(db, 'users', id), { user_type: t, agency_id: a, ...extra });
  await u('sa', 'super_admin', '');
  await u('mg', 'yonetici', '');
  await u('mh', 'muhasebe', '');
  await u('ds', 'destek', '');
  await u('agA', 'acente_admin', 'A');
  await u('agA2', 'acente_admin', 'A', { login_id: '2000002' });
  await u('agB', 'acente_admin', 'B');
  await u('h1', 'misafir', 'A', { login_id: '1234567' });
  await u('h2', 'misafir', 'A', { login_id: '1234568' });
  await u('r1', 'rehber', 'A', { login_id: '1234569' });
  await u('hB', 'misafir', 'B', { login_id: '7654321' });
  await setDoc(doc(db, 'agencies', 'A'), { name: 'A' });
  await setDoc(doc(db, 'agencies', 'B'), { name: 'B' });
  const ts = new Date();
  await setDoc(doc(db, 'ilk_sifreler', 'h2'), { agency_id: 'A', user_type: 'misafir', login_id: '1234568', sifre: 'Abc12345', created_at: ts });
  await setDoc(doc(db, 'ilk_sifreler', 'agA2'), { agency_id: 'A', user_type: 'acente_admin', login_id: '2000002', sifre: 'Yetkili123', created_at: ts });
  await setDoc(doc(db, 'ilk_sifreler', 'hB'), { agency_id: 'B', user_type: 'misafir', login_id: '7654321', sifre: 'Bbb12345', created_at: ts });
  await setDoc(doc(db, 'acente_ucretleri', 'A'), { donem: 'aylik', tutar: 500000, kisi_basi: 25000, duzenleyen_uid: 'sa', zaman: ts });
  await setDoc(doc(db, 'acente_ucretleri', 'B'), { donem: 'yok', tutar: 10000, kisi_basi: 10000, duzenleyen_uid: 'sa', zaman: ts });
  const h = (id, d) => setDoc(doc(db, 'muhasebe_hareketleri', id), { kategori: 'diger', aciklama: 'x', tutar: 100, tarih: '2026-12-01', odenen: 0, ekleyen_uid: 'sa', ekleyen_ad: 'S', olusturuldu: ts, ...d });
  await h('acente_A_2026-11', { tur: 'acente_borcu', acente_id: 'A' });
  await h('tahA', { tur: 'acente_tahsilati', acente_id: 'A' });
  await h('tahB', { tur: 'acente_tahsilati', acente_id: 'B' });
  await h('gider1', { tur: 'gider', acente_id: '' });
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const ok = (n, p) => t(n, () => assertSucceeds(p()));
const no = (n, p) => t(n, () => assertFails(p()));
const S = (db, id) => doc(db, 'ilk_sifreler', id);
const sifre = (o = {}) => ({ agency_id: 'A', user_type: 'misafir', login_id: '1234567', sifre: 'Xy123456', created_at: st(), ...o });

// ---- ilk_sifreler
await ok('ilk_sifre: acente yetkilisi kendi hacısına yazar', () => setDoc(S(as('agA'), 'h1'), sifre()));
await ok('ilk_sifre: acente yetkilisi rehberine yazar', () => setDoc(S(as('agA'), 'r1'), sifre({ user_type: 'rehber', login_id: '1234569' })));
await ok('ilk_sifre: yönetici yazar', () => setDoc(S(as('mg'), 'h1'), sifre()));
await ok('ilk_sifre: süper admin yetkili şifresi yazar', () => setDoc(S(as('sa'), 'agA2'), sifre({ user_type: 'acente_admin', login_id: '2000002' })));
await no('ilk_sifre: acente yetkilisi başka yetkilinin şifresini yazamaz', () => setDoc(S(as('agA'), 'agA2'), sifre({ user_type: 'acente_admin', login_id: '2000002' })));
await no('ilk_sifre: başka acentenin hacısına yazamaz', () => setDoc(S(as('agB'), 'h1'), sifre()));
await no('ilk_sifre: agency_id sahte (kendi acentesi gibi, kişi başka acentede)', () => setDoc(S(as('agB'), 'h1'), sifre({ agency_id: 'B' })));
await no('ilk_sifre: login_id kişiyle uyuşmuyor', () => setDoc(S(as('agA'), 'h1'), sifre({ login_id: '1111111' })));
await no('ilk_sifre: user_type kişiyle uyuşmuyor', () => setDoc(S(as('agA'), 'h1'), sifre({ user_type: 'rehber' })));
await no('ilk_sifre: kullanıcı belgesi yok', () => setDoc(S(as('agA'), 'yok'), sifre()));
await no('ilk_sifre: fazladan alan', () => setDoc(S(as('agA'), 'h1'), sifre({ x: 1 })));
await no('ilk_sifre: kısa şifre', () => setDoc(S(as('agA'), 'h1'), sifre({ sifre: '123' })));
await no('ilk_sifre: hacı kendisi yazamaz', () => setDoc(S(as('h1'), 'h1'), sifre()));
await no('ilk_sifre: muhasebe yazamaz', () => setDoc(S(as('mh'), 'h1'), sifre()));
await ok('ilk_sifre: acente yetkilisi kendi hacısınınkini okur', () => getDoc(S(as('agA'), 'h2')));
await ok('ilk_sifre: acente yetkilisi listeler (acente + tür süzgeciyle)', () => getDocs(query(collection(as('agA'), 'ilk_sifreler'), where('agency_id', '==', 'A'), where('user_type', 'in', ['misafir', 'rehber']))));
await no('ilk_sifre: tür süzgeçsiz liste reddedilir', () => getDocs(query(collection(as('agA'), 'ilk_sifreler'), where('agency_id', '==', 'A'))));
await no('ilk_sifre: acente yetkilisi diğer yetkilininkini okuyamaz', () => getDoc(S(as('agA'), 'agA2')));
await no('ilk_sifre: başka acenteninkini okuyamaz', () => getDoc(S(as('agA'), 'hB')));
await no('ilk_sifre: hacı kendi şifre kaydını okuyamaz', () => getDoc(S(as('h2'), 'h2')));
await no('ilk_sifre: destek okuyamaz', () => getDoc(S(as('ds'), 'h2')));
await no('ilk_sifre: muhasebe okuyamaz', () => getDoc(S(as('mh'), 'h2')));
await ok('ilk_sifre: yönetici yetkili şifresini okur', () => getDoc(S(as('mg'), 'agA2')));
await no('ilk_sifre: başka acente silemez', () => deleteDoc(S(as('agB'), 'h2')));
await ok('ilk_sifre: acente yetkilisi siler', () => deleteDoc(S(as('agA'), 'h2')));

// ---- acente_ucretleri
const U = (db, id) => doc(db, 'acente_ucretleri', id);
const ucret = (o = {}) => ({ donem: 'aylik', tutar: 500000, kisi_basi: 25000, baslangic: '2026-12-01', not: 'Sözleşme', duzenleyen_uid: 'sa', zaman: st(), ...o });
await ok('ücret: süper admin paket + kişi başı yazar', () => setDoc(U(as('sa'), 'A'), ucret()));
await ok('ücret: paket yok + kişi başı', () => setDoc(U(as('sa'), 'A'), ucret({ donem: 'yok', tutar: 0 })));
await ok('ücret: baslangic boş', () => setDoc(U(as('sa'), 'A'), ucret({ baslangic: '' })));
await no('ücret: yok döneminde tutar > 0', () => setDoc(U(as('sa'), 'A'), ucret({ donem: 'yok', tutar: 100 })));
await no('ücret: aylık tutar 0', () => setDoc(U(as('sa'), 'A'), ucret({ tutar: 0 })));
await no('ücret: eski kisi_basi dönemi yazılamaz', () => setDoc(U(as('sa'), 'A'), ucret({ donem: 'kisi_basi' })));
await no('ücret: kişi başı negatif', () => setDoc(U(as('sa'), 'A'), ucret({ kisi_basi: -1 })));
await no('ücret: kişi başı ondalık', () => setDoc(U(as('sa'), 'A'), ucret({ kisi_basi: 1.5 })));
await no('ücret: not 241 karakter', () => setDoc(U(as('sa'), 'A'), ucret({ not: 'x'.repeat(241) })));
await no('ücret: tarih biçimi yanlış', () => setDoc(U(as('sa'), 'A'), ucret({ baslangic: '01.12.2026' })));
await no('ücret: fazladan alan', () => setDoc(U(as('sa'), 'A'), ucret({ x: 1 })));
await no('ücret: başkası adına', () => setDoc(U(as('sa'), 'A'), ucret({ duzenleyen_uid: 'mg' })));
await no('ücret: muhasebe yazamaz', () => setDoc(U(as('mh'), 'A'), ucret({ duzenleyen_uid: 'mh' })));
await no('ücret: acente yetkilisi yazamaz', () => setDoc(U(as('agA'), 'A'), ucret({ duzenleyen_uid: 'agA' })));
await no('ücret: acente yoksa yazılamaz', () => setDoc(U(as('sa'), 'YOK'), ucret()));
await ok('ücret: muhasebe okur', () => getDoc(U(as('mh'), 'A')));
await ok('ücret: acente yetkilisi kendi ücretini okur', () => getDoc(U(as('agA'), 'A')));
await no('ücret: acente yetkilisi başka acentenin ücretini okuyamaz', () => getDoc(U(as('agA'), 'B')));
await no('ücret: hacı okuyamaz', () => getDoc(U(as('h1'), 'A')));

// ---- muhasebe_hareketleri
const H = (db, id) => doc(db, 'muhasebe_hareketleri', id);
const hareket = (o = {}) => ({ tur: 'acente_borcu', kategori: 'diger', acente_id: 'B', aciklama: 'x', tutar: 10000, tarih: '2026-12-01', odenen: 0, ekleyen_uid: 'sa', ekleyen_ad: 'S', olusturuldu: st(), ...o });
await no('hareket: paketi olmayan (yok) acenteye dönem borcu kesilemez', () => setDoc(H(as('sa'), 'acente_B_2026-12'), hareket({ tutar: 0 })));
await no('hareket: paketi olmayan acente, tutar uydurma', () => setDoc(H(as('sa'), 'acente_B_2026-12'), hareket()));
await ok('hareket: yok döneminde tahsilat yine yazılır', () => setDoc(H(as('sa'), 'tahB2'), hareket({ tur: 'acente_tahsilati' })));
const sorgu = (db, a) => query(collection(db, 'muhasebe_hareketleri'), where('acente_id', '==', a), where('tur', 'in', ['acente_borcu', 'acente_tahsilati']));
await ok('hareket: acente yetkilisi kendi borç/tahsilatını listeler', () => getDocs(sorgu(as('agA'), 'A')));
await no('hareket: acente yetkilisi başka acenteyi listeleyemez', () => getDocs(sorgu(as('agA'), 'B')));
await no('hareket: acente yetkilisi tür süzgeçsiz listeleyemez', () => getDocs(query(collection(as('agA'), 'muhasebe_hareketleri'), where('acente_id', '==', 'A'))));
await no('hareket: acente yetkilisi gideri okuyamaz', () => getDoc(H(as('agA'), 'gider1')));
await ok('hareket: acente yetkilisi kendi tahsilat kaydını okur', () => getDoc(H(as('agA'), 'tahA')));
await no('hareket: hacı okuyamaz', () => getDoc(H(as('h1'), 'tahA')));
await no('hareket: acente yetkilisi silemez', () => deleteDoc(H(as('agA'), 'tahA')));
await no('hareket: yönetici (muhasebe değil) silemez', () => deleteDoc(H(as('mg'), 'tahA')));
await ok('hareket: muhasebe siler', () => deleteDoc(H(as('mh'), 'tahA')));
await ok('hareket: süper admin siler', () => deleteDoc(H(as('sa'), 'gider1')));

console.log(`\nweb panel kuralları: ${pass} geçti, ${fail} başarısız`);
await env.cleanup();
if (fail) process.exit(1);
