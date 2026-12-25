<?php
declare(strict_types=1);

namespace UmreApi\Modules\Users;

use UmreApi\ApiException;
use UmreApi\Db;

/**
 * Gövde alanı doğrulama ve çıkış (DTO) yardımcıları (P1 modülleri; diğer modüller de kullanabilir).
 * Hepsi hata durumunda 400 invalid_request atar; mesaj Türkçe ve alan adını söyler.
 */
final class In
{
    public static function bad(string $msg): ApiException
    {
        return new ApiException(400, 'invalid_request', $msg);
    }

    /** Zorunlu metin (kırpılır). */
    public static function str(array $b, string $k, int $max, int $min = 1): string
    {
        $v = $b[$k] ?? null;
        if (!is_string($v)) {
            throw self::bad("$k metin olmalı.");
        }
        $v = trim($v);
        $n = mb_strlen($v);
        if ($n < $min || $n > $max) {
            throw self::bad("$k $min-$max karakter olmalı.");
        }
        return $v;
    }

    /** İsteğe bağlı metin: null/'' => null. */
    public static function optStr(array $b, string $k, int $max): ?string
    {
        $v = $b[$k] ?? null;
        if ($v === null) {
            return null;
        }
        if (!is_string($v)) {
            throw self::bad("$k metin olmalı.");
        }
        $v = trim($v);
        if ($v === '') {
            return null;
        }
        if (mb_strlen($v) > $max) {
            throw self::bad("$k en çok $max karakter olmalı.");
        }
        return $v;
    }

    public static function isId(mixed $v): bool
    {
        return is_string($v) && preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $v) === 1;
    }

    /** Kimlik ya da null ('' => null). */
    public static function optId(array $b, string $k): ?string
    {
        $v = $b[$k] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        if (!self::isId($v)) {
            throw self::bad("$k geçersiz.");
        }
        return $v;
    }

    public static function id(array $b, string $k): string
    {
        $v = self::optId($b, $k);
        if ($v === null) {
            throw self::bad("$k gerekli.");
        }
        return $v;
    }

    public static function optInt(array $b, string $k, int $min, int $max): ?int
    {
        $v = $b[$k] ?? null;
        if ($v === null) {
            return null;
        }
        if (is_float($v) && floor($v) === $v) {
            $v = (int)$v;
        }
        if (!is_int($v) || $v < $min || $v > $max) {
            throw self::bad("$k $min-$max arasında tamsayı olmalı.");
        }
        return $v;
    }

    public static function optFloat(array $b, string $k, float $min, float $max): ?float
    {
        $v = $b[$k] ?? null;
        if ($v === null) {
            return null;
        }
        if (!is_int($v) && !is_float($v)) {
            throw self::bad("$k sayı olmalı.");
        }
        $v = (float)$v;
        if (!is_finite($v) || $v < $min || $v > $max) {
            throw self::bad("$k $min ile $max arasında olmalı.");
        }
        return $v;
    }

    public static function bool(array $b, string $k): bool
    {
        if (!is_bool($b[$k] ?? null)) {
            throw self::bad("$k true/false olmalı.");
        }
        return $b[$k];
    }

    /** ISO-8601 zaman (ya da null) => 'Y-m-d H:i:s+00' (Db::ts biçimi). */
    public static function optTs(array $b, string $k): ?string
    {
        $v = $b[$k] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        if (!is_string($v) || strlen($v) > 40
            || preg_match('/^\d{4}-\d{2}-\d{2}([T ]\d{2}:\d{2}(:\d{2}(\.\d{1,9})?)?)?(Z|[+-]\d{2}:?\d{2})?$/D', $v) !== 1) {
            throw self::bad("$k ISO-8601 tarih/zaman olmalı.");
        }
        try {
            $d = new \DateTimeImmutable($v, new \DateTimeZone('UTC'));
        } catch (\Exception) {
            throw self::bad("$k geçersiz tarih.");
        }
        $y = (int)$d->format('Y');
        if ($y < 1900 || $y > 2200) {
            throw self::bad("$k geçersiz tarih.");
        }
        return Db::ts($d->getTimestamp());
    }

    /**
     * Satırı DTO'ya çevirir: yalnız $fields, zamanlar ISO.
     * @param array<string,mixed> $row @param list<string> $fields @param list<string> $ts
     * @return array<string,mixed>
     */
    public static function dto(array $row, array $fields, array $ts = ['created_at', 'updated_at']): array
    {
        $o = [];
        foreach ($fields as $f) {
            $v = $row[$f] ?? null;
            $o[$f] = in_array($f, $ts, true) ? Db::iso($v) : $v;
        }
        return $o;
    }

    /** Sorgu dizesinden kimlik (yoksa null). */
    public static function qId(array $q, string $k): ?string
    {
        $v = $q[$k] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        if (!self::isId($v)) {
            throw self::bad("$k geçersiz.");
        }
        return $v;
    }

    public static function notFound(string $what = 'Kayıt'): ApiException
    {
        return new ApiException(404, 'not_found', "$what bulunamadı.");
    }
}
