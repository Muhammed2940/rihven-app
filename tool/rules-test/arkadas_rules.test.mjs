// Arkadaş Konum Takibi kuralları: RTDB friend_invites, friend_codes, friend_requests,
// friend_links, friend_keys, friend_fixes, friend_msgs. Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { ref, set, get, remove, update } from 'firebase/database';

const env = await initializeTestEnvironment({
  projectId: 'demo-arkadas',
  database: { rules: readFileSync('../../database.rules.json', 'utf8'), host: '127.0.0.1', port: 9000 },
});
await env.clearDatabase();

const dbOf = (uid, provider = 'google.com') => env.authenticatedContext(uid, {
  email: `${uid}@x.test`, firebase: { sign_in_provider: provider },
}).database();
const anonDb = () => env.unauthenticatedContext().database();
const admin = (fn) => env.withSecurityRulesDisabled(async (ctx) => fn(ctx.database()));

let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}

const SEC = 's'.repeat(24);
const PUB = 'P'.repeat(44);
let n = 0;
const iid = () => `inv${String(++n).padStart(6, '0')}`;
const saat = (h) => Date.now() + h * 3600000;
const invite = (over = {}) => ({ secret: SEC, expires_at: saat(2), created_at: Date.now(), ...over });
const request = (inviteId, over = {}) => ({ invite: inviteId, secret: SEC, name: 'Ali', pub: PUB, created_at: Date.now(), ...over });
const seed = (path, val) => admin((db) => set(ref(db, path), val));
const rootRef = (db) => ref(db);

console.log('--- friend_invites');
{
  const id = iid();
  await t('owner davet oluşturur', () => assertSucceeds(set(ref(dbOf('o1'), `friend_invites/o1/${id}`), invite())));
  await t('owner kendi davetini okur', () => assertSucceeds(get(ref(dbOf('o1'), `friend_invites/o1/${id}`))));
  await t('owner davet listesini okur', () => assertSucceeds(get(ref(dbOf('o1'), 'friend_invites/o1'))));
  await t('başkası daveti OKUYAMAZ', () => assertFails(get(ref(dbOf('x1'), `friend_invites/o1/${id}`))));
  await t('başkası davet listesini OKUYAMAZ', () => assertFails(get(ref(dbOf('x1'), 'friend_invites/o1'))));
  await t('oturumsuz daveti OKUYAMAZ', () => assertFails(get(ref(anonDb(), `friend_invites/o1/${id}`))));
  await t('başkası adına davet OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('x1'), `friend_invites/o1/${iid()}`), invite())));
  await t('oturumsuz davet OLUŞTURAMAZ', () => assertFails(set(ref(anonDb(), `friend_invites/o1/${iid()}`), invite())));
  await t('owner used_by ile OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ used_by: 'o1' }))));
  await t('owner başkası adına used_by ile OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ used_by: 'x1' }))));
  await t('owner kendi davetine used_by YAZAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${id}/used_by`), 'o1')));
  await t('owner var olan davetin üzerine YAZAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${id}`), invite())));
  await t('kısa inviteId OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), 'friend_invites/o1/abc'), invite())));
  await t('geçersiz karakterli inviteId OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), 'friend_invites/o1/abc!defghij'), invite())));
  await t('kısa secret OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ secret: 'kisa' }))));
  await t('65 karakter secret OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ secret: 'a'.repeat(65) }))));
  await t('süresi geçmiş davet OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ expires_at: Date.now() - 1000 }))));
  await t('25 saatlik davet OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ expires_at: saat(25) }))));
  await t('23 saatlik davet oluşturur', () => assertSucceeds(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ expires_at: saat(23) }))));
  await t('expires_at sayı değil OLMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ expires_at: 'yarin' }))));
  await t('gelecekteki created_at OLMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ created_at: Date.now() + 3600000 }))));
  await t('bilinmeyen alan OLMAZ', () => assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), invite({ extra: 1 }))));
  await t('eksik alan (secret) OLMAZ', () => { const d = invite(); delete d.secret; return assertFails(set(ref(dbOf('o1'), `friend_invites/o1/${iid()}`), d)); });
  await t('başkası daveti SİLEMEZ', () => assertFails(remove(ref(dbOf('x1'), `friend_invites/o1/${id}`))));
  await t('owner daveti siler', () => assertSucceeds(remove(ref(dbOf('o1'), `friend_invites/o1/${id}`))));
}

console.log('--- Davet akışı (friend_requests + used_by çok-yollu güncelleme)');
const claim = (db, owner, requester, id, req) => update(rootRef(db), {
  [`friend_requests/${owner}/${requester}`]: req,
  [`friend_invites/${owner}/${id}/used_by`]: requester,
});
{
  const id = iid();
  await seed(`friend_invites/o2/${id}`, invite());
  await t('doğru secret + used_by birlikte KABUL', () => assertSucceeds(claim(dbOf('r2'), 'o2', 'r2', id, request(id))));
  await t('owner isteği okur', () => assertSucceeds(get(ref(dbOf('o2'), 'friend_requests/o2/r2'))));
  await t('owner istek listesini okur', () => assertSucceeds(get(ref(dbOf('o2'), 'friend_requests/o2'))));
  await t('requester kendi isteğini okur', () => assertSucceeds(get(ref(dbOf('r2'), 'friend_requests/o2/r2'))));
  await t('requester istek listesini OKUYAMAZ', () => assertFails(get(ref(dbOf('r2'), 'friend_requests/o2'))));
  await t('başkası isteği OKUYAMAZ', () => assertFails(get(ref(dbOf('x1'), 'friend_requests/o2/r2'))));
  await t('oturumsuz isteği OKUYAMAZ', () => assertFails(get(ref(anonDb(), 'friend_requests/o2/r2'))));
  await t('requester used_by sonrası daveti OKUYAMAZ', () => assertFails(get(ref(dbOf('r2'), `friend_invites/o2/${id}`))));

  const id2 = iid();
  await seed(`friend_invites/o2/${id2}`, invite());
  await t('ikinci kullanım (used_by dolu) REDDEDİLİR', async () => {
    await seed(`friend_invites/o2/${id2}/used_by`, 'r2');
    await assertFails(claim(dbOf('r3'), 'o2', 'r3', id2, request(id2)));
  });
  await t('ikinci kullanım yalnız used_by ile REDDEDİLİR', () => assertFails(set(ref(dbOf('r3'), `friend_invites/o2/${id2}/used_by`), 'r3')));

  const id3 = iid();
  await seed(`friend_invites/o2/${id3}`, invite());
  await t('yanlış secret REDDEDİLİR', () => assertFails(claim(dbOf('r4'), 'o2', 'r4', id3, request(id3, { secret: 'y'.repeat(24) }))));
  await t('used_by olmadan istek REDDEDİLİR', () => assertFails(set(ref(dbOf('r4'), 'friend_requests/o2/r4'), request(id3))));
  await t('requester yerine başkasının used_by değeri REDDEDİLİR', () => assertFails(update(rootRef(dbOf('r4')), {
    'friend_requests/o2/r4': request(id3), [`friend_invites/o2/${id3}/used_by`]: 'baskasi' })));
  await t('istek olmadan yalnız used_by REDDEDİLİR', () => assertFails(set(ref(dbOf('r4'), `friend_invites/o2/${id3}/used_by`), 'r4')));
  await t('başkası adına istek REDDEDİLİR', () => assertFails(claim(dbOf('r4'), 'o2', 'r5', id3, request(id3))));
  await t('olmayan davet REDDEDİLİR', () => assertFails(claim(dbOf('r4'), 'o2', 'r4', 'yok000000', request('yok000000'))));
  await t('oturumsuz istek REDDEDİLİR', () => assertFails(set(ref(anonDb(), 'friend_requests/o2/r4'), request(id3))));
  await t('geçersiz pub (kısa) REDDEDİLİR', () => assertFails(claim(dbOf('r4'), 'o2', 'r4', id3, request(id3, { pub: 'kisa' }))));
  await t('boş isim REDDEDİLİR', () => assertFails(claim(dbOf('r4'), 'o2', 'r4', id3, request(id3, { name: '' }))));
  await t('bilinmeyen alan REDDEDİLİR', () => assertFails(claim(dbOf('r4'), 'o2', 'r4', id3, request(id3, { x: 1 }))));
  await t('doğru istek (r4) KABUL', () => assertSucceeds(claim(dbOf('r4'), 'o2', 'r4', id3, request(id3))));

  const id4 = iid();
  await seed(`friend_invites/o2/${id4}`, invite({ expires_at: Date.now() - 1000 }));
  await t('süresi dolmuş davet REDDEDİLİR', () => assertFails(claim(dbOf('r6'), 'o2', 'r6', id4, request(id4))));

  const id5 = iid();
  await seed(`friend_invites/o5/${id5}`, invite());
  await t('kendine istek REDDEDİLİR', () => assertFails(claim(dbOf('o5'), 'o5', 'o5', id5, request(id5))));

  await t('requester isteği siler', () => assertSucceeds(remove(ref(dbOf('r4'), 'friend_requests/o2/r4'))));
  await t('owner isteği siler', () => assertSucceeds(remove(ref(dbOf('o2'), 'friend_requests/o2/r2'))));
  await t('başkası isteği SİLEMEZ', async () => {
    await seed('friend_requests/o2/r9', request('x'.repeat(8)));
    await assertFails(remove(ref(dbOf('x1'), 'friend_requests/o2/r9')));
  });
  await t('var olan isteğin üzerine YAZILAMAZ', () => assertFails(set(ref(dbOf('r9'), 'friend_requests/o2/r9'), request(id3))));
}

console.log('--- friend_codes');
const CODE = 'ABCD2345';
const codeVal = (uid, over = {}) => ({ owner: uid, invite: 'inv000001', expires_at: saat(2), name: 'Ali', pub: PUB, secret: SEC, ...over });
{
  await t('kod oluşturur', () => assertSucceeds(set(ref(dbOf('c1'), `friend_codes/${CODE}`), codeVal('c1'))));
  await t('başka oturumlu kullanıcı koddan okur', () => assertSucceeds(get(ref(dbOf('c2'), `friend_codes/${CODE}`))));
  await t('oturumsuz koddan OKUYAMAZ', () => assertFails(get(ref(anonDb(), `friend_codes/${CODE}`))));
  await t('friend_codes LİSTELENEMEZ', () => assertFails(get(ref(dbOf('c2'), 'friend_codes'))));
  await t('sahibi bile friend_codes LİSTELEYEMEZ', () => assertFails(get(ref(dbOf('c1'), 'friend_codes'))));
  await t('başkası üzerine YAZAMAZ (sahiplik çalma)', () => assertFails(set(ref(dbOf('c2'), `friend_codes/${CODE}`), codeVal('c2'))));
  await t('sahibi bile üzerine YAZAMAZ (güncelleme yok)', () => assertFails(set(ref(dbOf('c1'), `friend_codes/${CODE}`), codeVal('c1', { name: 'Yeni' }))));
  await t('başkası adına owner ile OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c2'), 'friend_codes/WXYZ2345'), codeVal('c1'))));
  await t('oturumsuz OLUŞTURAMAZ', () => assertFails(set(ref(anonDb(), 'friend_codes/WXYZ2345'), codeVal('c1'))));
  await t('geçersiz kod (7 hane) OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/ABCD234'), codeVal('c1'))));
  await t('geçersiz kod (9 hane) OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/ABCD23456'), codeVal('c1'))));
  await t('geçersiz kod (O harfi) OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/ABCDO345'), codeVal('c1'))));
  await t('geçersiz kod (0 rakamı) OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/ABCD0345'), codeVal('c1'))));
  await t('geçersiz kod (küçük harf) OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/abcd2345'), codeVal('c1'))));
  await t('25 saatlik kod OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { expires_at: saat(25) }))));
  await t('süresi geçmiş kod OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { expires_at: Date.now() - 1 }))));
  await t('61 karakter isim OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { name: 'a'.repeat(61) }))));
  await t('65 karakter pub OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { pub: 'a'.repeat(65) }))));
  await t('bilinmeyen alan OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { x: 1 }))));
  await t('secret olmadan OLUŞTURAMAZ', () => { const d = codeVal('c1'); delete d.secret; return assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), d)); });
  await t('15 karakter secret OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { secret: 's'.repeat(15) }))));
  await t('65 karakter secret OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { secret: 's'.repeat(65) }))));
  await t('secret sayı OLUŞTURAMAZ', () => assertFails(set(ref(dbOf('c1'), 'friend_codes/KLMN2345'), codeVal('c1', { secret: 1234567890123456 }))));
  await t('başkası SİLEMEZ', () => assertFails(remove(ref(dbOf('c2'), `friend_codes/${CODE}`))));
  await t('oturumsuz SİLEMEZ', () => assertFails(remove(ref(anonDb(), `friend_codes/${CODE}`))));
  await t('sahibi siler', () => assertSucceeds(remove(ref(dbOf('c1'), `friend_codes/${CODE}`))));
}

console.log('--- friend_links');
{
  await t('owner link ekler', () => assertSucceeds(set(ref(dbOf('l1'), 'friend_links/l1/l2'), true)));
  await t('owner link listesini okur', () => assertSucceeds(get(ref(dbOf('l1'), 'friend_links/l1'))));
  await t('friend kendi girdisini okur', () => assertSucceeds(get(ref(dbOf('l2'), 'friend_links/l1/l2'))));
  await t('friend listeyi OKUYAMAZ', () => assertFails(get(ref(dbOf('l2'), 'friend_links/l1'))));
  await t('üçüncü kişi OKUYAMAZ', () => assertFails(get(ref(dbOf('x1'), 'friend_links/l1/l2'))));
  await t('oturumsuz OKUYAMAZ', () => assertFails(get(ref(anonDb(), 'friend_links/l1/l2'))));
  await t('friend kendini EKLEYEMEZ', () => assertFails(set(ref(dbOf('l3'), 'friend_links/l1/l3'), true)));
  await t('üçüncü kişi EKLEYEMEZ', () => assertFails(set(ref(dbOf('x1'), 'friend_links/l1/x1'), true)));
  await t('oturumsuz EKLEYEMEZ', () => assertFails(set(ref(anonDb(), 'friend_links/l1/l9'), true)));
  await t('true dışında değer OLMAZ', () => assertFails(set(ref(dbOf('l1'), 'friend_links/l1/l4'), 'evet')));
  await t('false değeri OLMAZ', () => assertFails(set(ref(dbOf('l1'), 'friend_links/l1/l4'), false)));
  await t('üçüncü kişi SİLEMEZ', () => assertFails(remove(ref(dbOf('x1'), 'friend_links/l1/l2'))));
  await t('friend kendini siler', () => assertSucceeds(remove(ref(dbOf('l2'), 'friend_links/l1/l2'))));
  await t('owner siler', async () => {
    await seed('friend_links/l1/l5', true);
    await assertSucceeds(remove(ref(dbOf('l1'), 'friend_links/l1/l5')));
  });
}

console.log('--- friend_keys');
const keyVal = (over = {}) => ({ p: 'k'.repeat(120), updated_at: Date.now(), ...over });
{
  await t('link yokken anahtar REDDEDİLİR', () => assertFails(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal())));
  await t('karşı tarafın kaydı yokken link+key REDDEDİLİR', () => assertFails(update(rootRef(dbOf('s1')), {
    'friend_links/s1/r1': true, 'friend_keys/r1/s1': keyVal() })));
  await seed('friend_links/s1/r1', true);
  await seed('friend_keys/r1/s1', keyVal());
  await t('tek yönlü linkle var olan anahtar GÜNCELLENEMEZ (rıza yok)', () => assertFails(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal({ p: 'z'.repeat(100) }))));
  await seed('friend_links/r1/s1', true);
  await t('karşılıklı link varken anahtar güncellenir', () => assertSucceeds(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal({ p: 'z'.repeat(100) }))));
  await t('recipient listeyi okur', () => assertSucceeds(get(ref(dbOf('r1'), 'friend_keys/r1'))));
  await t('recipient tek girdiyi okur', () => assertSucceeds(get(ref(dbOf('r1'), 'friend_keys/r1/s1'))));
  await t('sender kendi girdisini okur', () => assertSucceeds(get(ref(dbOf('s1'), 'friend_keys/r1/s1'))));
  await t('sender listeyi OKUYAMAZ', () => assertFails(get(ref(dbOf('s1'), 'friend_keys/r1'))));
  await t('üçüncü kişi OKUYAMAZ', () => assertFails(get(ref(dbOf('x1'), 'friend_keys/r1/s1'))));
  await t('oturumsuz OKUYAMAZ', () => assertFails(get(ref(anonDb(), 'friend_keys/r1/s1'))));
  await t('üçüncü kişi sender adına YAZAMAZ', () => assertFails(set(ref(dbOf('x1'), 'friend_keys/r1/s1'), keyVal())));
  await t('recipient sender adına YAZAMAZ', () => assertFails(set(ref(dbOf('r1'), 'friend_keys/r1/s1'), keyVal())));
  await t('701 karakter blob REDDEDİLİR', () => assertFails(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal({ p: 'a'.repeat(701) }))));
  await t('700 karakter blob KABUL', () => assertSucceeds(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal({ p: 'a'.repeat(700) }))));
  await t('boş blob REDDEDİLİR', () => assertFails(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal({ p: '' }))));
  await t('gelecekteki updated_at REDDEDİLİR', () => assertFails(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal({ updated_at: Date.now() + 3600000 }))));
  await t('bilinmeyen alan REDDEDİLİR', () => assertFails(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal({ x: 1 }))));
  await t('üçüncü kişi SİLEMEZ', () => assertFails(remove(ref(dbOf('x1'), 'friend_keys/r1/s1'))));
  await t('recipient siler', () => assertSucceeds(remove(ref(dbOf('r1'), 'friend_keys/r1/s1'))));
  await t('sender siler', async () => {
    await seed('friend_keys/r1/s1', keyVal());
    await assertSucceeds(remove(ref(dbOf('s1'), 'friend_keys/r1/s1')));
  });
  await t('link silinince sender anahtar YAZAMAZ', async () => {
    await remove(ref(dbOf('s1'), 'friend_links/s1/r1'));
    await assertFails(set(ref(dbOf('s1'), 'friend_keys/r1/s1'), keyVal()));
  });
}

console.log('--- friend_fixes');
const fixVal = (over = {}) => ({ p: 'f'.repeat(100), t: Date.now(), ...over });
{
  await t('sahibi kendi konumunu yazar', () => assertSucceeds(set(ref(dbOf('u1'), 'friend_fixes/u1'), fixVal())));
  await t('sahibi okur', () => assertSucceeds(get(ref(dbOf('u1'), 'friend_fixes/u1'))));
  await seed('friend_links/u1/u2', true);
  await t('arkadaş (link var) okur', () => assertSucceeds(get(ref(dbOf('u2'), 'friend_fixes/u1'))));
  await t('arkadaş olmayan OKUYAMAZ', () => assertFails(get(ref(dbOf('u3'), 'friend_fixes/u1'))));
  await t('oturumsuz OKUYAMAZ', () => assertFails(get(ref(anonDb(), 'friend_fixes/u1'))));
  await t('friend_fixes listesi OKUNAMAZ', () => assertFails(get(ref(dbOf('u2'), 'friend_fixes'))));
  await t('arkadaş YAZAMAZ', () => assertFails(set(ref(dbOf('u2'), 'friend_fixes/u1'), fixVal())));
  await t('oturumsuz YAZAMAZ', () => assertFails(set(ref(anonDb(), 'friend_fixes/u1'), fixVal())));
  await t('401 karakter blob REDDEDİLİR', () => assertFails(set(ref(dbOf('u1'), 'friend_fixes/u1'), fixVal({ p: 'a'.repeat(401) }))));
  await t('400 karakter blob KABUL', () => assertSucceeds(set(ref(dbOf('u1'), 'friend_fixes/u1'), fixVal({ p: 'a'.repeat(400) }))));
  await t('boş blob REDDEDİLİR', () => assertFails(set(ref(dbOf('u1'), 'friend_fixes/u1'), fixVal({ p: '' }))));
  await t('gelecekteki t REDDEDİLİR', () => assertFails(set(ref(dbOf('u1'), 'friend_fixes/u1'), fixVal({ t: Date.now() + 3600000 }))));
  await t('bilinmeyen alan REDDEDİLİR', () => assertFails(set(ref(dbOf('u1'), 'friend_fixes/u1'), fixVal({ lat: 21 }))));
  await t('link silinince eski arkadaş OKUYAMAZ', async () => {
    await remove(ref(dbOf('u1'), 'friend_links/u1/u2'));
    await assertFails(get(ref(dbOf('u2'), 'friend_fixes/u1')));
  });
  await t('arkadaş SİLEMEZ', () => assertFails(remove(ref(dbOf('u2'), 'friend_fixes/u1'))));
  await t('sahibi siler', () => assertSucceeds(remove(ref(dbOf('u1'), 'friend_fixes/u1'))));
}

console.log('--- friend_msgs');
const msgVal = (from, over = {}) => ({ from, p: 'm'.repeat(200), t: Date.now(), ...over });
{
  const m1 = 'msg00000001';
  await t('link yokken mesaj REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), `friend_msgs/m2/${m1}`), msgVal('m1'))));
  await seed('friend_links/m1/m2', true);
  await t('tek yönlü link ile mesaj REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), `friend_msgs/m2/${m1}`), msgVal('m1'))));
  await seed('friend_links/m2/m1', true);
  await t('karşılıklı link varken mesaj KABUL', () => assertSucceeds(set(ref(dbOf('m1'), `friend_msgs/m2/${m1}`), msgVal('m1'))));
  await t('üzerine yazma REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), `friend_msgs/m2/${m1}`), msgVal('m1', { p: 'baska' }))));
  await t('alıcı mesaj listesini okur', () => assertSucceeds(get(ref(dbOf('m2'), 'friend_msgs/m2'))));
  await t('alıcı mesajı okur', () => assertSucceeds(get(ref(dbOf('m2'), `friend_msgs/m2/${m1}`))));
  await t('gönderen alıcının kutusunu OKUYAMAZ', () => assertFails(get(ref(dbOf('m1'), 'friend_msgs/m2'))));
  await t('üçüncü kişi OKUYAMAZ', () => assertFails(get(ref(dbOf('x1'), `friend_msgs/m2/${m1}`))));
  await t('oturumsuz OKUYAMAZ', () => assertFails(get(ref(anonDb(), 'friend_msgs/m2'))));
  await t('başkası adına (from) mesaj REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), 'friend_msgs/m2/msg00000002'), msgVal('x1'))));
  await t('ters yönde (link yok) mesaj REDDEDİLİR', () => assertFails(set(ref(dbOf('x2'), 'friend_msgs/m1/msg00000003'), msgVal('x2'))));
  await t('oturumsuz mesaj REDDEDİLİR', () => assertFails(set(ref(anonDb(), 'friend_msgs/m2/msg00000004'), msgVal('m1'))));
  await t('geçersiz msgId (kısa) REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), 'friend_msgs/m2/kisa'), msgVal('m1'))));
  await t('1401 karakter blob REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), 'friend_msgs/m2/msg00000005'), msgVal('m1', { p: 'a'.repeat(1401) }))));
  await t('1400 karakter blob KABUL', () => assertSucceeds(set(ref(dbOf('m1'), 'friend_msgs/m2/msg00000006'), msgVal('m1', { p: 'a'.repeat(1400) }))));
  await t('boş blob REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), 'friend_msgs/m2/msg00000007'), msgVal('m1', { p: '' }))));
  await t('gelecekteki t REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), 'friend_msgs/m2/msg00000008'), msgVal('m1', { t: Date.now() + 3600000 }))));
  await t('bilinmeyen alan REDDEDİLİR', () => assertFails(set(ref(dbOf('m1'), 'friend_msgs/m2/msg00000009'), msgVal('m1', { x: 1 }))));
  await t('üçüncü kişi SİLEMEZ', () => assertFails(remove(ref(dbOf('x1'), `friend_msgs/m2/${m1}`))));
  await t('alıcı siler', () => assertSucceeds(remove(ref(dbOf('m2'), `friend_msgs/m2/${m1}`))));
  await t('gönderen kendi mesajını siler', () => assertSucceeds(remove(ref(dbOf('m1'), 'friend_msgs/m2/msg00000006'))));
}


console.log('--- Kodla ekleme akışı (uçtan uca, çok-yollu güncellemeler)');
{
  const id = iid();
  const CODE2 = 'FLWX2345';
  const publish = (db, owner, inv, code) => update(rootRef(db), {
    [`friend_invites/${owner}/${inv}`]: invite(),
    [`friend_codes/${code}`]: codeVal(owner, { invite: inv, secret: SEC }),
  });
  const sendRequest = (db, me, owner, inv) => update(rootRef(db), {
    [`friend_invites/${owner}/${inv}/used_by`]: me,
    [`friend_requests/${owner}/${me}`]: request(inv),
    [`friend_links/${me}/${owner}`]: true,
    [`friend_keys/${owner}/${me}`]: keyVal(),
  });
  await t('publishInvite: davet + kod (secret ile) birlikte KABUL', () => assertSucceeds(publish(dbOf('fo'), 'fo', id, CODE2)));
  await t('kodu başkası okur (secret dahil)', async () => {
    const s = await get(ref(dbOf('fm'), `friend_codes/${CODE2}`));
    if (s.val().secret !== SEC) throw new Error('secret okunamadı');
  });
  await t('başkası adına publishInvite REDDEDİLİR', () => assertFails(publish(dbOf('fx'), 'fo', iid(), 'FLWX2346')));
  await t('sendRequest: used_by + istek + link + key birlikte KABUL', () => assertSucceeds(sendRequest(dbOf('fm'), 'fm', 'fo', id)));
  await t('owner anahtarı okur', () => assertSucceeds(get(ref(dbOf('fo'), 'friend_keys/fo/fm'))));
  await t('bekleyen istekle istek sahibi owner\'a mesaj yazar', () => assertSucceeds(set(ref(dbOf('fm'), 'friend_msgs/fo/flowmsg001'), msgVal('fm'))));
  await t('owner henüz eklemeden istek sahibine mesaj YAZAMAZ', () => assertFails(set(ref(dbOf('fo'), 'friend_msgs/fm/flowmsg002'), msgVal('fo'))));
  await t('kabul: link + key yazılır, istek silinir (tek güncelleme)', () => assertSucceeds(update(rootRef(dbOf('fo')), {
    'friend_links/fo/fm': true, 'friend_keys/fm/fo': keyVal(), 'friend_requests/fo/fm': null })));
  await t('kabul sonrası iki yönlü mesaj (owner → istek sahibi)', () => assertSucceeds(set(ref(dbOf('fo'), 'friend_msgs/fm/flowmsg003'), msgVal('fo'))));
  await t('anahtar yenileme (istek sahibi)', () => assertSucceeds(set(ref(dbOf('fm'), 'friend_keys/fo/fm'), keyVal({ p: 'n'.repeat(130) }))));
  await t('anahtar yenileme (owner)', () => assertSucceeds(set(ref(dbOf('fo'), 'friend_keys/fm/fo'), keyVal({ p: 'n'.repeat(130) }))));
  await t('friend_codes: secret olmadan REDDEDİLİR', () => { const d = codeVal('fo2'); delete d.secret; return assertFails(set(ref(dbOf('fo2'), 'friend_codes/FLWX2347'), d)); });
}

console.log('--- friend_keys rızası ve çevrimdışı ilk anahtar');
{
  await t('(d) çevrimdışı: A yalnız kendi linkini yazar', () => assertSucceeds(set(ref(dbOf('oa'), 'friend_links/oa/ob'), true)));
  await t('(d) B kaydı yokken A anahtar YAZAMAZ', () => assertFails(set(ref(dbOf('oa'), 'friend_keys/ob/oa'), keyVal())));
  await t('(d) B karşılıklı link+key yazar', () => assertSucceeds(update(rootRef(dbOf('ob')), {
    'friend_links/ob/oa': true, 'friend_keys/oa/ob': keyVal() })));
  await t('(d) B kabulünden sonra A anahtarı yazar', () => assertSucceeds(set(ref(dbOf('oa'), 'friend_keys/ob/oa'), keyVal({ p: 'q'.repeat(100) }))));
  await t('rızasız spam: ilk anahtar da REDDEDİLİR', () => assertFails(
    update(rootRef(dbOf('sp')), { 'friend_links/sp/vic': true, 'friend_keys/vic/sp': keyVal() })));
  await t('alıcının göndericiye isteği varsa anahtar yenilenir', async () => {
    await seed('friend_keys/kq/kp', keyVal());
    await seed('friend_links/kp/kq', true);
    await seed('friend_requests/kp/kq', request('invkq00001'));
    await assertSucceeds(set(ref(dbOf('kp'), 'friend_keys/kq/kp'), keyVal({ p: 'e'.repeat(100) })));
  });
}

console.log('--- friend_msgs rızası ve ayrılma bildirimi');
{
  await seed('friend_links/ma/mb', true);
  await t('tek yönlü link: normal mesaj REDDEDİLİR', () => assertFails(set(ref(dbOf('ma'), 'friend_msgs/mb/msgrz00001'), msgVal('ma'))));
  await t('tek yönlü link: u=true ayrılma bildirimi de REDDEDİLİR', () => assertFails(set(ref(dbOf('ma'), 'friend_msgs/mb/msgrz00002'), msgVal('ma', { u: true }))));
  await t('u=false ile tek yönlü REDDEDİLİR', () => assertFails(set(ref(dbOf('ma'), 'friend_msgs/mb/msgrz00003'), msgVal('ma', { u: false }))));
  await t('u boolean değilse REDDEDİLİR', () => assertFails(set(ref(dbOf('ma'), 'friend_msgs/mb/msgrz00004'), msgVal('ma', { u: 'evet' }))));
  await t('link hiç yokken u=true bile REDDEDİLİR', () => assertFails(set(ref(dbOf('mz'), 'friend_msgs/mb/msgrz00005'), msgVal('mz', { u: true }))));
  await seed('friend_links/mb/ma', true);
  await t('karşılıklı link: normal mesaj KABUL', () => assertSucceeds(set(ref(dbOf('ma'), 'friend_msgs/mb/msgrz00006'), msgVal('ma'))));
}

console.log('--- kendi kendine açılmış e-posta hesabı (rolü yok)');
{
  await seed('roles/kayitli', { role: 'misafir', agencyId: 'A' });
  const sahte = () => dbOf('sahte', 'password');
  const b43 = 'A'.repeat(43);
  await t('rolsüz şifre hesabı friend_links YAZAMAZ', () => assertFails(set(ref(sahte(), 'friend_links/sahte/x'), true)));
  await t('rolsüz şifre hesabı davet açamaz', () => assertFails(set(ref(sahte(), `friend_invites/sahte/${iid()}`), invite())));
  await t('rolsüz şifre hesabı friend_fixes YAZAMAZ', () => assertFails(set(ref(sahte(), 'friend_fixes/sahte'), fixVal())));
  await t('rolsüz şifre hesabı sos_pubs YAZAMAZ', () => assertFails(set(ref(sahte(), 'sos_pubs/sahte'), b43)));
  await t('rolsüz şifre hesabı chat_pubs YAZAMAZ', () => assertFails(set(ref(sahte(), 'chat_pubs/sahte'), b43)));
  await t('anonim hesap chat_pubs YAZAMAZ', () => assertFails(set(ref(dbOf('anon1', 'anonymous'), 'chat_pubs/anon1'), b43)));
  await t('acente hesabı (rolü var) sos_pubs yazar', () => assertSucceeds(set(ref(dbOf('kayitli', 'password'), 'sos_pubs/kayitli'), b43)));
  await t('acente hesabı friend_links yazar', () => assertSucceeds(set(ref(dbOf('kayitli', 'password'), 'friend_links/kayitli/x'), true)));
  await t('Google hesabı chat_pubs yazar', () => assertSucceeds(set(ref(dbOf('gg'), 'chat_pubs/gg'), b43)));
}

console.log('--- Genel');
await t('bilinmeyen üst düzey düğüm YAZILAMAZ', () => assertFails(set(ref(dbOf('u1'), 'friend_unknown/u1'), true)));
await t('mevcut tracking_public kuralı bozulmadı (listelenemez)', () => assertFails(get(ref(dbOf('u1'), 'tracking_public'))));
await t('mevcut roles kuralı bozulmadı (rolsüz yazamaz)', () => assertFails(set(ref(dbOf('u1', 'password'), 'roles/u9'), { role: 'misafir' })));

console.log(`\nArkadaş Takibi: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
