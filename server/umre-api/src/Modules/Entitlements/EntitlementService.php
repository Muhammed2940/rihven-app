<?php
declare(strict_types=1);

namespace UmreApi\Modules\Entitlements;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/**
 * Bireysel paket hakkı (`entitlements`) ve mağaza satın almaları (`purchases`).
 * Umre/Aile hakkını yalnız sunucu yazar (mağaza doğrulaması). Kullanıcı yalnız Full talebi açar/geri çeker.
 * Yönetim: süper admin yazar; süper + muhasebe okur.
 */
final class EntitlementService
{
    private const PLAN_KEYS = ['mekke_start', 'mekke_end', 'medine_start', 'medine_end', 'mekke_hotel', 'medine_hotel'];

    public function __construct(private Services $s, private StoreVerifier $store)
    {
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r, int $now): array
    {
        $until = Db::epoch($r['paid_until']) ?? 0;
        $o = [
            'uid' => $r['user_id'],
            'paket' => $r['paket'],
            'status' => $r['status'],
            'paid_until' => Db::iso($r['paid_until']),
            'source' => $r['source'],
            'active' => $r['status'] === 'active' && $until > $now,
            'approved_by' => $r['approved_by'] ?? null,
            'approved_at' => Db::iso($r['approved_at'] ?? null),
            'updated_at' => Db::iso($r['updated_at'] ?? null),
        ];
        $plan = is_string($r['plan'] ?? null) ? json_decode($r['plan'], true) : null;
        foreach (self::PLAN_KEYS as $k) {
            $o[$k] = is_array($plan) ? ($plan[$k] ?? null) : null;
        }
        if (array_key_exists('user_name', $r)) {
            $o['name'] = (string)($r['user_name'] ?? '');
            $o['email'] = (string)($r['email'] ?? '');
        }
        return $o;
    }

    /** @return array<string,mixed>|null */
    public function ofUser(string $uid): ?array
    {
        $r = $this->s->db()->one('SELECT *, plan::text AS plan FROM entitlements WHERE user_id = ?', [$uid]);
        return $r === null ? null : self::dto($r, $this->now());
    }

    private static function requireIndividual(Ctx $c): void
    {
        if ($c->kind !== 'bireysel') {
            throw new ApiException(403, 'not_individual', 'Paketler yalnız bireysel hesaplar içindir.');
        }
    }

    // ---------------------------------------------------------------- kullanıcı

    /** POST /v1/entitlements/full-request: yalnız geçerli hak yokken; 30 gün "onay bekliyor". */
    public function requestFull(Ctx $c): array
    {
        self::requireIndividual($c);
        $now = $this->now();
        $row = $this->s->db()->tx(function (Db $d) use ($c, $now): array {
            $cur = $d->one('SELECT * FROM entitlements WHERE user_id = ? FOR UPDATE', [$c->uid]);
            if ($cur !== null && ($cur['paket'] === 'full' || ($cur['status'] === 'active' && (Db::epoch($cur['paid_until']) ?? 0) > $now))) {
                throw new ApiException(409, 'entitlement_exists', 'Zaten bir paketiniz ya da bekleyen talebiniz var.');
            }
            $d->exec('DELETE FROM entitlements WHERE user_id = ?', [$c->uid]);
            return (array)$d->one(
                "INSERT INTO entitlements (user_id, paket, status, paid_until, source, updated_at)
                 VALUES (?, 'full', 'pending_approval', ?, 'request', ?) RETURNING *, plan::text AS plan",
                [$c->uid, Db::ts($now + 30 * 86400), Db::ts($now)]
            );
        });
        return self::dto($row, $now);
    }

    /** DELETE /v1/entitlements/full-request: yalnız onay bekleyen Full. */
    public function cancelFull(Ctx $c): void
    {
        self::requireIndividual($c);
        $n = $this->s->db()->exec("DELETE FROM entitlements WHERE user_id = ? AND paket = 'full' AND status = 'pending_approval'", [$c->uid]);
        if ($n === 0) {
            throw new ApiException(409, 'not_pending', 'Geri çekilecek bekleyen talep yok.');
        }
    }

    /**
     * POST /v1/purchases/verify {platform: android|ios, product_id, purchase_token | transaction_id}
     * → {paket, paid_until, already}. Aynı satın alma ikinci kez hak doğurmaz; başka hesaba 409.
     * @param array<string,mixed> $b
     * @return array{0:int,1:array<string,mixed>}
     */
    public function verifyPurchase(Ctx $c, array $b): array
    {
        self::requireIndividual($c);
        $this->s->throttle('purchase:' . $c->uid, 30, 3600);
        $platform = In::str($b, 'platform', 10);
        $product = In::str($b, 'product_id', 80);
        if (!isset(StoreRules::PRODUCTS[$product])) {
            throw new ApiException(400, 'unknown_product', 'Bilinmeyen ürün.');
        }
        if ($platform === 'android') {
            $token = In::str($b, 'purchase_token', 2000);
        } elseif ($platform === 'ios') {
            $token = In::str($b, 'transaction_id', 200);
        } else {
            throw In::bad('platform android ya da ios olmalı.');
        }
        if (!$this->store->configured($platform)) {
            throw new ApiException(503, 'not_configured', 'Mağaza doğrulaması yapılandırılmadı.');
        }
        $v = $this->store->verify($platform, $product, $token, $c->uid);
        if ($v['status'] === 'pending') {
            return [202, ['error' => 'pending', 'message' => 'Ödeme bekleniyor.']];
        }
        if ($v['status'] !== 'ok') {
            throw new ApiException($v['status'] === 'not_found' ? 404 : 403, $v['status'], 'Satın alma doğrulanamadı.');
        }
        $plat = $platform === 'ios' ? 'app_store' : 'google_play';
        $pid = StoreRules::purchaseId($platform, (string)$v['store_id']);
        $now = $this->now();
        $res = $this->s->db()->tx(function (Db $d) use ($c, $pid, $plat, $product, $v, $now): array {
            $cur = $d->one('SELECT * FROM entitlements WHERE user_id = ? FOR UPDATE', [$c->uid]);
            $prev = $d->one('SELECT user_id FROM purchases WHERE id = ?', [$pid]);
            if ($prev !== null) {
                if ($prev['user_id'] !== $c->uid) {
                    throw new ApiException(409, 'used_by_other', 'Bu satın alma başka bir hesapta kullanıldı.');
                }
                return ['paket' => $cur['paket'] ?? '', 'paid_until' => Db::iso($cur['paid_until'] ?? null), 'already' => true];
            }
            $next = StoreRules::next($cur === null ? null : [
                'paket' => (string)$cur['paket'], 'status' => (string)$cur['status'], 'paid_until' => (int)Db::epoch($cur['paid_until']),
            ], $product, $now);
            if (!$next['ok']) {
                throw new ApiException(409, $next['reason'], 'Bu satın alma paketinize eklenemedi.');
            }
            $d->exec(
                'INSERT INTO purchases (id, user_id, platform, product_id, order_id, paket, purchased_at, expires_at, raw, created_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?::jsonb, ?)',
                [$pid, $c->uid, $plat, $product, $v['order_id'] ?? null, $next['paket'],
                 isset($v['purchased_at']) ? Db::ts((int)$v['purchased_at']) : null, Db::ts($next['paid_until']),
                 json_encode($v['raw'] ?? [], JSON_UNESCAPED_UNICODE), Db::ts($now)]
            );
            $d->exec(
                "INSERT INTO entitlements (user_id, paket, status, paid_until, source, updated_at) VALUES (?, ?, 'active', ?, ?, ?)
                 ON CONFLICT (user_id) DO UPDATE SET paket = EXCLUDED.paket, status = 'active', paid_until = EXCLUDED.paid_until,
                   source = EXCLUDED.source, plan = NULL, updated_at = EXCLUDED.updated_at",
                [$c->uid, $next['paket'], Db::ts($next['paid_until']), $plat, Db::ts($now)]
            );
            return ['paket' => $next['paket'], 'paid_until' => Db::iso(Db::ts($next['paid_until'])), 'already' => false];
        });
        return [200, $res];
    }

    // ---------------------------------------------------------------- yönetim

    private static function canRead(Ctx $c): void
    {
        Policy::require($c->isSuper() || $c->is('muhasebe'));
    }

    /** @return list<array<string,mixed>> */
    public function adminList(Ctx $c): array
    {
        self::canRead($c);
        $now = $this->now();
        return array_map(static fn(array $r): array => self::dto($r, $now), $this->s->db()->all(
            'SELECT e.*, e.plan::text AS plan, u.user_name, u.email FROM entitlements e JOIN users u ON u.id = e.user_id
             ORDER BY e.paid_until DESC, e.user_id'
        ));
    }

    /** @return array<string,mixed> */
    public function adminGet(Ctx $c, string $uid): array
    {
        self::canRead($c);
        return $this->ofUser($uid) ?? throw In::notFound('Paket');
    }

    private function target(Db $d, string $uid): array
    {
        $u = $d->one("SELECT id, user_name, account_kind FROM users WHERE id = ? AND deleted_at IS NULL", [$uid]);
        if ($u === null) {
            throw In::notFound('Kullanıcı');
        }
        return $u;
    }

    /** PUT /v1/admin/entitlements/{uid} {paket, days}: elle atama (ödemesiz). */
    public function adminGrant(Ctx $c, string $uid, array $b): array
    {
        Policy::require($c->isSuper());
        $paket = In::str($b, 'paket', 10);
        if (!in_array($paket, ['umre', 'aile', 'full'], true)) {
            throw In::bad('paket umre|aile|full olmalı.');
        }
        $days = In::optInt($b, 'days', 1, 366) ?? throw In::bad('days 1-366 olmalı.');
        $now = $this->now();
        $row = $this->s->db()->tx(function (Db $d) use ($c, $uid, $paket, $days, $now): array {
            $this->target($d, $uid);
            return (array)$d->one(
                "INSERT INTO entitlements (user_id, paket, status, paid_until, source, approved_by, approved_at, updated_at)
                 VALUES (?, ?, 'active', ?, 'admin', ?, ?, ?)
                 ON CONFLICT (user_id) DO UPDATE SET paket = EXCLUDED.paket, status = 'active', paid_until = EXCLUDED.paid_until,
                   source = 'admin', plan = NULL, approved_by = EXCLUDED.approved_by, approved_at = EXCLUDED.approved_at, updated_at = EXCLUDED.updated_at
                 RETURNING *, plan::text AS plan",
                [$uid, $paket, Db::ts($now + $days * 86400), $c->uid, Db::ts($now), Db::ts($now)]
            );
        });
        $this->s->audit()->record($c->actor(), 'entitlement_update', 'entitlement', $uid, ['op' => 'grant', 'paket' => $paket, 'days' => $days]);
        return self::dto($row, $now);
    }

    /**
     * POST /v1/admin/entitlements/{uid}/approve {mekke_start?, mekke_end?, medine_start?, medine_end? (YYYY-MM-DD), mekke_hotel?, medine_hotel?}
     * Full onayı ya da onaylı Full'ün tarihlerini güncelleme. paid_until = son çıkış + 2 gün (ileri olan korunur).
     */
    public function adminApproveFull(Ctx $c, string $uid, array $b): array
    {
        Policy::require($c->isSuper());
        $plan = [];
        foreach (['mekke_start', 'mekke_end', 'medine_start', 'medine_end'] as $k) {
            $v = $b[$k] ?? null;
            if ($v !== null && (!is_string($v) || preg_match('/^\d{4}-\d{2}-\d{2}$/D', $v) !== 1 || strtotime($v . 'T00:00:00Z') === false)) {
                throw In::bad("$k YYYY-AA-GG olmalı.");
            }
            $plan[$k] = $v;
        }
        $plan['mekke_hotel'] = In::optStr($b, 'mekke_hotel', 120) ?? '';
        $plan['medine_hotel'] = In::optStr($b, 'medine_hotel', 120) ?? '';
        $ends = array_values(array_filter([$plan['mekke_end'], $plan['medine_end']]));
        if ($ends === []) {
            throw In::bad('En az bir şehrin çıkış tarihi gerekli.');
        }
        $until = max(array_map(static fn(string $x): int => (int)strtotime($x . 'T00:00:00Z'), $ends)) + 2 * 86400;
        $now = $this->now();
        if ($until <= $now) {
            throw new ApiException(400, 'dates_past', 'Tarihler geçmişte kalıyor.');
        }
        $row = $this->s->db()->tx(function (Db $d) use ($c, $uid, $plan, $until, $now): array {
            $cur = $d->one("SELECT * FROM entitlements WHERE user_id = ? AND paket = 'full' FOR UPDATE", [$uid]);
            if ($cur === null) {
                throw new ApiException(404, 'package_gone', 'Paket talebi artık yok.');
            }
            $keep = max($until, (int)Db::epoch($cur['paid_until']));
            return (array)$d->one(
                "UPDATE entitlements SET status = 'active', paid_until = ?, plan = ?::jsonb, approved_by = ?, approved_at = ?, updated_at = ?
                 WHERE user_id = ? RETURNING *, plan::text AS plan",
                [Db::ts($cur['status'] === 'active' ? $keep : $until), json_encode($plan), $c->uid, Db::ts($now), Db::ts($now), $uid]
            );
        });
        $this->s->audit()->record($c->actor(), 'entitlement_update', 'entitlement', $uid, ['op' => 'approve', 'paket' => 'full'] + $plan);
        return self::dto($row, $now);
    }

    /** POST /v1/admin/entitlements/{uid}/extend {days?=30}: bitmişse bugünden, sürüyorsa bitişten. */
    public function adminExtend(Ctx $c, string $uid, array $b): array
    {
        Policy::require($c->isSuper());
        $days = In::optInt($b, 'days', 1, 366) ?? 30;
        $now = $this->now();
        $row = $this->s->db()->tx(function (Db $d) use ($uid, $days, $now): array {
            $cur = $d->one('SELECT * FROM entitlements WHERE user_id = ? FOR UPDATE', [$uid]);
            if ($cur === null) {
                throw new ApiException(404, 'package_gone', 'Paket artık yok.');
            }
            $base = max($now, (int)Db::epoch($cur['paid_until']));
            return (array)$d->one('UPDATE entitlements SET paid_until = ?, updated_at = ? WHERE user_id = ? RETURNING *, plan::text AS plan',
                [Db::ts($base + $days * 86400), Db::ts($now), $uid]);
        });
        $this->s->audit()->record($c->actor(), 'entitlement_update', 'entitlement', $uid, ['op' => 'extend', 'days' => $days]);
        return self::dto($row, $now);
    }

    /** DELETE /v1/admin/entitlements/{uid}: kullanıcı ücretsiz plana döner. */
    public function adminRevoke(Ctx $c, string $uid): void
    {
        Policy::require($c->isSuper());
        if ($this->s->db()->exec('DELETE FROM entitlements WHERE user_id = ?', [$uid]) === 0) {
            throw new ApiException(404, 'package_gone', 'Paket artık yok.');
        }
        $this->s->audit()->record($c->actor(), 'entitlement_update', 'entitlement', $uid, ['op' => 'revoke']);
    }
}
