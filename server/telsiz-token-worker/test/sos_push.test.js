import test from 'node:test';
import assert from 'node:assert/strict';
import { buildSosMessage, checkSos, flatSos, SOS_MAX_AGE_MS } from '../src/sos_push.js';

const now = Date.parse('2026-12-31T10:00:00Z');
const doc = { uid: 'h1', relayed_by: '', agency_id: 'a1', trip_name: 'Ocak Umresi', status: 'active', created_at: '2026-12-31T09:58:00Z' };

test('sahibi gönderebilir', () => assert.deepEqual(checkSos(doc, 'h1', now), { ok: true }));
test('taşıyan personel gönderebilir', () => assert.deepEqual(checkSos({ ...doc, relayed_by: 'r1' }, 'r1', now), { ok: true }));
test('başkası gönderemez', () => assert.equal(checkSos(doc, 'x', now).status, 403));
test('kapanmış uyarı gönderilmez', () => assert.equal(checkSos({ ...doc, status: 'resolved' }, 'h1', now).reason, 'not_active'));
test('eski uyarı gönderilmez', () => assert.equal(checkSos(doc, 'h1', now + SOS_MAX_AGE_MS).reason, 'too_old'));
test('belge yoksa 404', () => assert.equal(checkSos(null, 'h1', now).status, 404));
test('acentesiz belge reddedilir', () => assert.equal(checkSos({ ...doc, agency_id: '' }, 'h1', now).reason, 'bad_doc'));
test('Firestore REST belgesi düzleşir', () => {
  const d = flatSos({ fields: { uid: { stringValue: 'h1' }, created_at: { timestampValue: doc.created_at } } });
  assert.equal(d.uid, 'h1');
  assert.equal(d.created_at, doc.created_at);
  assert.equal(d.relayed_by, '');
});
test('FCM mesajı acentenin SOS konusuna, kişi adı yok', () => {
  const m = buildSosMessage('abc123', { ...doc, user_name: 'Ayşe' });
  assert.equal(m.topic, 'sos_a1');
  assert.equal(m.notification.title, 'ACİL: SOS çağrısı');
  assert.ok(m.notification.body.startsWith('Ocak Umresi: '));
  assert.ok(!JSON.stringify(m).includes('Ayşe'));
  assert.equal(m.android.priority, 'HIGH');
  assert.equal(m.android.notification.channel_id, 'sos_alert_channel');
  assert.equal(m.android.notification.tag, 'sos_abc123');
  assert.deepEqual(m.data, { kind: 'sos', sos_id: 'abc123' });
});
test('sefer yoksa gövde önek almaz', () =>
  assert.ok(buildSosMessage('abc123', { ...doc, trip_name: '' }).notification.body.startsWith('Grubunuzdan')));
