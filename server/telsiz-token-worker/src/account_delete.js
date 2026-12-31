// Hesap ve bağlı verileri silme (POST /account/delete). App Store 5.1.1(v), Google Play.
//
// İstek (uygulama): Authorization: Bearer <Firebase ID token>   {"uid": "<silinecek>", "from": 0}
// Yanıt: 200 {"done": true}  ya da  200 {"done": false, "next": n}
//   Ücretsiz Cloudflare planında istek başına 50 alt istek sınırı var: iş yarıda kalırsa uygulama
//   aynı uid'i `from: n` ile yeniden gönderir. Bütün adımlar tekrar çalıştırılabilir.
//
// Sıra: Auth hesabı → kişisel veriler (Firestore, RTDB) → EN SON users/{uid}. Yarıda kalırsa
// users belgesi durduğu için yetki yeniden denetlenip devam edilebilir.
// Yasal saklama gerekenler (esnaf işlemleri, puan, kupon kullanımı, satın alma, denetim kaydı)
// SİLİNMEZ, ad ve uid ANONİMLEŞTİRİLİR.
//
// Gizli: FIREBASE_SA_JSON. Değişken (wrangler.toml): FIREBASE_PROJECT_ID, FIREBASE_DATABASE_URL.

import { resolveRole, ROOT_EMAIL } from './yetki.js';

export const ANON = 'Silinmiş kullanıcı';
export const ANON_UID = 'silinmis';
/** Kendi hesabını silmek için oturum en fazla bu kadar eski olabilir. */
export const RECENT_AUTH_S = 10 * 60;
/** İstek başına alt istek bütçesi (sınır 50; token ve JWKS için pay bırakılır). */
const BUDGET = 42;
const PAGE = 200;

export const validUid = (v) => typeof v === 'string' && /^[A-Za-z0-9_-]{6,128}$/.test(v);

/**
 * Silme yetkisi (saf). [caller] {uid, role, agency, authTime}; [target] users belgesi (düz) ya da
 * null; [email] hedefin Auth e-postası.
 * @returns {{ok:true} | {ok:false, status:number, reason:string}}
 */
export function checkDelete(caller, targetUid, target, email, now = Date.now()) {
  const no = (reason, status = 403) => ({ ok: false, status, reason });
  if (email === ROOT_EMAIL) return no('root');
  const self = caller.uid === targetUid;
  if (self) {
    // Yalnız bireysel hesap kendini siler; acentenin açtığı hesap silme talebi açar.
    if (target?.account_kind !== 'bireysel') return no('self');
    if (!caller.authTime || now / 1000 - caller.authTime > RECENT_AUTH_S) return no('reauth_required', 401);
    return { ok: true };
  }
  if (caller.role === 'super_admin') return { ok: true };
  if (caller.role !== 'yonetici' && caller.role !== 'acente_admin') return no('role');
  if (!target) return no('not_found', 404);
  // Kendi hesabını açmış (Google/Apple) kişiyi yalnız süper admin siler; acente yalnız çıkarır.
  if (target.account_kind === 'bireysel') return no('bireysel');
  if (caller.role === 'yonetici') {
    return ['misafir', 'acente_admin', 'rehber'].includes(target.user_type) ? { ok: true } : no('role');
  }
  if (!caller.agency || target.agency_id !== caller.agency) return no('other_agency');
  return ['misafir', 'rehber'].includes(target.user_type) ? { ok: true } : no('role');
}

/**
 * RTDB'de silinecek yollar (saf). [keys]: düğümlerin alt anahtarları (shallow okuma),
 * [codes]: friend_codes, [sent]: {arkadaşUid: [mesajId]}.
 * `tracking_public/{hash}` takip bağlantılarıyla birlikte ayrı silinir.
 */
export function rtdbPaths(uid, { keys = {}, codes = {}, sent = {} } = {}) {
  const out = [
    'roles', 'personal_locations', 'sos_pubs', 'chat_pubs', 'friend_invites', 'friend_requests',
    'friend_links', 'friend_keys', 'friend_fixes', 'friend_msgs', 'guide_assignments',
  ].map((n) => `${n}/${uid}`);
  // "Başkasının düğümündeki ben": kendi düğümü zaten tümden siliniyor (çakışan yol verilmez).
  for (const node of ['locations', 'guide_assignments', 'friend_requests', 'friend_links', 'friend_keys']) {
    for (const k of Object.keys(keys[node] ?? {})) if (k !== uid) out.push(`${node}/${k}/${uid}`);
  }
  for (const [code, v] of Object.entries(codes ?? {})) if (v?.owner === uid) out.push(`friend_codes/${code}`);
  for (const [friend, ids] of Object.entries(sent)) {
    if (friend !== uid) for (const id of ids) out.push(`friend_msgs/${friend}/${id}`);
  }
  return out;
}

// ------------------------------------------------------------------ Firestore REST yardımcıları

/** REST değerini düz JS değerine çevirir. */
export function val(v) {
  if (!v) return null;
  if ('arrayValue' in v) return (v.arrayValue.values ?? []).map(val);
  if ('mapValue' in v) return flat({ fields: v.mapValue.fields });
  if ('integerValue' in v) return Number(v.integerValue);
  return v.stringValue ?? v.booleanValue ?? v.doubleValue ?? v.timestampValue ?? null;
}

export function flat(doc) {
  return Object.fromEntries(Object.entries(doc?.fields ?? {}).map(([k, v]) => [k, val(v)]));
}

function enc(v) {
  if (typeof v === 'number') return { integerValue: String(v) };
  return { stringValue: String(v) };
}

/** Alan yolu parçası (uid tire içerebilir). */
const fp = (s) => `\`${s}\``;

class Budget extends Error {}

function client(env, token) {
  const root = `projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents`;
  const base = `https://firestore.googleapis.com/v1/${root}`;
  let used = 0;
  let writes = [];

  const call = async (url, opts = {}, { reserve = 0, ok404 = false } = {}) => {
    if (used >= BUDGET - reserve) throw new Budget();
    used++;
    const r = await fetch(url, {
      ...opts,
      headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    });
    if (r.status === 404 && ok404) return null;
    if (!r.ok) {
      const text = await r.text();
      throw Object.assign(new Error(`${opts.method ?? 'GET'} ${r.status}`), { status: r.status, text });
    }
    return r.json();
  };
  const post = (url, body, o) => call(url, { method: 'POST', body: JSON.stringify(body) }, o);
  const rel = (name) => name.slice(name.indexOf('/documents/') + '/documents/'.length);

  const api = {
    get used() { return used; },
    call,
    post,
    async get(path) {
      const d = await call(`${base}/${path}`, {}, { ok404: true });
      return d ? flat(d) : null;
    },
    /** Tek alan sorgusu. [parent] alt koleksiyon için belge yolu. */
    async query(collection, field, value, { op = 'EQUAL', parent = '' } = {}) {
      const rows = await post(`${base}${parent ? `/${parent}` : ''}:runQuery`, {
        structuredQuery: {
          from: [{ collectionId: collection }],
          where: { fieldFilter: { field: { fieldPath: field }, op, value: enc(value) } },
          limit: PAGE,
        },
      }, { reserve: 1 });
      return rows.filter((r) => r.document).map((r) => ({ path: rel(r.document.name), data: flat(r.document) }));
    },
    async list(path) {
      const j = await call(`${base}/${path}?pageSize=300`, {}, { reserve: 1, ok404: true });
      return (j?.documents ?? []).map((d) => ({ path: rel(d.name), data: flat(d) }));
    },
    del(path) {
      writes.push({ delete: `${root}/${path}` });
    },
    /** [set] yazılacak alanlar, [drop] silinecek alanlar. */
    update(path, set = {}, drop = []) {
      writes.push({
        update: { name: `${root}/${path}`, fields: Object.fromEntries(Object.entries(set).map(([k, v]) => [k, enc(v)])) },
        updateMask: { fieldPaths: [...Object.keys(set), ...drop] },
        currentDocument: { exists: true },
      });
    },
    /** Sohbet: kişinin adı anonimleşir; son mesaj onunsa önizleme boşalır. */
    anonChat(path, uid, mine) {
      const str = (v) => ({ stringValue: v });
      const fields = { adlar: { mapValue: { fields: { [uid]: str(ANON) } } } };
      if (mine) fields.son_mesaj = { mapValue: { fields: { metin: str('') } } };
      writes.push({
        update: { name: `${root}/${path}`, fields },
        updateMask: { fieldPaths: [`adlar.${fp(uid)}`, ...(mine ? ['son_mesaj.metin'] : [])] },
        currentDocument: { exists: true },
      });
    },
    /** Hatim grubundan çıkarır: üye listesi, sayaç, kota ve (onunsa) son olaydaki ad. */
    leaveGroup(g, uid) {
      const mine = g.data.last_event?.uid === uid;
      const fields = { member_count: enc(Math.max(0, (g.data.members?.length ?? 1) - 1)) };
      if (mine) fields.last_event = { mapValue: { fields: { name: enc(ANON) } } };
      writes.push({
        update: { name: `${root}/${g.path}`, fields },
        updateMask: { fieldPaths: ['member_count', `holds.${fp(uid)}`, ...(mine ? ['last_event.name'] : [])] },
        updateTransforms: [{ fieldPath: 'members', removeAllFromArray: { values: [enc(uid)] } }],
        currentDocument: { exists: true },
      });
    },
    /** Biriken yazımlar (bütçeden bağımsız: her zaman pay ayrılmıştır). */
    async flush() {
      while (writes.length) {
        const part = writes.slice(0, 400);
        used++;
        const r = await fetch(`${base}:commit`, {
          method: 'POST',
          headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
          body: JSON.stringify({ writes: part }),
        });
        if (!r.ok) throw new Error(`commit ${r.status}`);
        writes = writes.slice(part.length);
      }
    },
  };
  return api;
}

// ------------------------------------------------------------------ adımlar

/** Her adım tekrar çalıştırılabilir. false dönerse (sayfa doldu) adım yinelenir. */
function steps(env, db, uid, target) {
  const agency = String(target?.agency_id ?? '');
  const full = (rows) => rows.length < PAGE;

  /** Sorgudaki her belgeyi sil. */
  const purge = (collection, field, op) => async () => {
    const rows = await db.query(collection, field, uid, { op });
    for (const r of rows) db.del(r.path);
    return full(rows);
  };
  /** Yasal/operasyonel kayıt: belge kalır, kişiyi tanıtan alanlar değişir. */
  const anonymize = (collection, field, set, drop = []) => async () => {
    const rows = await db.query(collection, field, uid);
    for (const r of rows) db.update(r.path, set, drop);
    // Eşleşme alanı değişmiyorsa sonraki sayfa yine aynı belgelerdir: yineleme.
    return !(field in set) || full(rows);
  };

  const rtdb = (path) => `${env.FIREBASE_DATABASE_URL}/${path}.json`;

  return [
    async () => {
      for (const p of [
        `users/${uid}/konaklama/bilgi`, `ilk_sifreler/${uid}`, `auth_secrets/${uid}`, `entitlements/${uid}`,
        `hatim_rate/${uid}`, `agency_link_requests/${uid}`, `deletion_requests/${uid}`, `staff_public/${uid}`,
      ]) db.del(p);
      return true;
    },
    purge('login_ids', 'uid'),
    purge('trip_managers', 'user_id'),
    purge('sos_alerts', 'uid'),
    anonymize('sos_alerts', 'relayed_by', { relayed_by_name: ANON }),
    anonymize('sos_alerts', 'acked_by', { acked_by_name: ANON }),
    anonymize('sos_alerts', 'resolved_by', { resolved_by_name: ANON }),
    purge('shop_tokens', 'guest_uid'),
    anonymize('shop_transactions', 'guest_uid', { guest_uid: ANON_UID, guest_name: ANON }),
    anonymize('point_adjustments', 'guest_uid', { guest_uid: ANON_UID, guest_name: ANON }),
    anonymize('coupon_redemptions', 'guest_uid', { guest_uid: ANON_UID }),
    anonymize('shop_reviews', 'guest_uid', { guest_uid: ANON_UID, guest_name: ANON }, ['comment']),
    anonymize('purchases', 'uid', { uid: ANON_UID }),
    anonymize('reports', 'reporter_uid', { reporter_uid: ANON_UID }),
    anonymize('agency_messages', 'from_uid', { from_name: ANON }),
    anonymize('audit_logs', 'target_id', { target_name: ANON }),
    purge('cami_bilgi_onerileri', 'uid'),
    purge('arkadas_kodlari', 'uid'),
    purge('arkadasliklar', 'uyeler', 'ARRAY_CONTAINS'),
    purge('notifications', 'user_token'),
    async () => {
      const rows = await db.query('users', 'rehber_uid', uid);
      for (const r of rows) db.update(r.path, {}, ['rehber_uid']);
      return full(rows);
    },
    // Aile Takibi bağlantıları (+ ziyaret kayıtları + herkese açık konum düğümü).
    async () => {
      const links = await db.query('tracking_links', 'owner_uid', uid);
      for (const l of links) {
        for (const v of await db.list(`${l.path}/views`)) db.del(v.path);
        await db.call(rtdb(`tracking_public/${l.path.split('/')[1]}`), { method: 'DELETE' }, { reserve: 1 });
        db.del(l.path);
      }
      return full(links);
    },
    async () => {
      if (!agency) return true;
      for (const t of await db.query('telsiz', 'agency_id', agency)) db.del(`${t.path}/talk_requests/${uid}`);
      return true;
    },
    // Sohbetler: yalnız kişinin kendi mesajları silinir, adı anonimleşir (karşı taraf kalır).
    async () => {
      const chats = await db.query('sohbetler', 'uyeler', uid, { op: 'ARRAY_CONTAINS' });
      for (const c of chats) {
        if (c.data.adlar?.[uid] === ANON) continue; // önceki istekte işlendi
        const msgs = await db.query('mesajlar', 'gonderen', uid, { parent: c.path });
        for (const m of msgs) db.del(m.path);
        if (!full(msgs)) return false;
        db.anonChat(c.path, uid, c.data.son_mesaj?.gonderen === uid);
      }
      return full(chats);
    },
    async () => {
      if (!agency) return true;
      const msgs = await db.query('mesajlar', 'gonderen', uid, { parent: `sohbetler/ag_${agency}` });
      for (const m of msgs) db.del(m.path);
      return full(msgs);
    },
    // Toplu Hatim: sahibi olduğu gruplar silinir; diğerlerinden çıkarılır, bitmiş parçalarda ad silinir.
    async () => {
      const groups = await db.query('hatim_groups', 'members', uid, { op: 'ARRAY_CONTAINS' });
      for (const g of groups) {
        if (g.data.owner_uid === uid) {
          for (const p of await db.list(`${g.path}/parts`)) db.del(p.path);
          db.del(g.path);
          continue;
        }
        const parts = await db.query('parts', 'uid', uid, { parent: g.path });
        for (const p of parts) {
          if (p.data.status === 'taken') db.del(p.path);
          else db.update(p.path, { uid: ANON_UID, name: ANON });
        }
        db.leaveGroup(g, uid);
      }
      return full(groups);
    },
    async () => {
      const get = async (path) => (await db.call(rtdb(path), {}, { reserve: 2 })) ?? {};
      const shallow = async (node) => (await db.call(`${rtdb(node)}?shallow=true`, {}, { reserve: 2 })) ?? {};
      const keys = {};
      for (const n of ['locations', 'guide_assignments', 'friend_requests', 'friend_links', 'friend_keys']) {
        keys[n] = await shallow(n);
      }
      const codes = await get('friend_codes');
      // Arkadaşlara gönderilip henüz okunmamış (silinmemiş) mesajlar.
      const sent = {};
      for (const friend of Object.keys(await get(`friend_links/${uid}`)).slice(0, 8)) {
        const msgs = await get(`friend_msgs/${friend}`);
        sent[friend] = Object.keys(msgs).filter((id) => msgs[id]?.from === uid);
      }
      const body = Object.fromEntries(rtdbPaths(uid, { keys, codes, sent }).map((p) => [p, null]));
      await db.call(`${env.FIREBASE_DATABASE_URL}/.json`, { method: 'PATCH', body: JSON.stringify(body) }, { reserve: 1 });
      return true;
    },
  ];
}

// ------------------------------------------------------------------ uç nokta

const json = (status, body) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });

export async function handleAccountDelete(request, env, { claims, googleToken }) {
  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'bad_body' });
  }
  const uid = body?.uid;
  if (!validUid(uid)) return json(400, { error: 'bad_uid' });
  const from = Number.isInteger(body.from) && body.from > 0 ? body.from : 0;

  const token = await googleToken(env.FIREBASE_SA_JSON, [
    'https://www.googleapis.com/auth/cloud-platform',
    'https://www.googleapis.com/auth/firebase.database',
    'https://www.googleapis.com/auth/userinfo.email',
  ].join(' '));
  const db = client(env, token);
  const idp = `https://identitytoolkit.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/accounts`;

  const target = await db.get(`users/${uid}`);
  const account = (await db.post(`${idp}:lookup`, { localId: [uid] })).users?.[0] ?? null;
  const who = resolveRole(claims, claims.sub === uid ? target : await db.get(`users/${encodeURIComponent(claims.sub)}`));
  const c = checkDelete({ uid: claims.sub, ...who, authTime: claims.auth_time }, uid, target, account?.email ?? '');
  if (!c.ok) return json(c.status, { error: c.reason });

  if (account) {
    try {
      await db.post(`${idp}:delete`, { localId: uid });
    } catch (e) {
      if (!String(e.text).includes('USER_NOT_FOUND')) throw e;
    }
  }

  const list = steps(env, db, uid, target);
  let i = Math.min(from, list.length);
  try {
    for (; i < list.length; i++) {
      if (!(await list[i]())) break;
    }
  } catch (e) {
    if (!(e instanceof Budget)) throw e;
  }
  if (i < list.length) {
    await db.flush();
    return json(200, { done: false, next: i });
  }
  // users belgesi en son: buraya kadar her şey yazıldıktan sonra.
  await db.flush();
  db.del(`users/${uid}`);
  await db.flush();
  return json(200, { done: true });
}

