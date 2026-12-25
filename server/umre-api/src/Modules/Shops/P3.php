<?php
declare(strict_types=1);

namespace UmreApi\Modules\Shops;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Db;
use UmreApi\Request;

/**
 * P3 modüllerinin (Shops, Esnaf, Coupons, Finance, ControlCenter, Muhasebe) ortak küçük yardımcıları.
 * Para tutarları içeride KURUŞ (int) olarak hesaplanır; JSON'da 2 ondalıklı sayı döner.
 * Firestore'daki 'all' (tüm acenteler/dükkanlar) PostgreSQL'de NULL'dur; istemciye yine 'all' döner.
 */
final class P3
{
    public const ALL = 'all';

    public static function bad(string $msg): ApiException
    {
        return new ApiException(400, 'invalid_request', $msg);
    }

    public static function notFound(string $msg = 'Kayıt bulunamadı.'): ApiException
    {
        return new ApiException(404, 'not_found', $msg);
    }

    public static function conflict(string $code, string $msg): ApiException
    {
        return new ApiException(409, $code, $msg);
    }

    /** NULL -> 'all'. */
    public static function allOut(mixed $v): string
    {
        return is_string($v) && $v !== '' ? $v : self::ALL;
    }

    /** 'all' | '' | null -> NULL; aksi geçerli kimlik. */
    public static function allIn(mixed $v, string $field): ?string
    {
        if ($v === null || $v === '' || $v === self::ALL) {
            return null;
        }
        return self::id($v, $field);
    }

    public static function id(mixed $v, string $field): string
    {
        if (!is_string($v) || preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $v) !== 1) {
            throw self::bad("Geçersiz $field.");
        }
        return $v;
    }

    /** İsteğe bağlı metin (kırpılır). null/yok -> $def. */
    public static function str(array $b, string $k, int $max, ?string $def = null, int $min = 0): ?string
    {
        if (!array_key_exists($k, $b) || $b[$k] === null) {
            if ($min > 0 && $def === null) {
                throw self::bad("Eksik alan: $k.");
            }
            return $def;
        }
        if (!is_string($b[$k])) {
            throw self::bad("Geçersiz alan: $k.");
        }
        $s = trim($b[$k]);
        $len = mb_strlen($s);
        if ($len > $max || $len < $min) {
            throw self::bad("Alan uzunluğu geçersiz: $k.");
        }
        return $s;
    }

    public static function bool(array $b, string $k, ?bool $def = null): ?bool
    {
        if (!array_key_exists($k, $b)) {
            return $def;
        }
        if (!is_bool($b[$k])) {
            throw self::bad("Geçersiz alan: $k.");
        }
        return $b[$k];
    }

    public static function int(array $b, string $k, int $min, int $max, ?int $def = null): ?int
    {
        if (!array_key_exists($k, $b) || $b[$k] === null) {
            return $def;
        }
        $v = $b[$k];
        if (is_float($v) && floor($v) === $v) {
            $v = (int)$v;
        }
        if (!is_int($v) || $v < $min || $v > $max) {
            throw self::bad("Geçersiz alan: $k.");
        }
        return $v;
    }

    /** JSON sayısı -> kuruş. En çok 2 ondalık; [min, max] kuruş aralığı. */
    public static function cents(mixed $v, string $field, int $min, int $max): int
    {
        if (!is_int($v) && !is_float($v)) {
            throw self::bad("Geçersiz tutar: $field.");
        }
        $c = (int)round((float)$v * 100);
        if (abs((float)$v * 100 - $c) > 0.0001 || $c < $min || $c > $max) {
            throw self::bad("Geçersiz tutar: $field.");
        }
        return $c;
    }

    /** numeric sütun (PDO metni) -> kuruş. */
    public static function dbCents(mixed $v): int
    {
        return (int)round(((float)($v ?? 0)) * 100);
    }

    /** Kuruş -> JSON sayısı (2 ondalık). */
    public static function money(int $cents): float
    {
        return round($cents / 100, 2);
    }

    /** numeric sütun -> JSON sayısı. */
    public static function num(mixed $v): float|int
    {
        $f = (float)($v ?? 0);
        return floor($f) === $f && abs($f) < 1e15 ? (int)$f : round($f, 2);
    }

    /** ?limit= (varsayılan/üst sınır). */
    public static function limit(Request $q, int $def, int $max): int
    {
        $l = $q->query['limit'] ?? null;
        if ($l === null || $l === '') {
            return $def;
        }
        if (!is_string($l) || !ctype_digit($l) || (int)$l < 1) {
            throw self::bad('Geçersiz limit.');
        }
        return min((int)$l, $max);
    }

    /** ?from= / ?to= ISO-8601 -> timestamptz parametresi; yoksa null. */
    public static function qTime(Request $q, string $k): ?string
    {
        $v = $q->query[$k] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        $t = is_string($v) && strlen($v) <= 40 ? strtotime($v) : false;
        if ($t === false) {
            throw self::bad("Geçersiz tarih: $k.");
        }
        return Db::ts($t);
    }

    public static function qStr(Request $q, string $k): ?string
    {
        $v = $q->query[$k] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        if (!is_string($v) || strlen($v) > 128) {
            throw self::bad("Geçersiz parametre: $k.");
        }
        return $v;
    }

    /** Alfasayısal rastgele kimlik (QR içeriği `UMRE1:<id>` istemcide [A-Za-z0-9]{15,40} bekler). */
    public static function newId(int $bytes = 12): string
    {
        return bin2hex(random_bytes($bytes));
    }

    /** "Ayşe Demir" -> "Ayşe D." (esnaf misafirin tam adını görmez; istemcideki shortName ile aynı). */
    public static function shortName(string $full): string
    {
        $parts = preg_split('/\s+/u', trim($full), -1, PREG_SPLIT_NO_EMPTY) ?: [];
        if ($parts === []) {
            return 'Misafir';
        }
        if (count($parts) === 1) {
            return $parts[0];
        }
        $last = array_pop($parts);
        return implode(' ', $parts) . ' ' . mb_substr($last, 0, 1) . '.';
    }

    public static function isFinance(Ctx $c): bool
    {
        return $c->role === 'muhasebe';
    }

    /** Süper admin ya da muhasebe (kurallardaki isSuper() || isFinance()). */
    public static function superOrFinance(Ctx $c): bool
    {
        return $c->isSuper() || $c->role === 'muhasebe';
    }
}
