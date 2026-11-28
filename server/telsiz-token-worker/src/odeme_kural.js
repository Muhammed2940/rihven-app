// Mağaza satın almaları: saf kurallar (ağ yok, test edilir). Ağ işleri: src/odeme.js

/** Mağaza ürün kimliği → paket. İki mağazada aynı kimlikler tanımlanır. */
export const PRODUCTS = {
  umre_paketi_30g: { paket: 'umre', days: 30 },
  aile_paketi_30g: { paket: 'aile', days: 30 },
};

/** Aile, Umre'yi kapsar (Umre özellikleri + Aile Takibi). */
const RANK = { umre: 1, aile: 2 };

const DAY = 86400000;

/**
 * Yeni hak. Süresi dolmamış Umre/Aile hakkı varsa üstüne eklenir (erken yenileme kaybettirmez);
 * paket ikisinin üstünde olanı. Full (onay bekleyen ya da onaylı) varken mağaza satın alması
 * reddedilir: Full yönetici verisidir.
 * @returns {{ok:true, paket:string, paidUntilMs:number} | {ok:false, reason:string}}
 */
export function nextEntitlement(existing, productId, nowMs) {
  const prod = PRODUCTS[productId];
  if (!prod) return { ok: false, reason: 'unknown_product' };
  if (existing?.paket === 'full') return { ok: false, reason: 'full_exists' };
  const cur = existing && RANK[existing.paket] && existing.status === 'active' ? existing : null;
  const curUntil = cur ? Number(cur.paidUntilMs) || 0 : 0;
  const base = curUntil > nowMs ? curUntil : nowMs;
  const paket = curUntil > nowMs && RANK[cur.paket] > RANK[prod.paket] ? cur.paket : prod.paket;
  return { ok: true, paket, paidUntilMs: base + prod.days * DAY };
}

const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');

/** Google Play `obfuscatedAccountId`: sha256(uid) hex (64 karakter). Uygulama aynısını gönderir. */
export async function accountHash(uid) {
  return hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(String(uid))));
}

/** App Store `appAccountToken` (UUID olmalı): sha256(uid)'nin ilk 16 baytı, sürüm 4 / RFC 4122 bitleri. */
export async function accountUuid(uid) {
  const b = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(String(uid)))).slice(0, 16);
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  const h = hex(b);
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}

/**
 * Apple App Store Server API işlem yükünün denetimi (signedTransactionInfo'nun içi; Apple'dan
 * doğrudan TLS ile alındığı için imza ayrıca doğrulanmaz).
 */
export function checkAppleTransaction(tx, { bundleId, productId, appAccountToken }) {
  if (!tx) return 'not_found';
  if (tx.bundleId !== bundleId) return 'bundle';
  if (tx.productId !== productId) return 'product';
  if (tx.revocationDate) return 'revoked';
  if ((tx.appAccountToken ?? '').toLowerCase() !== appAccountToken.toLowerCase()) return 'account';
  return null;
}

/** Google Play purchases.products yanıtının denetimi. purchaseState: 0 alındı, 1 iptal, 2 bekliyor. */
export function checkPlayPurchase(p, { accountId }) {
  if (!p) return 'not_found';
  if (p.purchaseState === 2) return 'pending';
  if (p.purchaseState !== 0) return 'cancelled';
  if ((p.obfuscatedExternalAccountId ?? '') !== accountId) return 'account';
  return null;
}

/** Satın alma kaydının belge kimliği: platform + mağaza işlem kimliği (Firestore'a uygun). */
export function purchaseDocId(platform, storeId) {
  const safe = String(storeId).replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 200);
  return `${platform}_${safe}`;
}
