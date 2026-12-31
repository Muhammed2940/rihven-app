// Web panelleri: ilk_sifreler (giriş bilgisi gönderme), acente_ucretleri yeni biçimi (paket + kişi başı, 'yok'),
// acente yetkilisinin kendi ücret/borç kayıtlarını okuması, muhasebe kaydı silme. Yerel öykünücü.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, deleteDoc, collection, query, where, serverTimestamp, writeBatch, Timestamp } from 'firebase/firestore';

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
  const son = Timestamp.fromMillis(Date.now() + 3 * 86400000);
  await setDoc(doc(db, 'ilk_sifreler', 'h2'), { agency_id: 'A', user_type: 'misafir', login_id: '1234568', sifre: 'Abc12345', created_at: ts, expires_at: son });
  await setDoc(doc(db, 'ilk_sifreler', 'eski'), { agency_id: 'A', user_type: 'misafir', login_id: '1000001', sifre: 'Eski12345', created_at: ts, expires_at: Timestamp.fromMillis(Date.now() - 1000) });
  await setDoc(doc(db, 'ilk_sifreler', 'suresiz'), { agency_id: 'A', user_type: 'misafir', login_id: '1000002', sifre: 'Eski12345', created_at: ts });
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
const gun = (n) => Timestamp.fromMillis(Date.now() + n * 86400000);
const sifre = (o = {}) => ({ agency_id: 'A', user_type: 'misafir', login_id: '1234567', sifre: 'Xy123456', created_at: st(), expires_at: gun(6), ...o });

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
await ok('ilk_sifre: acente yetkilisi listeler (acente + tür süzgeciyle)', () => getDocs(query(collection(as('agA'), 'ilk_sifreler'), where('agency_id', '==', 'A'), where('user_type', 'in', ['misafir', 'rehber']), where('expires_at', '>', gun(1 / 288)))));
await no('ilk_sifre: süre süzgeçsiz liste reddedilir', () => getDocs(query(collection(as('agA'), 'ilk_sifreler'), where('agency_id', '==', 'A'), where('user_type', 'in', ['misafir', 'rehber']))));
await no('ilk_sifre: süresi geçmiş okunamaz (süper admin dahil)', () => getDoc(S(as('sa'), 'eski')));
await no('ilk_sifre: süresiz eski belge okunamaz', () => getDoc(S(as('agA'), 'suresiz')));
await ok('ilk_sifre: süresi geçmiş silinebilir', () => deleteDoc(S(as('agA'), 'eski')));
await no('ilk_sifre: expires_at zorunlu', () => { const d = sifre(); delete d.expires_at; return setDoc(S(as('agA'), 'h1'), d); });
await no('ilk_sifre: 7 günden uzun süre olmaz', () => setDoc(S(as('agA'), 'h1'), sifre({ expires_at: gun(8) })));
await no('ilk_sifre: geçmiş süre olmaz', () => setDoc(S(as('agA'), 'h1'), sifre({ expires_at: gun(-1) })));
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

// ---- gezilecek yerler (rehber_mekanlar, rehber_gorseller, rehber_notlari)
const anon = () => env.unauthenticatedContext().firestore();
const imza = (uid) => ({ updated_at: st(), updated_by_uid: uid, updated_by_ad: 'Ad' });
const RM = (db, id) => doc(db, 'rehber_mekanlar', id);
const yer = (uid, o = {}) => ({ veri: { ad: { tr: 'Hira' }, konum: { lat: 21.4, lng: 39.8 } }, durum: 'aktif', yeni: false, sira: null,
  gorsel_kaldir: false, gorsel_yazar: '', ...imza(uid), ...o });
await ok('rehber: süper admin yer kaydeder', () => setDoc(RM(as('sa'), 'hira'), yer('sa')));
await ok('rehber: yönetici yer kaydeder', () => setDoc(RM(as('mg'), 'hira'), yer('mg', { sira: 3, durum: 'gizli' })));
await ok('rehber: yalnız görsel alanı (merge)', () => setDoc(RM(as('mg'), 'sevr'), { gorsel_id: 'sevr-abc123', gorsel_kaldir: false, ...imza('mg') }, { merge: true }));
await ok('rehber: veri olmadan (yalnız gizleme)', () => setDoc(RM(as('mg'), 'uhud'), { durum: 'gizli', yeni: false, sira: null, gorsel_kaldir: false, gorsel_yazar: '', ...imza('mg') }));
await no('rehber: destek yazamaz', () => setDoc(RM(as('ds'), 'hira'), yer('ds')));
await no('rehber: acente yetkilisi yazamaz', () => setDoc(RM(as('agA'), 'hira'), yer('agA')));
await no('rehber: hacı yazamaz', () => setDoc(RM(as('h1'), 'hira'), yer('h1')));
await no('rehber: geçersiz kimlik', () => setDoc(RM(as('sa'), 'Hira-1'), yer('sa')));
await no('rehber: geçersiz durum', () => setDoc(RM(as('sa'), 'hira'), yer('sa', { durum: 'silindi' })));
await no('rehber: sıra 0', () => setDoc(RM(as('sa'), 'hira'), yer('sa', { sira: 0 })));
await no('rehber: fazladan alan', () => setDoc(RM(as('sa'), 'hira'), yer('sa', { x: 1 })));
await no('rehber: başkası adına', () => setDoc(RM(as('sa'), 'hira'), yer('mg')));
await no('rehber: geçersiz görsel kimliği', () => setDoc(RM(as('sa'), 'hira'), yer('sa', { gorsel_id: '../x' })));
await ok('rehber: herkes okur (anonim)', () => getDoc(RM(anon(), 'hira')));
await ok('rehber: herkes listeler', () => getDocs(collection(anon(), 'rehber_mekanlar')));
await no('rehber: destek silemez', () => deleteDoc(RM(as('ds'), 'uhud')));
await ok('rehber: yönetici siler', () => deleteDoc(RM(as('mg'), 'uhud')));
const RG = (db, id) => doc(db, 'rehber_gorseller', id);
const gorsel = (uid, o = {}) => ({ mekan_id: 'hira', veri: 'A'.repeat(500), en: 1600, boy: 900, ...imza(uid), ...o });
await ok('görsel: yönetici yükler', () => setDoc(RG(as('mg'), 'hira-abc123'), gorsel('mg')));
await no('görsel: değiştirilemez', () => setDoc(RG(as('mg'), 'hira-abc123'), gorsel('mg', { en: 10 })));
await no('görsel: 900 KB üstü', () => setDoc(RG(as('mg'), 'hira-buyuk1'), gorsel('mg', { veri: 'A'.repeat(900001) })));
await no('görsel: destek yükleyemez', () => setDoc(RG(as('ds'), 'hira-ds1234'), gorsel('ds')));
await no('görsel: geçersiz mekan_id', () => setDoc(RG(as('mg'), 'hira-abc999'), gorsel('mg', { mekan_id: 'X' })));
await ok('görsel: herkes okur', () => getDoc(RG(anon(), 'hira-abc123')));
await ok('görsel: yönetici siler', () => deleteDoc(RG(as('mg'), 'hira-abc123')));
const RN = (db, id) => doc(db, 'rehber_notlari', id);
await ok('not: yönetici yazar', () => setDoc(RN(as('mg'), 'hira'), { not: 'Fotoğraf izni alınacak', ...imza('mg') }));
await no('not: 4001 karakter', () => setDoc(RN(as('mg'), 'hira'), { not: 'x'.repeat(4001), ...imza('mg') }));
await ok('not: süper admin okur', () => getDoc(RN(as('sa'), 'hira')));
await no('not: anonim okuyamaz', () => getDoc(RN(anon(), 'hira')));
await no('not: destek okuyamaz', () => getDoc(RN(as('ds'), 'hira')));
await no('not: acente yetkilisi okuyamaz', () => getDoc(RN(as('agA'), 'hira')));

// ---- yapay zekâ ile yer ekle istekleri (rehber_ai_istekleri)
const AI = (db, id) => doc(db, 'rehber_ai_istekleri', id);
const aiIstek = (uid, o = {}) => ({ ad: 'Cebel-i Nur', ipucu: 'Hira mağarasının dağı', durum: 'bekliyor', hata: '', isteyen_uid: uid, isteyen_ad: 'Yönetici', created_at: st(), ...o });
await ok('ai istek: süper admin açar', () => setDoc(AI(as('sa'), 'I1'), aiIstek('sa')));
await no('ai istek: destek personeli açamaz', () => setDoc(AI(as('ds'), 'I2'), aiIstek('ds')));
await no('ai istek: anonim açamaz', () => setDoc(AI(anon(), 'I3'), aiIstek('x')));
await no('ai istek: başkası adına', () => setDoc(AI(as('sa'), 'I4'), aiIstek('baska')));
await no('ai istek: durum tamam yazılamaz', () => setDoc(AI(as('sa'), 'I5'), aiIstek('sa', { durum: 'tamam' })));
await no('ai istek: mekan_id yazılamaz', () => setDoc(AI(as('sa'), 'I6'), aiIstek('sa', { mekan_id: 'x' })));
await no('ai istek: ad 1 harf', () => setDoc(AI(as('sa'), 'I7'), aiIstek('sa', { ad: 'x' })));
await no('ai istek: ipucu 501', () => setDoc(AI(as('sa'), 'I8'), aiIstek('sa', { ipucu: 'x'.repeat(501) })));
await no('ai istek: panel güncelleyemez', () => setDoc(AI(as('sa'), 'I1'), aiIstek('sa', { ad: 'Başka' })));
await ok('ai istek: süper admin okur', () => getDoc(AI(as('sa'), 'I1')));
await no('ai istek: destek okuyamaz', () => getDoc(AI(as('ds'), 'I1')));
await ok('ai istek: süper admin siler', () => deleteDoc(AI(as('sa'), 'I1')));

// ---- destek formu (site doğrudan yazar; 10 sn hız sınırı)
const talep = (o = {}, a = {}) => ({
  tur: 'destek', durum: 'yeni', ad: 'Ali Veli', eposta: 'ali@ornek.com', telefon: '0532 000 00 00', firma: '', sehir: '',
  mesaj: 'Uygulamaya giremiyorum.', alanlar: { adSoyad: 'Ali Veli', eposta: 'ali@ornek.com', mesaj: 'Uygulamaya giremiyorum.', konu: 'Giriş', telefon: '0532 000 00 00', ...a },
  dil: 'tr', okundu: false, atanan_uid: '', atanan_ad: '', son_islem: 'Başvuru web sitesinden alındı', created_at: st(), updated_at: st(), ...o,
});
const gonder = (db, id, veri, sayacla = true) => {
  const b = writeBatch(db);
  if (sayacla) b.set(doc(db, 'site_sayac', 'destek'), { son: st() });
  b.set(doc(db, 'leads', id), veri);
  return b.commit();
};
await admin(async (db) => deleteDoc(doc(db, 'site_sayac', 'destek')));
await no('destek: sayaçsız yazılamaz', () => gonder(anon(), 'D0', talep(), false));
await no('destek: başka tür (acente) yazılamaz', () => gonder(anon(), 'D1', talep({ tur: 'acente' })));
await no('destek: durum yeni değil', () => gonder(anon(), 'D2', talep({ durum: 'olumlu' })));
await no('destek: fazladan alan', () => gonder(anon(), 'D3', talep({ belge: 'x' })));
await no('destek: alanlar içinde fazladan alan', () => gonder(anon(), 'D4', talep({}, { kurum: 'x' })));
await no('destek: alanlar ile üst alan uyuşmuyor', () => gonder(anon(), 'D5', talep({}, { adSoyad: 'Başka' })));
await no('destek: geçersiz e-posta', () => gonder(anon(), 'D6', talep({ eposta: 'yok' }, { eposta: 'yok' })));
await no('destek: mesaj 4001', () => gonder(anon(), 'D7', talep({ mesaj: 'x'.repeat(4001) }, { mesaj: 'x'.repeat(4001) })));
await no('destek: atanmış gibi', () => gonder(anon(), 'D8', talep({ atanan_uid: 'sa' })));
await ok('destek: anonim ziyaretçi talep gönderir', () => gonder(anon(), 'D9', talep()));
await no('destek: 10 sn içinde ikinci talep reddedilir', () => gonder(anon(), 'D10', talep()));
await no('destek: sayaç okunamaz', () => getDoc(doc(anon(), 'site_sayac', 'destek')));
await no('destek: sayaç sahte zamanla yazılamaz', () => setDoc(doc(anon(), 'site_sayac', 'destek'), { son: new Date(0) }));
await no('destek: ziyaretçi talebi okuyamaz', () => getDoc(doc(anon(), 'leads', 'D9')));
await ok('destek: destek personeli okur', () => getDoc(doc(as('ds'), 'leads', 'D9')));
await no('destek: ziyaretçi güncelleyemez', () => setDoc(doc(anon(), 'leads', 'D9'), talep()));

console.log(`\nweb panel kuralları: ${pass} geçti, ${fail} başarısız`);
await env.cleanup();
if (fail) process.exit(1);
