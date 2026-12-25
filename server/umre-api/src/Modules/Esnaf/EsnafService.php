<?php
declare(strict_types=1);

namespace UmreApi\Modules\Esnaf;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Coupons\CouponRules;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Shops\P3;
use UmreApi\Request;
use UmreApi\Services;

/**
 * Esnaf paneli: tek kullanımlık QR kodu (shop_tokens), alışveriş kaydı (shop_transactions),
 * iptal, misafir cüzdanı, değerlendirme. firestore.rules karşılıkları:
 *  - kod: misafir (acenteli ya da paketli bireysel) kendi adına açar; 3 dk geçerli; esnaf id ile okur.
 *  - işlem: esnaf kendi dükkanı adına, kullanılmamış ve süresi dolmamış kodla açar. Kod satırı
 *    FOR UPDATE ile kilitlenir ve işlem kimliği = kod kimliği (PK): aynı QR iki kez kullanılamaz.
 *    İndirim, komisyon, net, puan SUNUCUDA hesaplanır; istemcinin gönderdiği değerler yok sayılır.
 *  - kupon: kupon satırı FOR UPDATE; used_count < max_uses; misafir başına tek kullanım (PK).
 *  - puanla ödeme: misafirin users satırı kilitlenir, bakiye o anda hesaplanır (çifte harcama yok).
 *  - iptal: esnaf 24 saat içinde, süper admin her zaman. Silme yok.
 */
final class EsnafService
{
    public const TOKEN_TTL = 180;
    public const CANCEL_WINDOW = 86400;
    public const METHODS = ['nakit', 'kart', 'puan'];
    /** İstemcinin eski (Firestore) gövdesinden gelebilecek, YOK SAYILAN hesap alanları. */
    private const IGNORED_TX_FIELDS = [
        'discount_percent', 'discount_amount', 'coupon_discount', 'amount_net', 'points_spent', 'points_earned',
        'commission_percent', 'coupon_id', 'shop_id', 'shop_name', 'shop_agency_id', 'guest_uid', 'guest_name',
        'guest_agency_id', 'cashier_uid', 'status', 'created_at',
    ];

    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    // ------------------------------------------------------------------ DTO
    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function tokenDto(array $r): array
    {
        return [
            'id' => $r['id'],
            'guest_uid' => $r['guest_uid'],
            'guest_name' => $r['guest_name'] ?? '',
            'agency_id' => $r['agency_id'] ?? '',
            'agency_name' => $r['agency_name'] ?? '',
            'trip_name' => $r['trip_name'] ?? '',
            'coupon_id' => $r['coupon_id'] ?? '',
            'points_available' => (int)$r['points_available'],
            'used' => $r['used'] === true,
            'used_by_shop' => $r['used_by_shop'],
            'used_by_shop_name' => $r['used_by_shop_name'],
            'used_at' => Db::iso($r['used_at']),
            'created_at' => Db::iso($r['created_at']),
            'expires_at' => Db::iso($r['expires_at']),
        ];
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function txDto(array $r): array
    {
        return [
            'id' => $r['id'],
            'shop_id' => $r['shop_id'],
            'shop_name' => $r['shop_name'] ?? '',
            'shop_agency_id' => P3::allOut($r['shop_agency_id']),
            'guest_uid' => $r['guest_uid'],
            'guest_name' => $r['guest_name'] ?? '',
            'guest_agency_id' => $r['guest_agency_id'] ?? '',
            'cashier_uid' => $r['cashier_uid'],
            'payment_method' => $r['payment_method'],
            'amount_gross' => P3::num($r['amount_gross']),
            'discount_percent' => P3::num($r['discount_percent']),
            'discount_amount' => P3::num($r['discount_amount']),
            'commission_percent' => P3::num($r['commission_percent']),
            'coupon_id' => $r['coupon_id'] ?? '',
            'coupon_discount' => P3::num($r['coupon_discount']),
            'amount_net' => P3::num($r['amount_net']),
            'points_spent' => (int)$r['points_spent'],
            'points_earned' => (int)$r['points_earned'],
            'note' => $r['note'] ?? '',
            'status' => $r['status'],
            'cancel_reason' => $r['cancel_reason'] ?? '',
            'cancelled_at' => Db::iso($r['cancelled_at']),
            'created_at' => Db::iso($r['created_at']),
        ];
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function reviewDto(array $r): array
    {
        return [
            'tx_id' => $r['tx_id'],
            'shop_id' => $r['shop_id'],
            'guest_uid' => $r['guest_uid'],
            'guest_agency_id' => $r['guest_agency_id'] ?? '',
            'rating' => (int)$r['rating'],
            'comment' => $r['comment'] ?? '',
            'complaint' => $r['complaint'] === true,
            'created_at' => Db::iso($r['created_at']),
        ];
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function adjustmentDto(array $r): array
    {
        return [
            'id' => $r['id'],
            'guest_uid' => $r['guest_uid'],
            'guest_name' => $r['guest_name'] ?? '',
            'guest_agency_id' => $r['guest_agency_id'] ?? '',
            'points' => (int)$r['points'],
            'reason' => $r['reason'] ?? '',
            'batch_id' => $r['batch_id'] ?? '',
            'reverts_id' => $r['reverts_id'] ?? '',
            'reverted' => $r['reverted'] === true,
            'reverted_by_id' => $r['reverted_by_id'] ?? '',
            'reverted_at' => Db::iso($r['reverted_at']),
            'created_by' => $r['created_by'] ?? '',
            'created_at' => Db::iso($r['created_at']),
        ];
    }

    /** Misafirin puan bakiyesi (v_puan_bakiye: iptal olmayan alışverişler + elle hareketler). */
    public static function balance(Db $d, string $uid): int
    {
        return (int)($d->value(
            'SELECT COALESCE((SELECT sum(points_earned - points_spent) FROM shop_transactions WHERE guest_uid = ? AND status = \'ok\'), 0)
                  + COALESCE((SELECT sum(points) FROM point_adjustments WHERE guest_uid = ?), 0)',
            [$uid, $uid]
        ) ?? 0);
    }

    // ------------------------------------------------------------------ misafir: QR kodu
    /** Kod açabilir mi: acente misafiri/personeli ya da paketli bireysel; esnaf değil. */
    private function mayCreateToken(Ctx $c): bool
    {
        if ($c->role === 'esnaf') {
            return false;
        }
        return $c->agency !== null || $this->s->policy()->paid($c, ['umre', 'aile', 'full'], $this->now());
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function createToken(Ctx $c, array $b): array
    {
        Json::only($b, ['coupon_id', 'trip_name']);
        Policy::require($this->mayCreateToken($c), 'İndirim kodu için acente kaydı ya da paket gerekli.');
        $this->s->throttle('shop_token:' . $c->uid, 30, 600);
        $couponId = P3::str($b, 'coupon_id', 40, '');
        $trip = P3::str($b, 'trip_name', 120, '');
        $now = $this->now();
        $id = P3::newId(12);
        $row = $this->db()->tx(function (Db $d) use ($c, $couponId, $trip, $now, $id): array {
            if ($couponId !== '') {
                $cp = $d->one('SELECT * FROM coupons WHERE id = ?', [strtoupper($couponId)]);
                $used = $cp !== null && $d->value('SELECT 1 FROM coupon_redemptions WHERE coupon_id = ? AND guest_uid = ?', [$cp['id'], $c->uid]) !== null;
                $problem = $cp === null ? 'not_found' : ($used ? 'already_used' : CouponRules::problem($cp, $now, $c->agency, null));
                if ($problem !== null) {
                    throw new ApiException(409, 'coupon_unavailable', 'Bu kupon şu an kullanılamıyor.', ['reason' => $problem]);
                }
            }
            $agencyName = $c->agency === null ? '' : (string)($d->value('SELECT name FROM agencies WHERE id = ?', [$c->agency]) ?? '');
            // Eski, kullanılmamış kodlar temizlenir (misafir başına küçük parti).
            $d->exec('DELETE FROM shop_tokens WHERE guest_uid = ? AND NOT used AND expires_at < ?', [$c->uid, Db::ts($now - 3600)]);
            $d->exec(
                'INSERT INTO shop_tokens (id, guest_uid, agency_id, agency_name, guest_name, trip_name, coupon_id, points_available, used, created_at, expires_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, false, ?, ?)',
                [$id, $c->uid, $c->agency, $agencyName, P3::shortName($c->name()), $trip, $couponId === '' ? null : strtoupper($couponId),
                 max(0, self::balance($d, $c->uid)), Db::ts($now), Db::ts($now + self::TOKEN_TTL)]
            );
            return $d->one('SELECT * FROM shop_tokens WHERE id = ?', [$id]);
        });
        return self::tokenDto($row);
    }

    /** Misafir kendi kodunu, esnaf herhangi bir kodu (QR'dan) tek tek okur. @return array<string,mixed> */
    public function getToken(Ctx $c, string $id): array
    {
        $r = $this->db()->one('SELECT * FROM shop_tokens WHERE id = ?', [$id]);
        if ($r === null || !($r['guest_uid'] === $c->uid || ($c->role === 'esnaf' && $c->shop !== null))) {
            throw new ApiException(404, 'invalid_code', 'Kod bulunamadı.');
        }
        $o = self::tokenDto($r);
        $o['expired'] = !$r['used'] && (Db::epoch($r['expires_at']) ?? 0) <= $this->now();
        return $o;
    }

    public function deleteToken(Ctx $c, string $id): void
    {
        $n = $this->db()->exec('DELETE FROM shop_tokens WHERE id = ? AND guest_uid = ? AND NOT used', [$id, $c->uid]);
        if ($n === 0) {
            $r = $this->db()->one('SELECT guest_uid, used FROM shop_tokens WHERE id = ?', [$id]);
            if ($r !== null && $r['guest_uid'] === $c->uid) {
                throw P3::conflict('code_used', 'Kullanılmış kod silinemez.');
            }
            throw new ApiException(404, 'invalid_code', 'Kod bulunamadı.');
        }
    }

    // ------------------------------------------------------------------ esnaf: işlem
    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function createTransaction(Ctx $c, array $b): array
    {
        Policy::require($c->role === 'esnaf' && $c->shop !== null, 'Bu işlem yalnız esnaf hesabıyla yapılır.');
        Json::only($b, ['token_id', 'amount_gross', 'payment_method', 'note', ...self::IGNORED_TX_FIELDS]);
        $this->s->throttle('shop_tx:' . $c->uid, 120, 600);
        $tokenId = P3::id($b['token_id'] ?? null, 'token_id');
        $gross = P3::cents($b['amount_gross'] ?? null, 'amount_gross', 1, CouponRules::MAX_GROSS_CENTS);
        $method = $b['payment_method'] ?? null;
        if (!in_array($method, self::METHODS, true)) {
            throw P3::bad('Geçersiz ödeme türü.');
        }
        $note = P3::str($b, 'note', 300, '');
        $shopId = $c->shop;
        $now = $this->now();

        $tx = $this->db()->tx(function (Db $d) use ($c, $tokenId, $gross, $method, $note, $shopId, $now): array {
            $tok = $d->one('SELECT * FROM shop_tokens WHERE id = ? FOR UPDATE', [$tokenId]);
            if ($tok === null) {
                throw new ApiException(404, 'invalid_code', 'Kod bulunamadı.');
            }
            if ($tok['used'] === true || $d->value('SELECT 1 FROM shop_transactions WHERE id = ?', [$tokenId]) !== null) {
                throw P3::conflict('code_used', 'Bu kod daha önce kullanıldı.');
            }
            if ((Db::epoch($tok['created_at']) ?? 0) <= $now - self::TOKEN_TTL) {
                throw P3::conflict('code_expired', 'Kodun süresi doldu. Misafirden yeni kod isteyin.');
            }
            $shop = $d->one('SELECT * FROM shops WHERE id = ?', [$shopId]);
            if ($shop === null || $shop['is_active'] !== true) {
                throw P3::conflict('shop_inactive', 'Dükkan aktif değil.');
            }
            if ($shop['agency_id'] !== null && ($tok['agency_id'] === null || $shop['agency_id'] !== $tok['agency_id'])) {
                throw new ApiException(403, 'shop_not_allowed', 'Bu misafirin acentesi bu dükkanla anlaşmalı değil.');
            }
            $guestAgency = $tok['agency_id'];
            // Puan bakiyesi ve kupon tek kullanımı için misafir satırı kilitlenir.
            $d->one('SELECT id FROM users WHERE id = ? FOR UPDATE', [$tok['guest_uid']]);

            $coupon = null;
            if ($tok['coupon_id'] !== null) {
                $coupon = $d->one('SELECT * FROM coupons WHERE id = ? FOR UPDATE', [$tok['coupon_id']]);
                if ($coupon === null) {
                    throw new ApiException(409, 'coupon_invalid', 'Kupon bulunamadı.', ['reason' => 'not_found']);
                }
                $problem = CouponRules::problem($coupon, $now, $guestAgency, $shopId);
                if ($problem === null && $gross < P3::dbCents($coupon['min_spend'])) {
                    $problem = 'min_spend';
                }
                if ($problem !== null) {
                    throw new ApiException(409, 'coupon_invalid', 'Kupon bu işlemde kullanılamıyor.', ['reason' => $problem]);
                }
                if ($d->value('SELECT 1 FROM coupon_redemptions WHERE coupon_id = ? AND guest_uid = ?', [$coupon['id'], $tok['guest_uid']]) !== null) {
                    throw new ApiException(409, 'coupon_invalid', 'Misafir bu kuponu daha önce kullandı.', ['reason' => 'already_used']);
                }
            }
            $calc = CouponRules::calculate($gross, (float)$shop['discount_percent'], $method, $coupon);
            if ($coupon !== null && $calc['coupon'] <= 0) {
                throw new ApiException(409, 'coupon_invalid', 'Kupon bu tutarda indirim sağlamıyor.', ['reason' => 'zero']);
            }
            if ($method === 'puan') {
                $bal = self::balance($d, $tok['guest_uid']);
                if ($calc['points_spent'] > $bal) {
                    throw new ApiException(409, 'insufficient_points', 'Puan bakiyesi yetersiz.', ['balance' => $bal, 'needed' => $calc['points_spent']]);
                }
            }
            $guestName = $tok['guest_name'] ?? '';
            $d->exec(
                'INSERT INTO shop_transactions (id, shop_id, shop_name, shop_agency_id, cashier_uid, guest_uid, guest_name, guest_agency_id,
                    payment_method, amount_gross, discount_percent, discount_amount, commission_percent, coupon_id, coupon_discount,
                    amount_net, points_spent, points_earned, note, status, created_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, \'ok\', ?)',
                [$tokenId, $shopId, $shop['name'], $shop['agency_id'], $c->uid, $tok['guest_uid'], $guestName, $guestAgency,
                 $method, P3::money($gross), (string)$shop['discount_percent'], P3::money($calc['discount']), (string)$shop['commission_percent'],
                 $coupon['id'] ?? null, P3::money($calc['coupon']), P3::money($calc['payable']), $calc['points_spent'], $calc['points_earned'],
                 $note, Db::ts($now)]
            );
            if ($coupon !== null) {
                $d->exec('INSERT INTO coupon_redemptions (coupon_id, guest_uid, tx_id, shop_id, discount, created_at) VALUES (?, ?, ?, ?, ?, ?)',
                    [$coupon['id'], $tok['guest_uid'], $tokenId, $shopId, P3::money($calc['coupon']), Db::ts($now)]);
                $d->exec('UPDATE coupons SET used_count = used_count + 1, last_tx_id = ?, updated_at = ? WHERE id = ?', [$tokenId, Db::ts($now), $coupon['id']]);
            }
            $d->exec('UPDATE shop_tokens SET used = true, used_by_shop = ?, used_by_shop_name = ?, used_at = ? WHERE id = ?',
                [$shopId, $shop['name'], Db::ts($now), $tokenId]);
            RtEvents::publish($d, 'user:' . $tok['guest_uid'], 'shop_tx_created', $tokenId);
            RtEvents::publish($d, 'esnaf:' . $shopId, 'shop_tx_created', $tokenId);
            return $d->one('SELECT * FROM shop_transactions WHERE id = ?', [$tokenId]);
        });
        $this->s->audit()->record($c->actor(), 'shop_tx_create', 'shop_transaction', $tokenId, [
            'shop_id' => $shopId, 'amount_gross' => P3::num($tx['amount_gross']), 'amount_net' => P3::num($tx['amount_net']),
            'payment_method' => $tx['payment_method'], 'coupon_id' => $tx['coupon_id'] ?? '',
        ]);
        return self::txDto($tx);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function cancel(Ctx $c, string $id, array $b): array
    {
        Json::only($b, ['reason', 'alarm_id']);
        $reason = P3::str($b, 'reason', 300, null, 1);
        $alarm = P3::str($b, 'alarm_id', 200, '');
        Policy::require($c->isSuper() || ($c->role === 'esnaf' && $c->shop !== null));
        $now = $this->now();
        $tx = $this->db()->tx(function (Db $d) use ($c, $id, $reason, $now): array {
            $t = $d->one('SELECT * FROM shop_transactions WHERE id = ? FOR UPDATE', [$id]);
            if ($t === null || (!$c->isSuper() && $t['shop_id'] !== $c->shop)) {
                throw P3::notFound('İşlem bulunamadı.');
            }
            if ($t['status'] !== 'ok') {
                throw P3::conflict('already_cancelled', 'İşlem zaten iptal edilmiş.');
            }
            if (!$c->isSuper() && $now >= (Db::epoch($t['created_at']) ?? 0) + self::CANCEL_WINDOW) {
                throw new ApiException(403, 'cancel_window_closed', 'İşlem 24 saatten eski; iptal için merkezle iletişime geçin.');
            }
            $d->exec('UPDATE shop_transactions SET status = \'iptal\', cancel_reason = ?, cancelled_at = ? WHERE id = ?', [$reason, Db::ts($now), $id]);
            RtEvents::publish($d, 'user:' . $t['guest_uid'], 'shop_tx_cancelled', $id);
            RtEvents::publish($d, 'esnaf:' . $t['shop_id'], 'shop_tx_cancelled', $id);
            return $d->one('SELECT * FROM shop_transactions WHERE id = ?', [$id]);
        });
        $this->s->audit()->record($c->actor(), 'shop_tx_cancel', 'shop_transaction', $id, array_filter([
            'shop_id' => $tx['shop_id'], 'reason' => $reason, 'alarm_id' => $alarm, 'amount_net' => P3::num($tx['amount_net']),
        ], static fn($v) => $v !== ''));
        return self::txDto($tx);
    }

    /** @return array<string,mixed> */
    public function getTransaction(Ctx $c, string $id): array
    {
        $t = $this->db()->one('SELECT * FROM shop_transactions WHERE id = ?', [$id]);
        if ($t === null || !($t['guest_uid'] === $c->uid || ($c->shop !== null && $t['shop_id'] === $c->shop) || P3::superOrFinance($c))) {
            throw P3::notFound('İşlem bulunamadı.');
        }
        return self::txDto($t);
    }

    /**
     * Liste: esnaf yalnız kendi dükkanı, misafir yalnız kendisi (filtreler SQL'e gömülü), süper/muhasebe
     * isteğe bağlı süzgeçlerle. ?shop_id ?guest_uid ?guest_agency_id ?status ?from ?to ?before ?limit
     * @return list<array<string,mixed>>
     */
    public function listTransactions(Ctx $c, Request $q): array
    {
        $w = [];
        $p = [];
        if (P3::superOrFinance($c)) {
            foreach (['shop_id', 'guest_uid', 'guest_agency_id'] as $k) {
                $v = P3::qStr($q, $k);
                if ($v !== null) {
                    $w[] = "$k = ?";
                    $p[] = $v;
                }
            }
            $max = 5000;
        } elseif ($c->role === 'esnaf' && $c->shop !== null) {
            $w[] = 'shop_id = ?';
            $p[] = $c->shop;
            $max = 1000;
        } elseif ($c->isAgencyAdmin() && $c->agency !== null) {
            // Acente yöneticisi: yalnız kendi acentesinin misafirlerinin harcamaları (esnaf raporu).
            $w[] = 'guest_agency_id = ?';
            $p[] = $c->agency;
            $max = 1000;
        } else {
            $w[] = 'guest_uid = ?';
            $p[] = $c->uid;
            $max = 500;
        }
        $st = P3::qStr($q, 'status');
        if ($st !== null) {
            if (!in_array($st, ['ok', 'iptal'], true)) {
                throw P3::bad('Geçersiz durum.');
            }
            $w[] = 'status = ?';
            $p[] = $st;
        }
        foreach (['from' => '>=', 'to' => '<', 'before' => '<'] as $k => $op) {
            $t = P3::qTime($q, $k);
            if ($t !== null) {
                $w[] = "created_at $op ?";
                $p[] = $t;
            }
        }
        $limit = P3::limit($q, min(300, $max), $max);
        $rows = $this->db()->all('SELECT * FROM shop_transactions WHERE ' . implode(' AND ', $w) . " ORDER BY created_at DESC, id DESC LIMIT $limit", $p);
        return array_map([self::class, 'txDto'], $rows);
    }

    // ------------------------------------------------------------------ cüzdan
    /** @return array<string,mixed> */
    public function wallet(Ctx $c, Request $q): array
    {
        $d = $this->db();
        $limit = P3::limit($q, 200, 500);
        $tx = $d->all("SELECT * FROM shop_transactions WHERE guest_uid = ? ORDER BY created_at DESC, id DESC LIMIT $limit", [$c->uid]);
        $adj = $d->all('SELECT * FROM point_adjustments WHERE guest_uid = ? ORDER BY created_at DESC, id DESC LIMIT 500', [$c->uid]);
        $rev = $d->all('SELECT * FROM shop_reviews WHERE guest_uid = ? ORDER BY created_at DESC LIMIT 500', [$c->uid]);
        return [
            'balance' => self::balance($d, $c->uid),
            'transactions' => array_map([self::class, 'txDto'], $tx),
            'adjustments' => array_map([self::class, 'adjustmentDto'], $adj),
            'reviews' => array_map([self::class, 'reviewDto'], $rev),
        ];
    }

    /** Misafirin şu an kullanabileceği kuponlar (aktif, acentesine açık, tarih içinde, tükenmemiş, kullanmadığı). @return list<array<string,mixed>> */
    public function usableCoupons(Ctx $c, Request $q): array
    {
        $shop = P3::qStr($q, 'shop_id');
        $now = $this->now();
        $rows = $this->db()->all(
            'SELECT c.* FROM coupons c
              WHERE c.active AND (c.agency_id IS NULL OR c.agency_id = ?)
                AND c.valid_from <= ? AND c.valid_until >= ? AND (c.max_uses = 0 OR c.used_count < c.max_uses)
                AND NOT EXISTS (SELECT 1 FROM coupon_redemptions r WHERE r.coupon_id = c.id AND r.guest_uid = ?)
                AND (?::text IS NULL OR c.shop_id IS NULL OR c.shop_id = ?)
              ORDER BY c.valid_until, c.id LIMIT 200',
            [$c->agency, Db::ts($now), Db::ts($now), $c->uid, $shop, $shop]
        );
        return array_map([CouponRules::class, 'dto'], $rows);
    }

    // ------------------------------------------------------------------ değerlendirme
    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function createReview(Ctx $c, array $b): array
    {
        Json::only($b, ['tx_id', 'rating', 'comment', 'complaint', 'shop_id', 'guest_uid', 'guest_agency_id', 'created_at']);
        $txId = P3::id($b['tx_id'] ?? null, 'tx_id');
        $rating = P3::int($b, 'rating', 1, 5);
        if ($rating === null) {
            throw P3::bad('Eksik alan: rating.');
        }
        $comment = P3::str($b, 'comment', 500, '');
        $complaint = P3::bool($b, 'complaint', false);
        $now = $this->now();
        $row = $this->db()->tx(function (Db $d) use ($c, $txId, $rating, $comment, $complaint, $now): array {
            $t = $d->one('SELECT * FROM shop_transactions WHERE id = ?', [$txId]);
            if ($t === null || $t['guest_uid'] !== $c->uid) {
                throw P3::notFound('İşlem bulunamadı.');
            }
            if ($t['status'] !== 'ok') {
                throw P3::conflict('tx_cancelled', 'İptal edilen alışveriş değerlendirilemez.');
            }
            $n = $d->exec('INSERT INTO shop_reviews (tx_id, shop_id, guest_uid, guest_agency_id, rating, comment, complaint, created_at)
                           VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (tx_id) DO NOTHING',
                [$txId, $t['shop_id'], $c->uid, $t['guest_agency_id'], $rating, $comment, $complaint, Db::ts($now)]);
            if ($n === 0) {
                throw P3::conflict('already_reviewed', 'Bu alışveriş zaten değerlendirildi.');
            }
            RtEvents::publish($d, 'esnaf:' . $t['shop_id'], 'shop_review_created', $txId);
            RtEvents::publish($d, 'user:' . $c->uid, 'shop_review_created', $txId);
            return $d->one('SELECT * FROM shop_reviews WHERE tx_id = ?', [$txId]);
        });
        return self::reviewDto($row);
    }

    /** ?shop_id (süper/muhasebe), esnaf kendi dükkanı, diğerleri kendi değerlendirmeleri. @return list<array<string,mixed>> */
    public function listReviews(Ctx $c, Request $q): array
    {
        $limit = P3::limit($q, 300, 1000);
        if (P3::superOrFinance($c)) {
            $shop = P3::qStr($q, 'shop_id');
            $rows = $shop === null
                ? $this->db()->all("SELECT * FROM shop_reviews ORDER BY created_at DESC LIMIT $limit")
                : $this->db()->all("SELECT * FROM shop_reviews WHERE shop_id = ? ORDER BY created_at DESC LIMIT $limit", [$shop]);
        } elseif ($c->role === 'esnaf' && $c->shop !== null) {
            $rows = $this->db()->all("SELECT * FROM shop_reviews WHERE shop_id = ? ORDER BY created_at DESC LIMIT $limit", [$c->shop]);
        } else {
            $rows = $this->db()->all("SELECT * FROM shop_reviews WHERE guest_uid = ? ORDER BY created_at DESC LIMIT $limit", [$c->uid]);
        }
        return array_map([self::class, 'reviewDto'], $rows);
    }

    public function deleteReview(Ctx $c, string $txId): void
    {
        Policy::require($c->isSuper());
        $r = $this->db()->one('DELETE FROM shop_reviews WHERE tx_id = ? RETURNING shop_id, rating, complaint', [$txId]);
        if ($r === null) {
            throw P3::notFound('Değerlendirme bulunamadı.');
        }
        $this->s->audit()->record($c->actor(), 'review_delete', 'shop_review', $txId, ['shop_id' => $r['shop_id'], 'rating' => (int)$r['rating']]);
    }
}
