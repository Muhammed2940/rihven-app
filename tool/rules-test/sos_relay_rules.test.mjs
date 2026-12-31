// SOS çevrimdışı aktarım kuralları: RTDB sos_relay (opak paket kutusu) ve sos_pubs (imza açık anahtarı).
// Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { ref, set, get, remove, serverTimestamp } from 'firebase/database';

const env = await initializeTestEnvironment({
  projectId: 'demo-sosrelay',
  database: { rules: readFileSync('../../database.rules.json', 'utf8'), host: '127.0.0.1', port: 9000 },
});
await env.clearDatabase();
// Testteki şifre hesapları gerçekte olduğu gibi kayıtlı (roles/{uid} var).
await env.withSecurityRulesDisabled((ctx) => set(ref(ctx.database(), 'roles'),
  Object.fromEntries(['u1', 'u2', 'u3', 'u4'].map((u) => [u, { role: 'misafir', agencyId: 'A' }]))));

const dbOf = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test`, firebase: { sign_in_provider: 'password' } }).database();
const anonDb = () => env.unauthenticatedContext().database();
const admin = (fn) => env.withSecurityRulesDisabled(async (ctx) => fn(ctx.database()));
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}

const TAG = '0123456789abcdef';
const TAG2 = 'fedcba9876543210';
let n = 0;
const pid = () => (++n).toString(16).padStart(24, '0');
const P = 'A'.repeat(100);
const pkt = (uid, over = {}) => ({ p: P, at: serverTimestamp(), by: uid, ...over });
const seed = (path, val) => admin((db) => set(ref(db, path), val));
const path = (tag, id) => `sos_relay/${tag}/${id}`;

console.log('--- sos_relay yazma');
{
  const id = pid();
  await t('oturumlu paket bırakır', () => assertSucceeds(set(ref(dbOf('u1'), path(TAG, id)), pkt('u1'))));
  await t('üzerine YAZAMAZ (aynı kullanıcı)', () => assertFails(set(ref(dbOf('u1'), path(TAG, id)), pkt('u1'))));
  await t('üzerine YAZAMAZ (başkası)', () => assertFails(set(ref(dbOf('u2'), path(TAG, id)), pkt('u2'))));
}
await t('başkası adına by YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u2'))));
await t('oturumsuz YAZAMAZ', () => assertFails(set(ref(anonDb(), path(TAG, pid())), pkt('u1'))));
await t('rolsüz şifre hesabı YAZAMAZ', () => assertFails(set(ref(dbOf('sahte'), path(TAG, pid())), pkt('sahte'))));
await t('istemci zamanı (at) YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { at: Date.now() - 5000 }))));
await t('eski at YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { at: 1 }))));
await t('59 karakterlik p YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { p: 'A'.repeat(59) }))));
await t('60 karakterlik p yazar', () => assertSucceeds(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { p: 'A'.repeat(60) }))));
await t('400 karakterlik p yazar', () => assertSucceeds(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { p: 'A'.repeat(400) }))));
await t('401 karakterlik p YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { p: 'A'.repeat(401) }))));
await t('p sayı olamaz', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { p: 12345 }))));
await t('eksik alan (p) YAZAMAZ', () => { const d = pkt('u1'); delete d.p; return assertFails(set(ref(dbOf('u1'), path(TAG, pid())), d)); });
await t('eksik alan (by) YAZAMAZ', () => { const d = pkt('u1'); delete d.by; return assertFails(set(ref(dbOf('u1'), path(TAG, pid())), d)); });
await t('fazla alan YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid())), pkt('u1', { x: 1 }))));
await t('büyük harfli tag YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path('0123456789ABCDEF', pid())), pkt('u1'))));
await t('15 karakterli tag YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG.slice(1), pid())), pkt('u1'))));
await t('17 karakterli tag YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG + 'a', pid())), pkt('u1'))));
await t('hex olmayan tag YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path('zzzzzzzzzzzzzzzz', pid())), pkt('u1'))));
await t('23 karakterli pid YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid().slice(1))), pkt('u1'))));
await t('25 karakterli pid YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, pid() + '0')), pkt('u1'))));
await t('hex olmayan pid YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), path(TAG, 'g'.repeat(24))), pkt('u1'))));
await t('tag düzeyine toplu YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), `sos_relay/${TAG}`), { [pid()]: pkt('u1') })));
await t('kök sos_relay düzeyine YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), 'sos_relay'), { [TAG]: { [pid()]: pkt('u1') } })));

console.log('--- sos_relay okuma');
{
  const id = pid();
  await seed(path(TAG2, id), { p: P, at: Date.now(), by: 'u1' });
  await t('oturumlu tag düzeyini okur', () => assertSucceeds(get(ref(dbOf('u2'), `sos_relay/${TAG2}`))));
  await t('oturumlu tek paketi okur', () => assertSucceeds(get(ref(dbOf('u2'), path(TAG2, id)))));
  await t('oturumsuz tag OKUYAMAZ', () => assertFails(get(ref(anonDb(), `sos_relay/${TAG2}`))));
  await t('kök sos_relay OKUYAMAZ (oturumlu)', () => assertFails(get(ref(dbOf('u2'), 'sos_relay'))));
  await t('kök sos_relay OKUYAMAZ (oturumsuz)', () => assertFails(get(ref(anonDb(), 'sos_relay'))));
  await t('geçersiz tag OKUYAMAZ', () => assertFails(get(ref(dbOf('u2'), 'sos_relay/ABC'))));
}

console.log('--- sos_relay silme');
{
  const own = pid(), other = pid(), old = pid(), fresh = pid();
  await seed(path(TAG2, own), { p: P, at: Date.now(), by: 'u1' });
  await seed(path(TAG2, other), { p: P, at: Date.now(), by: 'u1' });
  await seed(path(TAG2, old), { p: P, at: Date.now() - 86400000 - 60000, by: 'u1' });
  await seed(path(TAG2, fresh), { p: P, at: Date.now() - 3600000, by: 'u1' });
  await t('yazan kendi paketini siler', () => assertSucceeds(remove(ref(dbOf('u1'), path(TAG2, own)))));
  await t('başkası taze paketi SİLEMEZ', () => assertFails(remove(ref(dbOf('u2'), path(TAG2, other)))));
  await t('başkası 1 saatlik paketi SİLEMEZ', () => assertFails(remove(ref(dbOf('u2'), path(TAG2, fresh)))));
  await t('oturumsuz taze paketi SİLEMEZ', () => assertFails(remove(ref(anonDb(), path(TAG2, other)))));
  await t('24 saati geçmiş paketi herkes siler', () => assertSucceeds(remove(ref(dbOf('u2'), path(TAG2, old)))));
  await t('oturumsuz eski paketi SİLEMEZ', async () => {
    const o2 = pid();
    await seed(path(TAG2, o2), { p: P, at: Date.now() - 86400000 - 60000, by: 'u1' });
    await assertFails(remove(ref(anonDb(), path(TAG2, o2))));
  });
}

console.log('--- chat_pubs (internetsiz mesaj kimlik anahtarı)');
await t('kendi kimlik anahtarını yazar', () => assertSucceeds(set(ref(dbOf('u1'), 'chat_pubs/u1'), 'Ab-_'.repeat(10) + 'Ab-')));
await t('başkası okur', () => assertSucceeds(get(ref(dbOf('u2'), 'chat_pubs/u1'))));
await t('girişsiz okuyamaz', () => assertFails(get(ref(anonDb(), 'chat_pubs/u1'))));
await t('başkasınınkini yazamaz', () => assertFails(set(ref(dbOf('u2'), 'chat_pubs/u1'), 'B'.repeat(43))));
await t('bozuk anahtar yazılamaz', () => assertFails(set(ref(dbOf('u1'), 'chat_pubs/u1'), 'kısa')));

console.log('--- sos_pubs');
const PUB = 'a'.repeat(43);
await t('kendi açık anahtarını yazar', () => assertSucceeds(set(ref(dbOf('u1'), 'sos_pubs/u1'), PUB)));
await t('base64url karakterleri (-,_) yazar', () => assertSucceeds(set(ref(dbOf('u1'), 'sos_pubs/u1'), 'Ab-_'.repeat(10) + 'Ab-')));
await t('başkası okur', () => assertSucceeds(get(ref(dbOf('u2'), 'sos_pubs/u1'))));
await t('oturumsuz OKUYAMAZ', () => assertFails(get(ref(anonDb(), 'sos_pubs/u1'))));
await t('başkasının anahtarını YAZAMAZ', () => assertFails(set(ref(dbOf('u2'), 'sos_pubs/u1'), PUB)));
await t('başkasının anahtarını SİLEMEZ', () => assertFails(remove(ref(dbOf('u2'), 'sos_pubs/u1'))));
await t('oturumsuz YAZAMAZ', () => assertFails(set(ref(anonDb(), 'sos_pubs/u1'), PUB)));
await t('42 karakter YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), 'sos_pubs/u1'), 'a'.repeat(42))));
await t('44 karakter (dolgulu) YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), 'sos_pubs/u1'), 'a'.repeat(43) + '=')));
await t('sayı YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), 'sos_pubs/u1'), 12345)));
await t('nesne YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), 'sos_pubs/u1'), { k: PUB })));
await t('kendi anahtarını siler', () => assertSucceeds(remove(ref(dbOf('u1'), 'sos_pubs/u1'))));
await t('kök sos_pubs YAZAMAZ', () => assertFails(set(ref(dbOf('u1'), 'sos_pubs'), { u1: PUB })));

console.log(`\nSOS relay: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
