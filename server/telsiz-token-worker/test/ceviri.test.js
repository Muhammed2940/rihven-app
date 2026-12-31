import { test } from 'node:test';
import assert from 'node:assert/strict';
import { gecerli, handleCeviri, izinVar, korunduMu, LIMIT_PER_MINUTE, parcala } from '../src/ceviri.js';

const claims = { firebase: { sign_in_provider: 'google.com' } };
const istek = (body) => new Request('https://w/ceviri', { method: 'POST', body: JSON.stringify(body) });
const cagir = (body, run, uid, c = claims) => handleCeviri(istek(body), { AI: { run } }, { uid, claims: c });
const tr = { q: '⟦T1⟧ nerede başlar?', source: 'tr', target: 'en' };

test('istek doğrulama', () => {
  assert.equal(gecerli(tr), true);
  assert.equal(gecerli({ ...tr, q: 'a'.repeat(3001) }), false);
  assert.equal(gecerli({ ...tr, target: 'tr' }), false);
  assert.equal(gecerli({ ...tr, source: 'fr' }), false);
});

test('yer tutucular ve parçalama', () => {
  assert.equal(korunduMu('⟦T1⟧ ve ⟦T2⟧', '⟦ T2 ⟧ and ⟦T1⟧'), true);
  assert.equal(korunduMu('⟦T1⟧', 'T1'), false);
  assert.equal(korunduMu('⟦T1⟧', '⟦T1⟧ ⟦T1⟧'), false);
  const p = parcala(`${'Bir cümle. '.repeat(100)}\nİkinci satır`);
  assert.ok(p.length > 2);
  assert.ok(p.every((x) => x.metin.length <= 500));
  assert.equal(p.at(-1).metin, 'İkinci satır');
});

test('çeviri, bozuk yer tutucu 422, kota 429, anonim 403', async () => {
  let r = await cagir(tr, async (m, i) => ({ translated_text: `Where ${i.text}` }), 'u1');
  assert.equal(r.status, 200);
  assert.equal((await r.json()).ceviri, 'Where ⟦T1⟧ nerede başlar?');
  r = await cagir(tr, async () => ({ translated_text: 'Where does it start?' }), 'u1');
  assert.equal(r.status, 422);
  r = await cagir(tr, async () => { throw new Error('4006: daily free allocation'); }, 'u1');
  assert.equal(r.status, 429);
  r = await cagir(tr, async () => ({}), 'u1', { firebase: { sign_in_provider: 'anonymous' } });
  assert.equal(r.status, 403);
});

test('kullanıcı başına hız sınırı', () => {
  for (let i = 0; i < LIMIT_PER_MINUTE; i++) assert.equal(izinVar('hiz', 1000), true);
  assert.equal(izinVar('hiz', 1000), false);
  assert.equal(izinVar('baska', 1000), true);
  assert.equal(izinVar('hiz', 62_000), true);
});
