import { test } from 'node:test';
import assert from 'node:assert/strict';
import { exportJWK, generateKeyPair, SignJWT } from 'jose';
import worker from '../src/index.js';
import { kimlikDogrula, TASINAN } from '../src/kimlik.js';

const { publicKey, privateKey } = await generateKeyPair('ES256');
const jwk = { ...(await exportJWK(publicKey)), kid: 'k1', alg: 'ES256', use: 'sig' };
const JWKS_METIN = JSON.stringify({ keys: [jwk] });

const apiJetonu = (ek = {}) => new SignJWT({ amr: 'pin', ...ek })
  .setProtectedHeader({ alg: 'ES256', typ: 'JWT', kid: 'k1' })
  .setIssuer(ek.iss ?? 'umre-api')
  .setAudience(ek.aud ?? 'rihven-app')
  .setSubject('u-api-1')
  .setIssuedAt()
  .setExpirationTime('15m')
  .sign(privateKey);

// Firebase JWKS'e hiç gidilmemeli (ağ yok): çağrılırsa test düşer.
const firebaseJwks = async () => {
  throw new Error('firebase jwks çağrılmamalı');
};

test('umre-api jetonu UMRE_API_JWKS ile doğrulanır', async () => {
  const k = await kimlikDogrula(await apiJetonu(), { UMRE_API_JWKS: JWKS_METIN }, firebaseJwks);
  assert.deepEqual([k?.uid, k?.kaynak], ['u-api-1', 'api']);
});

test('yanlış aud/iss ya da JWKS yoksa reddedilir', async () => {
  assert.equal(await kimlikDogrula(await apiJetonu({ aud: 'baska' }), { UMRE_API_JWKS: JWKS_METIN }, firebaseJwks), null);
  assert.equal(await kimlikDogrula(await apiJetonu({ iss: 'baska' }), { UMRE_API_JWKS: JWKS_METIN }, firebaseJwks), null);
  assert.equal(await kimlikDogrula(await apiJetonu(), { UMRE_API_JWKS: '' }, firebaseJwks), null);
  assert.equal(await kimlikDogrula('bozuk', { UMRE_API_JWKS: JWKS_METIN }, firebaseJwks), null);
});

test("ARKA_UC 'api' iken Firebase (RS256) jetonu denenmeden reddedilir", async () => {
  const sahte = `${Buffer.from(JSON.stringify({ alg: 'RS256', kid: 'x' })).toString('base64url')}.e30.imza`;
  assert.equal(await kimlikDogrula(sahte, { ARKA_UC: 'api', UMRE_API_JWKS: JWKS_METIN }, firebaseJwks), null);
});

const istek = (yol, govde, jeton) => new Request(`https://w${yol}`, {
  method: 'POST',
  headers: { 'content-type': 'application/json', ...(jeton ? { authorization: `Bearer ${jeton}` } : {}) },
  body: JSON.stringify(govde ?? {}),
});

test("ARKA_UC 'api': Firebase'e dokunan uçlar 410 moved (jetonsuz da)", async () => {
  for (const yol of Object.keys(TASINAN)) {
    const r = await worker.fetch(istek(yol), { ARKA_UC: 'api' });
    assert.equal(r.status, 410, yol);
    assert.deepEqual(await r.json(), { error: 'moved', to: TASINAN[yol] });
  }
});

test("ARKA_UC 'api': /ceviri umre-api jetonuyla çalışır, jetonsuz 401", async () => {
  const env = { ARKA_UC: 'api', UMRE_API_JWKS: JWKS_METIN, AI: { run: async (m, i) => ({ translated_text: `EN ${i.text}` }) } };
  let r = await worker.fetch(istek('/ceviri', { q: 'Merhaba', source: 'tr', target: 'en' }, await apiJetonu()), env);
  assert.equal(r.status, 200);
  assert.equal((await r.json()).ceviri, 'EN Merhaba');
  r = await worker.fetch(istek('/ceviri', { q: 'Merhaba', source: 'tr', target: 'en' }), env);
  assert.equal(r.status, 401);
});

test("ARKA_UC 'firebase': umre-api jetonu Firestore kullanan uca (/token) giremez", async () => {
  const r = await worker.fetch(istek('/token', { room: 'telsiz_a_all' }, await apiJetonu()), { UMRE_API_JWKS: JWKS_METIN, FIREBASE_PROJECT_ID: 'p' });
  assert.equal(r.status, 401);
});
