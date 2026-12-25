<?php
declare(strict_types=1);

namespace UmreApi\Modules\Coupons;

use UmreApi\Db;
use UmreApi\Modules\Shops\P3;

/**
 * Kupon kuralları ve hesap tablosu (istemcideki Coupon.check / EsnafService.calculate ile aynı;
 * firestore.rules couponOk). Tüm tutarlar kuruş (int). İstemcinin gönderdiği indirim/net/puan
 * HİÇBİR ZAMAN kullanılmaz: işlem bu sınıfın sonucuyla yazılır.
 */
final class CouponRules
{
    /** 1 puan = 0,05 SAR (EsnafConfig.pointValueSar) => 5 kuruş. */
    public const POINT_VALUE_CENTS = 5;
    /** Her 1 SAR net harcama için 1 puan (EsnafConfig.pointsPerSar). */
    public const POINTS_PER_SAR = 1;
    public const MAX_GROSS_CENTS = 2_000_000; // 20.000 SAR

    /** @param array<string,mixed> $c kupon satırı */
    public static function capCents(array $c, int $gross): int
    {
        $v = P3::dbCents($c['value']);
        $cap = $c['type'] === 'percent' ? $gross * ((float)$c['value']) / 100 : $v;
        $max = P3::dbCents($c['max_discount']);
        if ($max > 0) {
            $cap = min($cap, $max);
        }
        return $cap < 0 ? 0 : (int)floor($cap + 1e-7);
    }

    /** Kupon indirimi: mağaza indiriminden sonra kalanı aşmaz; brüt < alt limit ise 0. @param array<string,mixed> $c */
    public static function discountCents(array $c, int $gross, int $afterShop): int
    {
        if ($gross <= 0 || $gross < P3::dbCents($c['min_spend'])) {
            return 0;
        }
        return max(0, min(self::capCents($c, $gross), $afterShop));
    }

    /**
     * Tutardan bağımsız uygunluk. null = uygun; aksi sorun kodu
     * (inactive, not_started, expired, exhausted, other_agency, other_shop).
     * @param array<string,mixed> $c
     */
    public static function problem(array $c, int $now, ?string $guestAgency, ?string $shopId): ?string
    {
        if ($c['active'] !== true) {
            return 'inactive';
        }
        if ((Db::epoch($c['valid_from']) ?? 0) > $now) {
            return 'not_started';
        }
        if ((Db::epoch($c['valid_until']) ?? 0) < $now) {
            return 'expired';
        }
        if ((int)$c['max_uses'] > 0 && (int)$c['used_count'] >= (int)$c['max_uses']) {
            return 'exhausted';
        }
        if ($c['agency_id'] !== null && $c['agency_id'] !== $guestAgency) {
            return 'other_agency';
        }
        if ($shopId !== null && $c['shop_id'] !== null && $c['shop_id'] !== $shopId) {
            return 'other_shop';
        }
        return null;
    }

    /**
     * Hesap tablosu: brüt -> mağaza indirimi -> kupon indirimi -> ödenecek; puanla ödemede
     * gereken puan, diğerlerinde kazanılan puan.
     * @param array<string,mixed>|null $coupon
     * @return array{discount:int,coupon:int,payable:int,points_spent:int,points_earned:int}
     */
    public static function calculate(int $gross, float $discountPercent, string $method, ?array $coupon): array
    {
        $discount = (int)round($gross * $discountPercent / 100);
        $afterShop = $gross - $discount;
        $couponD = $coupon === null ? 0 : self::discountCents($coupon, $gross, $afterShop);
        $payable = max(0, $afterShop - $couponD);
        if ($method === 'puan') {
            return ['discount' => $discount, 'coupon' => $couponD, 'payable' => $payable,
                'points_spent' => intdiv($payable + self::POINT_VALUE_CENTS - 1, self::POINT_VALUE_CENTS), 'points_earned' => 0];
        }
        return ['discount' => $discount, 'coupon' => $couponD, 'payable' => $payable,
            'points_spent' => 0, 'points_earned' => intdiv($payable * self::POINTS_PER_SAR, 100)];
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r): array
    {
        return [
            'id' => $r['id'],
            'code' => $r['id'],
            'title' => $r['title'],
            'description' => $r['description'] ?? '',
            'type' => $r['type'],
            'value' => P3::num($r['value']),
            'min_spend' => P3::num($r['min_spend']),
            'max_discount' => P3::num($r['max_discount']),
            'max_uses' => (int)$r['max_uses'],
            'used_count' => (int)$r['used_count'],
            'agency_id' => P3::allOut($r['agency_id']),
            'shop_id' => P3::allOut($r['shop_id']),
            'active' => $r['active'] === true,
            'valid_from' => Db::iso($r['valid_from']),
            'valid_until' => Db::iso($r['valid_until']),
            'last_tx_id' => $r['last_tx_id'] ?? '',
            'created_by' => $r['created_by'] ?? '',
            'created_at' => Db::iso($r['created_at']),
            'updated_at' => Db::iso($r['updated_at']),
        ];
    }
}
