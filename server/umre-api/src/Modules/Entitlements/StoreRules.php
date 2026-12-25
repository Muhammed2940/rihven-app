<?php
declare(strict_types=1);

namespace UmreApi\Modules\Entitlements;

/** Mağaza satın alma kuralları (ağ yok, testli). Worker'daki odeme_kural.js ile aynı. */
final class StoreRules
{
    /** Mağaza ürün kimliği → paket ve gün. */
    public const PRODUCTS = [
        'umre_paketi_30g' => ['paket' => 'umre', 'days' => 30],
        'aile_paketi_30g' => ['paket' => 'aile', 'days' => 30],
    ];

    /** Aile, Umre'yi kapsar. */
    private const RANK = ['umre' => 1, 'aile' => 2];

    /**
     * Yeni hak. Süresi dolmamış Umre/Aile hakkı varsa üstüne eklenir; paket ikisinin üstünde olanı.
     * Full (onay bekleyen ya da onaylı) varken mağaza satın alması reddedilir.
     * @param array{paket:string,status:string,paid_until:int}|null $cur
     * @return array{ok:true,paket:string,paid_until:int}|array{ok:false,reason:string}
     */
    public static function next(?array $cur, string $productId, int $now): array
    {
        $prod = self::PRODUCTS[$productId] ?? null;
        if ($prod === null) {
            return ['ok' => false, 'reason' => 'unknown_product'];
        }
        if (($cur['paket'] ?? null) === 'full') {
            return ['ok' => false, 'reason' => 'full_exists'];
        }
        $valid = $cur !== null && isset(self::RANK[$cur['paket']]) && $cur['status'] === 'active' && $cur['paid_until'] > $now;
        $base = $valid ? $cur['paid_until'] : $now;
        $paket = $valid && self::RANK[$cur['paket']] > self::RANK[$prod['paket']] ? $cur['paket'] : $prod['paket'];
        return ['ok' => true, 'paket' => $paket, 'paid_until' => $base + $prod['days'] * 86400];
    }

    /** Google Play `obfuscatedAccountId`: sha256(uid) hex. Uygulama aynısını gönderir. */
    public static function accountHash(string $uid): string
    {
        return hash('sha256', $uid);
    }

    /** App Store `appAccountToken`: sha256(uid)'nin ilk 16 baytı, UUID v4 bitleri. */
    public static function accountUuid(string $uid): string
    {
        $b = substr(hash('sha256', $uid, true), 0, 16);
        $b[6] = chr((ord($b[6]) & 0x0f) | 0x40);
        $b[8] = chr((ord($b[8]) & 0x3f) | 0x80);
        $h = bin2hex($b);
        return substr($h, 0, 8) . '-' . substr($h, 8, 4) . '-' . substr($h, 12, 4) . '-' . substr($h, 16, 4) . '-' . substr($h, 20);
    }

    /** purchaseState: 0 alındı, 1 iptal, 2 bekliyor. @param array<string,mixed> $p */
    public static function checkPlay(array $p, string $accountId): ?string
    {
        if ($p === []) {
            return 'not_found';
        }
        $st = (int)($p['purchaseState'] ?? -1);
        if ($st === 2) {
            return 'pending';
        }
        if ($st !== 0) {
            return 'cancelled';
        }
        return (string)($p['obfuscatedExternalAccountId'] ?? '') === $accountId ? null : 'account';
    }

    /** @param array<string,mixed>|null $tx */
    public static function checkApple(?array $tx, string $bundleId, string $productId, string $accountUuid): ?string
    {
        if ($tx === null) {
            return 'not_found';
        }
        if (($tx['bundleId'] ?? null) !== $bundleId) {
            return 'bundle';
        }
        if (($tx['productId'] ?? null) !== $productId) {
            return 'product';
        }
        if (!empty($tx['revocationDate'])) {
            return 'revoked';
        }
        return strtolower((string)($tx['appAccountToken'] ?? '')) === strtolower($accountUuid) ? null : 'account';
    }

    /** Apple'dan TLS ile alınan JWS'in yükü (imza ayrıca doğrulanmaz). @return array<string,mixed>|null */
    public static function decodeJws(string $jws): ?array
    {
        $part = explode('.', $jws)[1] ?? '';
        if ($part === '') {
            return null;
        }
        $j = json_decode((string)base64_decode(strtr($part, '-_', '+/'), true), true);
        return is_array($j) ? $j : null;
    }

    /** Satın alma kimliği: platform + mağaza işlem kimliği (Firestore `purchases` ile aynı). */
    public static function purchaseId(string $platform, string $storeId): string
    {
        return $platform . '_' . substr((string)preg_replace('/[^A-Za-z0-9._-]/', '_', $storeId), 0, 200);
    }

    /** ECDSA DER imzası → JWS ham r||s. */
    public static function derToRaw(string $der, int $len): string
    {
        $pos = 2;
        if ((ord($der[1]) & 0x80) !== 0) {
            $pos += ord($der[1]) & 0x7f;
        }
        $out = '';
        for ($i = 0; $i < 2; $i++) {
            $pos++; // 0x02
            $l = ord($der[$pos++]);
            $v = ltrim(substr($der, $pos, $l), "\x00");
            $pos += $l;
            $out .= str_pad($v, $len, "\x00", STR_PAD_LEFT);
        }
        return $out;
    }
}
