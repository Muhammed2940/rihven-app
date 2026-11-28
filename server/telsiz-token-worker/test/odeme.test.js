import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import {
  accountHash, accountUuid, checkAppleTransaction, checkPlayPurchase, nextEntitlement, purchaseDocId,
} from '../src/odeme_kural.js';
import { handlePurchase } from '../src/odeme.js';

const DAY = 86400000;
const NOW = Date.parse('2026-12-01T00:00:00Z');

// ------------------------------------------------------------------ saf kurallar

test('yeni hak: hak yokken 30 gün', () => {
  assert.deepEqual(nextEntitlement(null, 'umre_paketi_30g', NOW), { ok: true, paket: 'umre', paidUntilMs: NOW + 30 * DAY });
});
test('erken yenileme süreyi üstüne ekler', () => {
  const ex = { paket: 'umre', status: 'active', paidUntilMs: NOW + 10 * DAY };
  assert.equal(nextEntitlement(ex, 'umre_paketi_30g', NOW).paidUntilMs, NOW + 40 * DAY);
});
test('süresi dolmuş hak sıfırdan başlar', () => {
  const ex = { paket: 'aile', status: 'active', paidUntilMs: NOW - DAY };
  assert.deepEqual(nextEntitlement(ex, 'umre_paketi_30g', NOW), { ok: true, paket: 'umre', paidUntilMs: NOW + 30 * DAY });
});
test('Aile varken Umre alınırsa paket Aile kalır, süre eklenir', () => {
  const ex = { paket: 'aile', status: 'active', paidUntilMs: NOW + 5 * DAY };
  assert.deepEqual(nextEntitlement(ex, 'umre_paketi_30g', NOW), { ok: true, paket: 'aile', paidUntilMs: NOW + 35 * DAY });
});
test('Umre varken Aile alınırsa paket Aile olur', () => {
  const ex = { paket: 'umre', status: 'active', paidUntilMs: NOW + 5 * DAY };
  assert.equal(nextEntitlement(ex, 'aile_paketi_30g', NOW).paket, 'aile');
});
test('Full (onay bekleyen ya da onaylı) varken mağaza satın alması reddedilir', () => {
  assert.equal(nextEntitlement({ paket: 'full', status: 'pending_approval', paidUntilMs: NOW + DAY }, 'umre_paketi_30g', NOW).ok, false);
  assert.equal(nextEntitlement({ paket: 'full', status: 'active', paidUntilMs: NOW + DAY }, 'aile_paketi_30g', NOW).ok, false);
});
test('bilinmeyen ürün', () => assert.equal(nextEntitlement(null, 'vip', NOW).ok, false));

test('hesap işaretleri: belirleyici, UUID biçimi, kullanıcıya özgü', async () => {
  assert.equal(await accountHash('u1'), await accountHash('u1'));
  assert.notEqual(await accountHash('u1'), await accountHash('u2'));
  assert.match(await accountHash('u1'), /^[0-9a-f]{64}$/);
  assert.match(await accountUuid('u1'), /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/);
  assert.notEqual(await accountUuid('u1'), await accountUuid('u2'));
});

test('Apple işlem denetimi', () => {
  const ok = { bundleId: 'b', productId: 'p', appAccountToken: 'AAAA' };
  const tx = { bundleId: 'b', productId: 'p', appAccountToken: 'aaaa' };
  assert.equal(checkAppleTransaction(tx, ok), null);
  assert.equal(checkAppleTransaction(null, ok), 'not_found');
  assert.equal(checkAppleTransaction({ ...tx, bundleId: 'x' }, ok), 'bundle');
  assert.equal(checkAppleTransaction({ ...tx, productId: 'x' }, ok), 'product');
  assert.equal(checkAppleTransaction({ ...tx, revocationDate: 1 }, ok), 'revoked');
  assert.equal(checkAppleTransaction({ ...tx, appAccountToken: 'bbbb' }, ok), 'account');
  assert.equal(checkAppleTransaction({ ...tx, appAccountToken: undefined }, ok), 'account');
});

test('Play satın alma denetimi', () => {
  assert.equal(checkPlayPurchase({ purchaseState: 0, obfuscatedExternalAccountId: 'h' }, { accountId: 'h' }), null);
  assert.equal(checkPlayPurchase({ purchaseState: 2, obfuscatedExternalAccountId: 'h' }, { accountId: 'h' }), 'pending');
  assert.equal(checkPlayPurchase({ purchaseState: 1, obfuscatedExternalAccountId: 'h' }, { accountId: 'h' }), 'cancelled');
  assert.equal(checkPlayPurchase({ purchaseState: 0, obfuscatedExternalAccountId: 'x' }, { accountId: 'h' }), 'account');
  assert.equal(checkPlayPurchase(null, { accountId: 'h' }), 'not_found');
});

test('satın alma belge kimliği güvenli', () => {
  assert.equal(purchaseDocId('android', 'GPA.1234-5678'), 'android_GPA.1234-5678');
  assert.equal(purchaseDocId('ios', 'a/b'), 'ios_a_b');
});

// ------------------------------------------------------------------ uç nokta (Apple/Google/Firestore taklit)

const pem = (type) => {
  const { privateKey } = type === 'ec'
    ? generateKeyPairSync('ec', { namedCurve: 'P-256' })
    : generateKeyPairSync('rsa', { modulusLength: 2048 });
  return privateKey.export({ type: 'pkcs8', format: 'pem' });
};
const sa = () => JSON.stringify({ client_email: 'sa@x.iam', private_key: pem('rsa'), private_key_id: 'k1', token_uri: 'https://oauth2.googleapis.com/token' });
const env = {
  FIREBASE_PROJECT_ID: 'p', ANDROID_PACKAGE: 'com.x', IOS_BUNDLE_ID: 'com.x',
  ASC_ISSUER_ID: 'iss', ASC_KEY_ID: 'kid', ASC_PRIVATE_KEY: pem('ec'),
  FIREBASE_SA_JSON: sa(), PLAY_SA_JSON: sa(),
};
const b64url = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const jws = (o) => `${b64url({ alg: 'ES256' })}.${b64url(o)}.sig`;

let store; // Firestore taklidi: yol → { fields, updateTime }
let apple; // transactionId → işlem
let play; // token → satın alma
let commits;
beforeEach(() => {
  store = new Map();
  apple = new Map();
  play = new Map();
  commits = 0;
});

globalThis.fetch = async (url, init = {}) => {
  const u = String(url);
  const res = (status, body) => new Response(typeof body === 'string' ? body : JSON.stringify(body), { status });
  if (u.startsWith('https://oauth2.googleapis.com/token')) return res(200, { access_token: 'gt', expires_in: 3600 });
  const am = u.match(/storekit(-sandbox)?\.itunes\.apple\.com\/inApps\/v1\/transactions\/(.+)$/);
  if (am) {
    if (am[1]) return res(404, {}); // sandbox'a hiç düşmesin diye testte canlıda bulunur
    const tx = apple.get(decodeURIComponent(am[2]));
    return tx ? res(200, { signedTransactionInfo: jws(tx) }) : res(404, {});
  }
  const pm = u.match(/purchases\/products\/([^/]+)\/tokens\/(.+)$/);
  if (pm) {
    const p = play.get(decodeURIComponent(pm[2]));
    return p ? res(200, p) : res(404, {});
  }
  if (u.endsWith(':commit')) {
    const { writes } = JSON.parse(init.body);
    for (const w of writes) {
      const path = w.update.name.split('/documents/')[1];
      const cur = store.get(path);
      const pre = w.currentDocument;
      if (pre?.exists === false && cur) return res(409, 'FAILED_PRECONDITION');
      if (pre?.updateTime && (!cur || cur.updateTime !== pre.updateTime)) return res(400, 'FAILED_PRECONDITION');
    }
    commits++;
    for (const w of writes) {
      const path = w.update.name.split('/documents/')[1];
      store.set(path, { fields: w.update.fields, updateTime: `t${commits}` });
    }
    return res(200, {});
  }
  const gm = u.match(/\/documents\/(.+)$/);
  if (gm && (init.method ?? 'GET') === 'GET') {
    const d = store.get(gm[1]);
    return d ? res(200, d) : res(404, {});
  }
  return res(500, 'beklenmeyen istek ' + u);
};

const call = (body, provider = 'apple.com', uid = 'u1') =>
  handlePurchase(new Request('https://w/purchase', { method: 'POST', body: JSON.stringify(body) }), env,
    { sub: uid, firebase: { sign_in_provider: provider } });

test('iOS: geçerli satın alma hakkı yazar; aynı istek tekrarlanınca süre İKİ KEZ eklenmez', async () => {
  apple.set('100', { transactionId: '100', bundleId: 'com.x', productId: 'umre_paketi_30g', appAccountToken: await accountUuid('u1') });
  const r1 = await call({ platform: 'ios', productId: 'umre_paketi_30g', transactionId: '100' });
  assert.equal(r1.status, 200);
  const j1 = await r1.json();
  assert.equal(j1.paket, 'umre');
  assert.equal(j1.already, false);
  assert.equal(store.get('entitlements/u1').fields.source.stringValue, 'app_store');
  const r2 = await call({ platform: 'ios', productId: 'umre_paketi_30g', transactionId: '100' });
  const j2 = await r2.json();
  assert.equal(j2.already, true);
  assert.equal(j2.paid_until, j1.paid_until);
  assert.equal(commits, 1);
});

test('iOS: başkasının satın alması (appAccountToken farklı) reddedilir', async () => {
  apple.set('200', { transactionId: '200', bundleId: 'com.x', productId: 'umre_paketi_30g', appAccountToken: await accountUuid('baskasi') });
  const r = await call({ platform: 'ios', productId: 'umre_paketi_30g', transactionId: '200' });
  assert.equal(r.status, 403);
  assert.equal(store.size, 0);
});

test('iOS: ürün kimliği uyuşmazsa (ucuz ürünle pahalısını isteme) reddedilir', async () => {
  apple.set('300', { transactionId: '300', bundleId: 'com.x', productId: 'umre_paketi_30g', appAccountToken: await accountUuid('u1') });
  const r = await call({ platform: 'ios', productId: 'aile_paketi_30g', transactionId: '300' });
  assert.equal(r.status, 403);
});

test('iOS: olmayan işlem 404', async () => {
  const r = await call({ platform: 'ios', productId: 'umre_paketi_30g', transactionId: 'yok' });
  assert.equal(r.status, 404);
});

test('Android: geçerli satın alma hakkı yazar; başka hesap aynı satın almayı kullanamaz', async () => {
  play.set('tok1', { purchaseState: 0, orderId: 'GPA.1', obfuscatedExternalAccountId: await accountHash('u1') });
  const r1 = await call({ platform: 'android', productId: 'aile_paketi_30g', purchaseToken: 'tok1' }, 'google.com');
  assert.equal(r1.status, 200);
  assert.equal((await r1.json()).paket, 'aile');
  assert.equal(store.get('entitlements/u1').fields.source.stringValue, 'google_play');
  // Başka kullanıcı aynı belirteci gönderirse hesap işareti tutmaz.
  const r2 = await call({ platform: 'android', productId: 'aile_paketi_30g', purchaseToken: 'tok1' }, 'google.com', 'u2');
  assert.equal(r2.status, 403);
});

test('Android: bekleyen ödeme 202, hak yazılmaz', async () => {
  play.set('tok2', { purchaseState: 2, orderId: 'GPA.2', obfuscatedExternalAccountId: await accountHash('u1') });
  const r = await call({ platform: 'android', productId: 'umre_paketi_30g', purchaseToken: 'tok2' }, 'google.com');
  assert.equal(r.status, 202);
  assert.equal(store.size, 0);
});

test('Full varken mağaza satın alması 409, hak değişmez', async () => {
  store.set('entitlements/u1', { fields: { paket: { stringValue: 'full' }, status: { stringValue: 'pending_approval' } }, updateTime: 't0' });
  apple.set('400', { transactionId: '400', bundleId: 'com.x', productId: 'umre_paketi_30g', appAccountToken: await accountUuid('u1') });
  const r = await call({ platform: 'ios', productId: 'umre_paketi_30g', transactionId: '400' });
  assert.equal(r.status, 409);
  assert.equal(store.get('entitlements/u1').fields.paket.stringValue, 'full');
});

test('acente / şifreli oturum satın alma ucunu kullanamaz', async () => {
  const r = await call({ platform: 'ios', productId: 'umre_paketi_30g', transactionId: '100' }, 'password');
  assert.equal(r.status, 403);
});

test('bilinmeyen ürün ve platform', async () => {
  assert.equal((await call({ platform: 'ios', productId: 'vip', transactionId: '1' })).status, 400);
  assert.equal((await call({ platform: 'web', productId: 'umre_paketi_30g' })).status, 400);
});
