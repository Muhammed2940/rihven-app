import test from 'node:test';
import assert from 'node:assert/strict';
import { buildGenelMessage, checkGenel, flatDoc, validId, MAX_AGE_MS } from '../src/push.js';

const now = Date.parse('2026-12-30T18:00:00Z');
const doc = { title: 'Yeni güncelleme', message: 'Metin', tur: 'guncelleme', created_by: 'u1', created_at: '2026-12-30T17:58:00Z' };

test('yazar ve taze kayıt gönderilir', () => assert.deepEqual(checkGenel(doc, 'u1', now), { ok: true }));
test('başkasının kaydı gönderilmez', () => assert.equal(checkGenel(doc, 'u2', now).reason, 'not_author'));
test('eski kayıt gönderilmez', () => assert.equal(checkGenel(doc, 'u1', now + MAX_AGE_MS).reason, 'too_old'));
test('kayıt yoksa 404', () => assert.equal(checkGenel(null, 'u1', now).status, 404));
test('bilinmeyen tür reddedilir', () => assert.equal(checkGenel({ ...doc, tur: 'x' }, 'u1', now).reason, 'bad_doc'));
test('kimlik biçimi', () => {
  assert.ok(validId('myafvm6h'));
  assert.ok(!validId('../users'));
  assert.ok(!validId(''));
});
test('Firestore REST belgesi düzleşir', () => {
  const d = flatDoc({ fields: { title: { stringValue: 'A' }, created_at: { timestampValue: '2026-12-30T17:58:00Z' } } });
  assert.equal(d.title, 'A');
  assert.equal(d.created_at, '2026-12-30T17:58:00Z');
  assert.equal(d.message, '');
});
test('FCM mesajı genel konusuna, etiketli', () => {
  const m = buildGenelMessage('abc123', doc);
  assert.equal(m.topic, 'genel');
  assert.equal(m.notification.title, 'Yeni güncelleme');
  assert.equal(m.android.notification.channel_id, 'high_importance_channel');
  assert.equal(m.android.notification.tag, 'genel_abc123');
  assert.equal(m.data.genel_id, 'abc123');
});
