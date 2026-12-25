<?php
declare(strict_types=1);

namespace UmreApi\Modules\Finance;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Shops\P3;
use UmreApi\Request;
use UmreApi\Services;

/**
 * Hak ediş dönemleri (`settlements`, id = <shopId>_<YYYY-MM>) ve platform payı ayarı
 * (`platform_settings/finance.platform_share_percent`). Kurallar: settlements süper + muhasebe okur/yazar;
 * platform ayarını yalnız süper admin değiştirir. Tutarlar SQL'de işlemlerden hesaplanır (istemci toplamı yok).
 * Dönem sınırları Türkiye/Suudi saatiyle (+03:00) ayın ilk günü.
 */
final class FinanceService
{
    public const DEFAULT_PLATFORM_PERCENT = 50;
    public const PENDING = 'bekliyor';
    public const PAID = 'odendi';
    private const TZ = '+03:00';

    public function __construct(private Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    /** @return array{0:string,1:string} [başlangıç, bitiş) ISO */
    public static function bounds(string $period): array
    {
        if (preg_match('/^([0-9]{4})-(0[1-9]|1[0-2])$/D', $period, $m) !== 1) {
            throw P3::bad('Dönem YYYY-AA biçiminde olmalı.');
        }
        $y = (int)$m[1];
        $mo = (int)$m[2];
        $from = new \DateTimeImmutable(sprintf('%04d-%02d-01T00:00:00%s', $y, $mo, self::TZ));
        $to = $from->modify('+1 month');
        return [Db::ts($from->getTimestamp()), Db::ts($to->getTimestamp())];
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r): array
    {
        return [
            'id' => $r['id'],
            'shop_id' => $r['shop_id'],
            'shop_name' => $r['shop_name'] ?? '',
            'shop_agency_id' => P3::allOut($r['shop_agency_id']),
            'period' => $r['period'],
            'period_from' => Db::iso($r['period_from']),
            'period_to' => Db::iso($r['period_to']),
            'tx_count' => (int)$r['tx_count'],
            'gross' => P3::num($r['gross']),
            'net' => P3::num($r['net']),
            'discount_total' => P3::num($r['discount_total']),
            'coupon_total' => P3::num($r['coupon_total']),
            'commission_total' => P3::num($r['commission_total']),
            'platform_share_percent' => P3::num($r['platform_share_percent']),
            'platform_share' => P3::num($r['platform_share']),
            'agency_share' => P3::num($r['agency_share']),
            'status' => $r['status'] === 'acik' ? self::PENDING : $r['status'],
            'note' => $r['note'] ?? '',
            'paid_at' => Db::iso($r['paid_at']),
            'paid_by' => $r['paid_by'] ?? '',
            'updated_at' => Db::iso($r['updated_at']),
        ];
    }

    /** @return array{platform_share_percent:int,is_default:bool} */
    public function settings(Ctx $c): array
    {
        Policy::require(P3::superOrFinance($c));
        return $this->platformPercent($this->db());
    }

    /** @return array{platform_share_percent:int,is_default:bool} */
    private function platformPercent(Db $d): array
    {
        $v = $d->value("SELECT data->'platform_share_percent' FROM platform_settings WHERE id = 'finance'");
        $n = is_string($v) && is_numeric($v) ? (int)$v : null;
        return $n === null || $n < 0 || $n > 100
            ? ['platform_share_percent' => self::DEFAULT_PLATFORM_PERCENT, 'is_default' => true]
            : ['platform_share_percent' => $n, 'is_default' => false];
    }

    /** @param array<string,mixed> $b @return array{platform_share_percent:int,is_default:bool} */
    public function setSettings(Ctx $c, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['platform_share_percent']);
        $p = P3::int($b, 'platform_share_percent', 0, 100);
        if ($p === null) {
            throw P3::bad('Eksik alan: platform_share_percent.');
        }
        $prev = $this->platformPercent($this->db())['platform_share_percent'];
        $this->db()->exec(
            "INSERT INTO platform_settings (id, data, updated_by, updated_at) VALUES ('finance', jsonb_build_object('platform_share_percent', ?::int), ?, ?)
             ON CONFLICT (id) DO UPDATE SET data = platform_settings.data || jsonb_build_object('platform_share_percent', ?::int),
                 updated_by = EXCLUDED.updated_by, updated_at = EXCLUDED.updated_at",
            [$p, $c->uid, Db::ts($this->s->clock->now()), $p]
        );
        $this->s->audit()->record($c->actor(), 'finance_settings', 'platform_settings', 'finance', ['from' => $prev, 'to' => $p]);
        return $this->settings($c);
    }

    /** @return list<array<string,mixed>> */
    public function list(Ctx $c, Request $q): array
    {
        Policy::require(P3::superOrFinance($c));
        $period = P3::qStr($q, 'period');
        $shop = P3::qStr($q, 'shop_id');
        $w = ['true'];
        $p = [];
        if ($period !== null) {
            self::bounds($period);
            $w[] = 'period = ?';
            $p[] = $period;
        }
        if ($shop !== null) {
            $w[] = 'shop_id = ?';
            $p[] = $shop;
        }
        return array_map([self::class, 'dto'], $this->db()->all('SELECT * FROM settlements WHERE ' . implode(' AND ', $w) . ' ORDER BY period DESC, commission_total DESC, id LIMIT 2000', $p));
    }

    /**
     * Dönemin kayıtlarını işlemlerden üretir/günceller. Ödenmiş kayıtlara dokunulmaz. Ayda işlemi
     * kalmayan (hepsi iptal) ödenmemiş kayıtlar sıfırlanır. @param array<string,mixed> $b
     * @return array{period:string,updated:int,platform_share_percent:int}
     */
    public function generate(Ctx $c, array $b): array
    {
        Policy::require(P3::superOrFinance($c));
        Json::only($b, ['period']);
        $period = (string)P3::str($b, 'period', 7, null, 7);
        [$from, $to] = self::bounds($period);
        $now = Db::ts($this->s->clock->now());
        $res = $this->db()->tx(function (Db $d) use ($period, $from, $to, $now, $c): array {
            $pct = $this->platformPercent($d)['platform_share_percent'];
            $rows = $d->all(
                "SELECT t.shop_id, COALESCE(s.name, max(t.shop_name)) AS shop_name, s.agency_id AS shop_agency_id,
                        count(*)::int AS n, sum(t.amount_gross) AS gross, sum(t.amount_net) AS net,
                        sum(t.discount_amount) AS discount, sum(t.coupon_discount) AS coupon,
                        round(sum(t.amount_net * t.commission_percent / 100), 2) AS commission
                   FROM shop_transactions t JOIN shops s ON s.id = t.shop_id
                  WHERE t.status = 'ok' AND t.created_at >= ? AND t.created_at < ?
                  GROUP BY t.shop_id, s.name, s.agency_id",
                [$from, $to]
            );
            $n = 0;
            $seen = [];
            foreach ($rows as $r) {
                $comm = (float)$r['commission'];
                $platform = round($comm * $pct / 100, 2);
                $seen[] = $r['shop_id'];
                $n += $d->exec(
                    "INSERT INTO settlements (id, shop_id, shop_name, shop_agency_id, period, period_from, period_to, tx_count, gross, net,
                         discount_total, coupon_total, commission_total, platform_share_percent, platform_share, agency_share, status, updated_at)
                     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'bekliyor', ?)
                     ON CONFLICT (shop_id, period) DO UPDATE SET shop_name = EXCLUDED.shop_name, shop_agency_id = EXCLUDED.shop_agency_id,
                         period_from = EXCLUDED.period_from, period_to = EXCLUDED.period_to, tx_count = EXCLUDED.tx_count,
                         gross = EXCLUDED.gross, net = EXCLUDED.net, discount_total = EXCLUDED.discount_total,
                         coupon_total = EXCLUDED.coupon_total, commission_total = EXCLUDED.commission_total,
                         platform_share_percent = EXCLUDED.platform_share_percent, platform_share = EXCLUDED.platform_share,
                         agency_share = EXCLUDED.agency_share, status = 'bekliyor', paid_at = NULL, paid_by = NULL,
                         updated_at = EXCLUDED.updated_at
                     WHERE settlements.status <> 'odendi'",
                    [$r['shop_id'] . '_' . $period, $r['shop_id'], $r['shop_name'], $r['shop_agency_id'], $period, $from, $to, (int)$r['n'],
                     (string)$r['gross'], (string)$r['net'], (string)$r['discount'], (string)$r['coupon'], (string)$comm, $pct,
                     (string)$platform, (string)round($comm - $platform, 2), $now]
                );
            }
            $n += $d->exec(
                "UPDATE settlements SET tx_count = 0, gross = 0, net = 0, discount_total = 0, coupon_total = 0, commission_total = 0,
                        platform_share = 0, agency_share = 0, platform_share_percent = ?, status = 'bekliyor', updated_at = ?
                  WHERE period = ? AND status <> 'odendi' AND NOT (shop_id = ANY(?::text[]))",
                [$pct, $now, $period, '{' . implode(',', array_map(static fn($x) => '"' . $x . '"', $seen)) . '}']
            );
            return ['period' => $period, 'updated' => $n, 'platform_share_percent' => $pct];
        });
        $this->s->audit()->record($c->actor(), 'settlement_update', 'settlement_period', $period, ['op' => 'generate', 'count' => $res['updated'], 'platform_share_percent' => $res['platform_share_percent']]);
        return $res;
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function markPaid(Ctx $c, string $id, array $b): array
    {
        Policy::require(P3::superOrFinance($c));
        Json::only($b, ['note']);
        $note = P3::str($b, 'note', 500, '');
        $r = $this->db()->one(
            "UPDATE settlements SET status = 'odendi', paid_at = ?, paid_by = ?, note = ?, updated_at = ? WHERE id = ? AND status <> 'odendi' RETURNING *",
            [Db::ts($this->s->clock->now()), $c->uid, $note, Db::ts($this->s->clock->now()), $id]
        );
        if ($r === null) {
            $this->missingOr409($id, 'Hak ediş zaten ödendi olarak işaretli.');
        }
        $this->s->audit()->record($c->actor(), 'settlement_paid', 'settlement', $id, ['commission_total' => P3::num($r['commission_total']), 'platform_share' => P3::num($r['platform_share']), 'note' => $note]);
        return self::dto($r);
    }

    /** @return array<string,mixed> */
    public function revert(Ctx $c, string $id): array
    {
        Policy::require(P3::superOrFinance($c));
        $r = $this->db()->one(
            "UPDATE settlements SET status = 'bekliyor', paid_at = NULL, paid_by = NULL, updated_at = ? WHERE id = ? AND status = 'odendi' RETURNING *",
            [Db::ts($this->s->clock->now()), $id]
        );
        if ($r === null) {
            $this->missingOr409($id, 'Hak ediş ödenmiş durumda değil.');
        }
        $this->s->audit()->record($c->actor(), 'settlement_update', 'settlement', $id, ['op' => 'revert', 'status' => self::PENDING]);
        return self::dto($r);
    }

    private function missingOr409(string $id, string $msg): never
    {
        if ($this->db()->value('SELECT 1 FROM settlements WHERE id = ?', [$id]) === null) {
            throw P3::notFound('Hak ediş kaydı bulunamadı.');
        }
        throw P3::conflict('conflict', $msg);
    }
}
