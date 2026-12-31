import { test } from 'node:test';
import assert from 'node:assert/strict';
import { checkDelete, flat, handleAccountDelete, rtdbPaths, validUid } from '../src/account_delete.js';
import { ROOT_EMAIL } from '../src/yetki.js';

const admin = { uid: 'admin1', role: 'acente_admin', agency: 'a1', authTime: 0 };
const guest = { user_type: 'misafir', agency_id: 'a1' };
const linked = { ...guest, account_kind: 'bireysel' };

test('yetki: süper admin herkes, kök asla', () => {
  const su = { uid: 's', role: 'super_admin', agency: '' };
  assert.equal(checkDelete(su, 'x', linked, '').ok, true);
  assert.equal(checkDelete(su, 'x', null, '').ok, true);
  assert.equal(checkDelete(su, 'x', guest, ROOT_EMAIL).reason, 'root');
});

test('acente admini: kendi acentesinin hacı/rehberi; bireysel silinemez', () => {
  assert.equal(checkDelete(admin, 'x', guest, '').ok, true);
  assert.equal(checkDelete(admin, 'x', { ...guest, user_type: 'rehber' }, '').ok, true);
  assert.equal(checkDelete(admin, 'x', linked, '').reason, 'bireysel');
  assert.equal(checkDelete(admin, 'x', { ...guest, agency_id: 'a2' }, '').reason, 'other_agency');
  assert.equal(checkDelete(admin, 'x', { ...guest, user_type: 'acente_admin' }, '').reason, 'role');
  assert.equal(checkDelete({ ...admin, agency: '' }, 'x', { ...guest, agency_id: '' }, '').ok, false);
  assert.equal(checkDelete(admin, 'x', null, '').status, 404);
});

test('genel yönetici ve diğer roller', () => {
  const y = { uid: 'y', role: 'yonetici', agency: '' };
  assert.equal(checkDelete(y, 'x', { ...guest, user_type: 'acente_admin' }, '').ok, true);
  assert.equal(checkDelete(y, 'x', { user_type: 'super_admin' }, '').ok, false);
  assert.equal(checkDelete(y, 'x', linked, '').ok, false);
  for (const role of ['rehber', 'misafir', 'destek', '']) {
    assert.equal(checkDelete({ uid: 'z', role, agency: 'a1' }, 'x', guest, '').ok, false, role);
  }
});

test('kendi hesabı: yalnız bireysel ve yeni giriş', () => {
  const now = 2_000_000_000_000;
  const me = { uid: 'x', role: 'misafir', agency: '', authTime: now / 1000 - 60 };
  assert.equal(checkDelete(me, 'x', linked, '', now).ok, true);
  assert.equal(checkDelete(me, 'x', guest, '', now).reason, 'self');
  assert.equal(checkDelete({ ...me, authTime: now / 1000 - 3600 }, 'x', linked, '', now).reason, 'reauth_required');
  assert.equal(checkDelete({ ...me, role: 'super_admin' }, 'x', guest, '', now).ok, false);
});

test('RTDB yolları: kendi düğümleri ve başkalarının altındaki kayıtlar; çakışan yol yok', () => {
  const p = rtdbPaths('u1', {
    keys: { locations: { a1: true }, guide_assignments: { r1: true, u1: true }, friend_links: { f1: true } },
    codes: { ABC: { owner: 'u1' }, DEF: { owner: 'u2' } },
    sent: { f1: ['m1'], u1: ['m2'] },
  });
  for (const x of ['roles/u1', 'locations/a1/u1', 'guide_assignments/u1', 'guide_assignments/r1/u1',
    'friend_links/f1/u1', 'friend_codes/ABC', 'friend_msgs/f1/m1', 'sos_pubs/u1', 'chat_pubs/u1']) {
    assert.ok(p.includes(x), x);
  }
  assert.ok(!p.includes('friend_codes/DEF'));
  assert.ok(!p.some((a) => p.some((b) => a !== b && b.startsWith(`${a}/`))));
});

test('yardımcılar', () => {
  assert.equal(validUid('abcDEF123_-'), true);
  assert.equal(validUid('a/b/c/d/e/f'), false);
  assert.equal(validUid('a.b#cdefg'), false);
  assert.deepEqual(flat({ fields: { m: { arrayValue: { values: [{ stringValue: 'a' }] } }, n: { integerValue: '3' } } }),
    { m: ['a'], n: 3 });
});

// ------------------------------------------------------------ uçtan uca (taklit REST)

const sv = (o) => ({ fields: Object.fromEntries(Object.entries(o).map(([k, v]) => [k, { stringValue: v }])) });

async function run({ target, claims, from, queryRows = () => [] }) {
  const calls = [];
  const orig = globalThis.fetch;
  const ok = (j) => new Response(JSON.stringify(j), { status: 200 });
  globalThis.fetch = async (url, opts = {}) => {
    const u = String(url);
    const method = opts.method ?? 'GET';
    const body = opts.body ? JSON.parse(opts.body) : null;
    calls.push({ u, method, body });
    if (u.endsWith('accounts:lookup')) return ok({ users: [{ email: 'id1234567@umrerehberim.app' }] });
    if (u.endsWith('/documents/users/target01')) return ok(sv(target));
    if (u.endsWith('/documents/users/admin001')) return ok(sv({ user_type: 'acente_admin', agency_id: 'a1' }));
    if (u.endsWith(':runQuery')) return ok(queryRows(body.structuredQuery));
    return ok({});
  };
  try {
    const request = new Request('https://w/account/delete', { method: 'POST', body: JSON.stringify({ uid: 'target01', from }) });
    const res = await handleAccountDelete(request, { FIREBASE_PROJECT_ID: 'p', FIREBASE_DATABASE_URL: 'https://db', FIREBASE_SA_JSON: '{}' }, {
      claims: claims ?? { sub: 'admin001', firebase: { sign_in_provider: 'password' } },
      googleToken: async () => 'sa',
    });
    return { status: res.status, json: await res.json(), calls };
  } finally {
    globalThis.fetch = orig;
  }
}

const deletes = (calls) => calls.filter((c) => c.u.endsWith(':commit')).flatMap((c) => c.body.writes).map((w) => w.delete).filter(Boolean);

test('yetkisizse hiçbir şey silinmez', async () => {
  const r = await run({ target: { user_type: 'misafir', agency_id: 'a2' } });
  assert.equal(r.status, 403);
  assert.ok(!r.calls.some((c) => c.u.endsWith('accounts:delete') || c.u.endsWith(':commit') || c.method === 'PATCH'));
});

test('tam silme: Auth, RTDB, bağlı belgeler, en son users; devam istekleriyle biter', async () => {
  let from = 0;
  const all = [];
  let r;
  for (let i = 0; i < 6; i++) {
    r = await run({ target: guest, from });
    assert.equal(r.status, 200);
    assert.ok(r.calls.length <= 45, `alt istek ${r.calls.length}`);
    all.push(...r.calls);
    if (r.json.done) break;
    assert.ok(r.json.next > from);
    from = r.json.next;
  }
  assert.equal(r.json.done, true);
  assert.ok(all.some((c) => c.u.endsWith('accounts:delete') && c.body.localId === 'target01'));
  assert.ok(all.some((c) => c.method === 'PATCH' && 'roles/target01' in c.body));
  const d = deletes(all);
  assert.ok(d.some((x) => x.endsWith('/ilk_sifreler/target01')));
  assert.ok(d.at(-1).endsWith('/users/target01'));
});

test('muhasebe kaydı silinmez, anonimleşir', async () => {
  const name = 'projects/p/databases/(default)/documents/shop_transactions/t1';
  const r = await run({
    target: guest,
    queryRows: (q) => (q.from[0].collectionId === 'shop_transactions' ? [{ document: { name, ...sv({ guest_uid: 'target01' }) } }] : []),
  });
  const writes = r.calls.filter((c) => c.u.endsWith(':commit')).flatMap((c) => c.body.writes);
  const w = writes.find((x) => x.update?.name === name);
  assert.equal(w.update.fields.guest_name.stringValue, 'Silinmiş kullanıcı');
  assert.ok(!writes.some((x) => x.delete === name));
});
