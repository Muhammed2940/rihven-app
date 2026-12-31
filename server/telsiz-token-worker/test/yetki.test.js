import { test } from 'node:test';
import assert from 'node:assert/strict';
import { authorize, broadcastIdOf, checkBroadcast, checkGuideTrip, cleanName, resolveRole, ROOT_EMAIL, ROOT_UID } from '../src/yetki.js';

const pw = (email, sub = email === ROOT_EMAIL ? ROOT_UID : 'u-' + email) => ({ email, sub, firebase: { sign_in_provider: 'password' } });
const A = 'demo_agency_hekzapot';
const room = (agency, trip = 'demo_trip_mekke') => `telsiz_${agency}_${trip}`;

test('rol: kök e-posta süper admin, Google her zaman acentesiz misafir', () => {
  assert.deepEqual(resolveRole(pw(ROOT_EMAIL), null), { role: 'super_admin', agency: '' });
  // Kök e-postası başka bir uid ile gelirse kök sayılmaz.
  assert.notEqual(resolveRole(pw(ROOT_EMAIL, 'baskaUid'), null).role, 'super_admin');
  assert.deepEqual(
    resolveRole({ firebase: { sign_in_provider: 'google.com' } }, { user_type: 'yonetici', agency_id: A }),
    { role: 'misafir', agency: '' },
  );
  assert.deepEqual(
    resolveRole({ firebase: { sign_in_provider: 'apple.com' } }, { user_type: 'super_admin', agency_id: '' }),
    { role: 'misafir', agency: '' },
  );
  assert.deepEqual(resolveRole(pw('x@y'), { user_type: 'acente_admin', agency_id: A }), { role: 'acente_admin', agency: A });
  // Acente onaylı katılım: bireysel belgedeki acente alınır; acentenin açtığı belge alınmaz.
  assert.deepEqual(
    resolveRole({ firebase: { sign_in_provider: 'google.com' } }, { user_type: 'misafir', account_kind: 'bireysel', agency_id: A }),
    { role: 'misafir', agency: A },
  );
  assert.deepEqual(
    resolveRole({ firebase: { sign_in_provider: 'google.com' } }, { user_type: 'misafir', agency_id: A }),
    { role: 'misafir', agency: '' },
  );
  assert.deepEqual(resolveRole(pw('x@y'), null), { role: '', agency: '' });
});

test('oda adı', () => {
  assert.equal(broadcastIdOf(room(A)), `${A}_demo_trip_mekke`);
  assert.equal(broadcastIdOf('telsiz_../x'), null);
  assert.equal(broadcastIdOf('baska_oda'), null);
  assert.equal(broadcastIdOf(42), null);
});

test('genel yönetici her odada yayıncı', () => {
  for (const role of ['super_admin', 'yonetici']) {
    const v = authorize({ role, agency: '' }, room('baska_acente'));
    assert.equal(v.ok, true);
    assert.equal(v.canPublish, true);
  }
});

test('acente admini yalnız kendi acentesinde', () => {
  assert.equal(authorize({ role: 'acente_admin', agency: A }, room(A)).canPublish, true);
  assert.equal(authorize({ role: 'acente_admin', agency: A }, room(A, 'all')).ok, true);
  const v = authorize({ role: 'acente_admin', agency: A }, room('demo_agency_baska'));
  assert.equal(v.ok, false);
  assert.equal(v.status, 403);
});

test('önek çakışması belgeyle kapanır (demo_agency ≠ demo_agency_hekzapot)', () => {
  const who = { role: 'acente_admin', agency: 'demo_agency' };
  const v = authorize(who, room(A)); // oda adı önekle geçer…
  assert.equal(v.ok, true);
  const doc = { agency_id: A, live: true, speaker_uid: '' };
  const f = checkBroadcast(v, who, doc, 'u1'); // …belge agency_id'si birebir tutmaz
  assert.equal(f.ok, false);
  assert.equal(f.status, 403);
  const g = { role: 'misafir', agency: 'demo_agency' };
  assert.equal(checkBroadcast(authorize(g, room(A)), g, doc, 'u2').ok, false);
  assert.equal(authorize({ role: 'misafir', agency: A }, `telsiz_${A}_`).ok, false);
});

test('rehber: belge yoksa (ilk bağlantı) önek yeter, varsa acente aynı olmalı', () => {
  const who = { role: 'acente_admin', agency: A };
  const v = authorize(who, room(A));
  assert.deepEqual(checkBroadcast(v, who, null, 'r1'), { ok: true, canPublish: true });
  assert.equal(checkBroadcast(v, who, { agency_id: A, live: false }, 'r1').canPublish, true);
});

test('misafir: yayın canlı olmalı; mikrofon yalnız söz verilene', () => {
  const who = { role: 'misafir', agency: A };
  const v = authorize(who, room(A));
  assert.equal(checkBroadcast(v, who, null, 'g1').ok, false);
  assert.equal(checkBroadcast(v, who, { agency_id: A, live: false }, 'g1').ok, false);
  assert.deepEqual(checkBroadcast(v, who, { agency_id: A, live: true, speaker_uid: '' }, 'g1'), { ok: true, canPublish: false });
  assert.deepEqual(checkBroadcast(v, who, { agency_id: A, live: true, speaker_uid: 'g1' }, 'g1'), { ok: true, canPublish: true });
  assert.deepEqual(checkBroadcast(v, who, { agency_id: A, live: true, speaker_uid: 'g2' }, 'g1'), { ok: true, canPublish: false });
});

test('misafir dinler, mikrofon söz kontrolüne bağlı', () => {
  const v = authorize({ role: 'misafir', agency: A }, room(A));
  assert.equal(v.ok, true);
  assert.equal(v.canPublish, false);
  assert.equal(v.needsSpeakerCheck, true);
});

test('acentesiz misafir (Google/bireysel) ve başka roller giremez', () => {
  assert.equal(authorize({ role: 'misafir', agency: '' }, room(A)).ok, false);
  for (const role of ['esnaf', 'muhasebe', 'destek', '']) {
    assert.equal(authorize({ role, agency: A }, room(A)).ok, false, role);
  }
});

test('ad temizleme', () => {
  assert.equal(cleanName('  Ayşe\u0000 ', 'Misafir'), 'Ayşe');
  assert.equal(cleanName('', 'Misafir'), 'Misafir');
  assert.equal(cleanName('a'.repeat(100), 'x').length, 60);
});

test('rehber: yalnız atandığı seferin odasında yayıncı; acente geneli oda kapalı', () => {
  const who = { role: 'rehber', agency: A };
  const v = authorize(who, room(A));
  assert.equal(v.ok, true);
  assert.equal(v.tripId, 'demo_trip_mekke');
  assert.equal(v.needsDocCheck, true);
  assert.deepEqual(checkGuideTrip(v, who, { agency_id: A }), { ok: true });
  assert.equal(checkGuideTrip(v, who, null).ok, false);
  assert.equal(checkGuideTrip(v, who, { agency_id: 'baska' }).status, 403);
  assert.equal(authorize(who, room(A, 'all')).ok, false);
  assert.equal(authorize(who, room('demo_agency_baska')).ok, false);
  assert.equal(checkBroadcast(v, who, { agency_id: 'baska' }, 'r1').ok, false);
  assert.equal(checkBroadcast(v, who, null, 'r1').canPublish, true);
});

test('rehber olmayan yayıncıdan sefer ataması istenmez', () => {
  const who = { role: 'acente_admin', agency: A };
  assert.deepEqual(checkGuideTrip(authorize(who, room(A)), who, null), { ok: true });
});
