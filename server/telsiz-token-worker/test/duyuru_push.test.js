import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildDuyuruMessage, canSendDuyuru, checkDuyuru, duyuruTopic, flatDuyuru } from '../src/duyuru_push.js';

const now = Date.parse('2026-12-31T12:00:00Z');
const doc = (o = {}) => ({
  title: 'Toplanma', message: 'Lobide 09.00', agency_id: 'a1', trip_id: '', user_token: '',
  created_by: 'u1', created_at: '2026-12-31T11:55:00Z', ...o,
});

test('yalnız yazarı, 15 dk içinde', () => {
  assert.equal(checkDuyuru(doc(), 'u1', now).ok, true);
  assert.equal(checkDuyuru(null, 'u1', now).status, 404);
  assert.equal(checkDuyuru(doc(), 'u2', now).reason, 'not_author');
  assert.equal(checkDuyuru(doc({ created_by: '' }), '', now).ok, false);
  assert.equal(checkDuyuru(doc({ created_at: '2026-12-31T11:44:00Z' }), 'u1', now).reason, 'too_old');
  assert.equal(checkDuyuru(doc({ created_at: '2026-12-31T13:00:00Z' }), 'u1', now).reason, 'too_old');
  assert.equal(checkDuyuru(doc({ agency_id: 'a/b' }), 'u1', now).status, 400);
});

test('yetki: kurallardaki create şartı', () => {
  assert.equal(canSendDuyuru({ role: 'super_admin', agency: '' }, doc()), true);
  assert.equal(canSendDuyuru({ role: 'yonetici', agency: '' }, doc()), true);
  assert.equal(canSendDuyuru({ role: 'acente_admin', agency: 'a1' }, doc()), true);
  assert.equal(canSendDuyuru({ role: 'acente_admin', agency: 'a2' }, doc()), false);
  assert.equal(canSendDuyuru({ role: 'rehber', agency: 'a1' }, doc({ trip_id: 't1' }), true), true);
  assert.equal(canSendDuyuru({ role: 'rehber', agency: 'a1' }, doc({ trip_id: 't1' }), false), false);
  assert.equal(canSendDuyuru({ role: 'rehber', agency: 'a1' }, doc(), true), false);
  assert.equal(canSendDuyuru({ role: 'misafir', agency: 'a1' }, doc()), false);
});

test('hedef ve mesaj', () => {
  assert.equal(duyuruTopic(doc()), 'agency_a1');
  assert.equal(duyuruTopic(doc({ trip_id: 't1' })), 'trip_t1');
  assert.equal(duyuruTopic(doc({ user_token: 'u9' })), null);
  const m = buildDuyuruMessage('n123', doc(), { topic: 'agency_a1' });
  assert.equal(m.topic, 'agency_a1');
  assert.equal(m.android.notification.channel_id, 'high_importance_channel');
  assert.equal(m.android.notification.tag, 'duyuru_n123');
  assert.deepEqual(m.data, { kind: 'duyuru', notification_id: 'n123' });
  assert.equal(flatDuyuru({ fields: { user_token: { nullValue: null } } }).user_token, '');
});
