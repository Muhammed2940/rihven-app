<?php
declare(strict_types=1);

namespace UmreApi\Modules\Coupons;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Esnaf\EsnafService;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Shops\P3;
use UmreApi\Request;
use UmreApi\Services;

/**
 * Kuponlar (`coupons`, `coupon_redemptions`) ve elle puan hareketleri (`point_adjustments`).
 * Kurallar: kuponu süper admin yönetir; okuma süper/muhasebe/esnaf, misafir yalnız aktif ve acentesine
 * uygun olanları. Puan hareketini süper admin yazar; geri alma ters işaretli yeni kayıt + asılda reverted
 * (tek işlem; reverts_id tekil olduğundan bir hareket iki kez geri alınamaz).
 */
final class CouponService
{
    private const FIELDS = ['code', 'title', 'description', 'type', 'value', 'min_spend', 'max_discount', 'max_uses',
        'agency_id', 'shop_id', 'active', 'valid_from', 'valid_until'];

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

    // ------------------------------------------------------------------ kupon
    /** @return list<array<string,mixed>> */
    public function list(Ctx $c): array
    {
        if (P3::superOrFinance($c) || $c->role === 'esnaf') {
            $rows = $this->db()->all('SELECT * FROM coupons ORDER BY created_at DESC, id LIMIT 1000');
        } else {
            $rows = $this->db()->all('SELECT * FROM coupons WHERE active AND (agency_id IS NULL OR agency_id = ?) ORDER BY valid_until, id LIMIT 500', [$c->agency]);
        }
        return array_map([CouponRules::class, 'dto'], $rows);
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $code): array
    {
        $r = $this->db()->one('SELECT * FROM coupons WHERE id = ?', [strtoupper($code)]);
        $ok = $r !== null && (P3::superOrFinance($c) || $c->role === 'esnaf'
            || ($r['active'] === true && ($r['agency_id'] === null || $r['agency_id'] === $c->agency)));
        if (!$ok) {
            throw P3::notFound('Kupon bulunamadı.');
        }
        return CouponRules::dto($r);
    }

    private static function time(array $b, string $k): ?string
    {
        if (!array_key_exists($k, $b)) {
            return null;
        }
        $t = is_string($b[$k]) && strlen($b[$k]) <= 40 ? strtotime($b[$k]) : false;
        if ($t === false) {
            throw P3::bad("Geçersiz tarih: $k.");
        }
        return Db::ts($t);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> sütun => değer */
    private function clean(array $b, bool $create): array
    {
        $o = [];
        if (array_key_exists('title', $b)) {
            $o['title'] = P3::str($b, 'title', 120, null, 1);
        }
        if (array_key_exists('description', $b)) {
            $o['description'] = P3::str($b, 'description', 500, '');
        }
        if (array_key_exists('type', $b)) {
            // Uygulama sabit tutarı 'fixed' diye gönderir; saklanan ad 'amount'.
            $tur = $b['type'] === 'fixed' ? 'amount' : $b['type'];
            if (!in_array($tur, ['percent', 'amount'], true)) {
                throw P3::bad('Geçersiz kupon türü.');
            }
            $o['type'] = $tur;
        }
        foreach (['value' => [1, 10_000_000], 'min_spend' => [0, 10_000_000], 'max_discount' => [0, 10_000_000]] as $k => [$min, $max]) {
            if (array_key_exists($k, $b)) {
                $o[$k] = P3::money(P3::cents($b[$k], $k, $min, $max));
            }
        }
        if (array_key_exists('max_uses', $b)) {
            $o['max_uses'] = P3::int($b, 'max_uses', 0, 10_000_000);
        }
        foreach (['agency_id', 'shop_id'] as $k) {
            if (array_key_exists($k, $b)) {
                $o[$k] = P3::allIn($b[$k], $k);
                $tbl = $k === 'agency_id' ? 'agencies' : 'shops';
                if ($o[$k] !== null && $this->db()->value("SELECT 1 FROM $tbl WHERE id = ?", [$o[$k]]) === null) {
                    throw P3::bad($k === 'agency_id' ? 'Acente bulunamadı.' : 'Dükkan bulunamadı.');
                }
            }
        }
        if (array_key_exists('active', $b)) {
            $o['active'] = P3::bool($b, 'active');
        }
        foreach (['valid_from', 'valid_until'] as $k) {
            $t = self::time($b, $k);
            if ($t !== null) {
                $o[$k] = $t;
            }
        }
        if ($create) {
            foreach (['title', 'type', 'value', 'valid_from', 'valid_until'] as $k) {
                if (!isset($o[$k])) {
                    throw P3::bad("Eksik alan: $k.");
                }
            }
        }
        return $o;
    }

    private static function constraintError(\PDOException $e): ?ApiException
    {
        return match (Db::sqlState($e)) {
            '23505' => P3::conflict('conflict', 'Bu kupon kodu zaten var.'),
            '23514' => P3::bad('Kupon değerleri tutarsız (yüzde ≤ 100, bitiş > başlangıç, kullanım sınırı ≥ kullanılan).'),
            '23503' => P3::conflict('conflict', 'Kullanılmış kupon silinemez; pasif yapın.'),
            default => null,
        };
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, self::FIELDS);
        $code = strtoupper(P3::str($b, 'code', 40, null, 3) ?? '');
        if (preg_match('/^[A-Z0-9_-]{3,40}$/D', $code) !== 1) {
            throw P3::bad('Kupon kodu 3-40 karakter: harf, rakam, - ve _.');
        }
        unset($b['code']);
        $v = $this->clean($b, true) + ['id' => $code, 'created_by' => $c->uid, 'created_at' => Db::ts($this->now()), 'updated_at' => Db::ts($this->now())];
        $cols = array_keys($v);
        try {
            $this->db()->exec('INSERT INTO coupons (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')', array_values($v));
        } catch (\PDOException $e) {
            throw self::constraintError($e) ?? $e;
        }
        $this->s->audit()->record($c->actor(), 'coupon_create', 'coupon', $code, ['type' => $v['type'], 'value' => $v['value'], 'max_uses' => $v['max_uses'] ?? 0]);
        return $this->get($c, $code);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $code, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, array_values(array_diff(self::FIELDS, ['code'])));
        $code = strtoupper($code);
        $v = $this->clean($b, false);
        if ($v === []) {
            return $this->get($c, $code);
        }
        $v['updated_at'] = Db::ts($this->now());
        $set = implode(', ', array_map(static fn($k) => "$k = ?", array_keys($v)));
        try {
            $n = $this->db()->exec("UPDATE coupons SET $set WHERE id = ?", [...array_values($v), $code]);
        } catch (\PDOException $e) {
            throw self::constraintError($e) ?? $e;
        }
        if ($n === 0) {
            throw P3::notFound('Kupon bulunamadı.');
        }
        $action = array_keys($v) === ['active', 'updated_at'] ? 'coupon_toggle' : 'coupon_update';
        $this->s->audit()->record($c->actor(), $action, 'coupon', $code, ['fields' => array_values(array_diff(array_keys($v), ['updated_at']))] + (isset($v['active']) ? ['active' => $v['active']] : []));
        return $this->get($c, $code);
    }

    public function delete(Ctx $c, string $code): void
    {
        Policy::require($c->isSuper());
        $code = strtoupper($code);
        try {
            $n = $this->db()->exec('DELETE FROM coupons WHERE id = ?', [$code]);
        } catch (\PDOException $e) {
            throw self::constraintError($e) ?? $e;
        }
        if ($n === 0) {
            throw P3::notFound('Kupon bulunamadı.');
        }
        $this->s->audit()->record($c->actor(), 'coupon_delete', 'coupon', $code);
    }

    /** Kupon kullanımları (işlem özetiyle). ?coupon_id @return list<array<string,mixed>> */
    public function redemptions(Ctx $c, Request $q): array
    {
        Policy::require(P3::superOrFinance($c));
        $code = P3::qStr($q, 'coupon_id');
        $limit = P3::limit($q, 1000, 5000);
        $rows = $this->db()->all(
            'SELECT r.*, t.amount_gross, t.amount_net, t.status, t.shop_name, t.guest_name
               FROM coupon_redemptions r LEFT JOIN shop_transactions t ON t.id = r.tx_id
              WHERE (?::text IS NULL OR r.coupon_id = ?) ORDER BY r.created_at DESC LIMIT ' . $limit,
            [$code === null ? null : strtoupper($code), $code === null ? null : strtoupper($code)]
        );
        return array_map(static fn($r) => [
            'id' => $r['coupon_id'] . '_' . $r['guest_uid'],
            'coupon_id' => $r['coupon_id'],
            'guest_uid' => $r['guest_uid'],
            'shop_id' => $r['shop_id'] ?? '',
            'tx_id' => $r['tx_id'],
            'discount' => P3::num($r['discount']),
            'created_at' => Db::iso($r['created_at']),
            'tx' => $r['status'] === null ? null : [
                'amount_gross' => P3::num($r['amount_gross']), 'amount_net' => P3::num($r['amount_net']),
                'status' => $r['status'], 'shop_name' => $r['shop_name'] ?? '', 'guest_name' => $r['guest_name'] ?? '',
            ],
        ], $rows);
    }

    // ------------------------------------------------------------------ puan hareketleri
    /** ?guest_uid ?from ?limit (süper/muhasebe). @return list<array<string,mixed>> */
    public function adjustments(Ctx $c, Request $q): array
    {
        Policy::require(P3::superOrFinance($c));
        $w = ['true'];
        $p = [];
        $g = P3::qStr($q, 'guest_uid');
        if ($g !== null) {
            $w[] = 'guest_uid = ?';
            $p[] = $g;
        }
        $from = P3::qTime($q, 'from');
        if ($from !== null) {
            $w[] = 'created_at >= ?';
            $p[] = $from;
        }
        $limit = P3::limit($q, 1000, 5000);
        return array_map([EsnafService::class, 'adjustmentDto'],
            $this->db()->all('SELECT * FROM point_adjustments WHERE ' . implode(' AND ', $w) . " ORDER BY created_at DESC, id LIMIT $limit", $p));
    }

    /** @return array<string,mixed> users satırı (misafir) */
    private function guest(Db $d, string $uid): array
    {
        $u = $d->one('SELECT id, user_name, agency_id, user_type FROM users WHERE id = ? AND deleted_at IS NULL FOR UPDATE', [$uid]);
        if ($u === null || $u['user_type'] !== 'misafir') {
            throw P3::bad('Misafir bulunamadı: ' . $uid);
        }
        return $u;
    }

    private function insertAdj(Db $d, array $u, int $points, string $reason, ?string $batch, ?string $reverts, string $by): string
    {
        $id = P3::newId(10);
        $d->exec('INSERT INTO point_adjustments (id, guest_uid, guest_name, guest_agency_id, points, reason, batch_id, reverts_id, created_by, created_at)
                  VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [$id, $u['id'], $u['user_name'], $u['agency_id'], $points, $reason, $batch, $reverts, $by, Db::ts($this->now())]);
        RtEvents::publish($d, 'user:' . $u['id'], 'points_adjusted', $id);
        return $id;
    }

    private static function points(array $b): int
    {
        $p = P3::int($b, 'points', -100000, 100000);
        if ($p === null || $p === 0) {
            throw P3::bad('Puan 0 olamaz (-100000..100000).');
        }
        return $p;
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function adjust(Ctx $c, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['guest_uid', 'points', 'reason']);
        $uid = P3::id($b['guest_uid'] ?? null, 'guest_uid');
        $points = self::points($b);
        $reason = P3::str($b, 'reason', 200, null, 1);
        $id = $this->db()->tx(fn(Db $d) => $this->insertAdj($d, $this->guest($d, $uid), $points, (string)$reason, null, null, $c->uid));
        $this->s->audit()->record($c->actor(), 'points_adjust', 'user', $uid, ['points' => $points, 'reason' => $reason, 'adjustment_id' => $id]);
        return EsnafService::adjustmentDto($this->db()->one('SELECT * FROM point_adjustments WHERE id = ?', [$id]));
    }

    /** Toplu puan: aynı batch_id ile, tek işlem (biri hatalıysa hiçbiri yazılmaz). @param array<string,mixed> $b @return array<string,mixed> */
    public function bulk(Ctx $c, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['guest_uids', 'points', 'reason']);
        $uids = $b['guest_uids'] ?? null;
        if (!is_array($uids) || !array_is_list($uids) || $uids === [] || count($uids) > 1000) {
            throw P3::bad('guest_uids 1-1000 elemanlı dizi olmalı.');
        }
        $uids = array_values(array_unique(array_map(static fn($u) => P3::id($u, 'guest_uids'), $uids)));
        $points = self::points($b);
        $reason = (string)P3::str($b, 'reason', 200, null, 1);
        $batch = P3::newId(8);
        $aid = $this->s->audit()->start($c->actor(), 'points_bulk', 'point_batch', $batch, '', ['count' => count($uids), 'points' => $points, 'reason' => $reason]);
        try {
            $this->db()->tx(function (Db $d) use ($uids, $points, $reason, $batch, $c): void {
                sort($uids); // sabit kilit sırası: kilitlenme yok
                foreach ($uids as $u) {
                    $this->insertAdj($d, $this->guest($d, $u), $points, $reason, $batch, null, $c->uid);
                }
            });
            $this->s->audit()->finish($aid, ['status' => 'ok']);
        } catch (\Throwable $e) {
            $this->s->audit()->finish($aid, ['status' => 'failed', 'details' => ['error' => $e->getMessage()]]);
            throw $e;
        }
        return ['batch_id' => $batch, 'count' => count($uids)];
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function revert(Ctx $c, string $id, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['reason']);
        $reason = (string)P3::str($b, 'reason', 200, null, 1);
        try {
            $newId = $this->db()->tx(function (Db $d) use ($id, $reason, $c): string {
                $o = $d->one('SELECT * FROM point_adjustments WHERE id = ? FOR UPDATE', [$id]);
                if ($o === null) {
                    throw P3::notFound('Puan hareketi bulunamadı.');
                }
                if ($o['reverted'] === true || $o['reverts_id'] !== null) {
                    throw P3::conflict('already_reverted', 'Bu hareket zaten geri alınmış (ya da kendisi bir geri almadır).');
                }
                $u = $this->guest($d, $o['guest_uid']);
                $nid = $this->insertAdj($d, $u, -(int)$o['points'], $reason, null, $id, $c->uid);
                $d->exec('UPDATE point_adjustments SET reverted = true, reverted_by_id = ?, reverted_at = ? WHERE id = ?', [$nid, Db::ts($this->now()), $id]);
                return $nid;
            });
        } catch (\PDOException $e) {
            if (Db::isUniqueViolation($e)) {
                throw P3::conflict('already_reverted', 'Bu hareket zaten geri alınmış.');
            }
            throw $e;
        }
        $this->s->audit()->record($c->actor(), 'points_revert', 'point_adjustment', $id, ['revert_id' => $newId, 'reason' => $reason]);
        return EsnafService::adjustmentDto($this->db()->one('SELECT * FROM point_adjustments WHERE id = ?', [$newId]));
    }
}
