<?php
declare(strict_types=1);

namespace UmreApi\Modules\Content;

use UmreApi\ApiException;
use UmreApi\Db;
use UmreApi\Request;
use UmreApi\Response;

/**
 * P2 modüllerinin (Notifications, Events, Currencies, Content, Cami, Files, Settings) ortak
 * küçük yardımcıları: ETag/304, alan doğrulama, tarih ve imleç çözümü.
 */
final class P2Http
{
    /**
     * Önbelleklenebilir okuma yanıtı. ETag gövdenin özetidir; istemci `If-None-Match` ile aynı
     * etiketi gönderirse 304 (gövdesiz) döner.
     * @param array<string,mixed> $data
     */
    public static function cached(Request $q, array $data, int $maxAge = 300, bool $public = true): Response
    {
        $json = json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        $etag = '"' . substr(hash('sha256', (string)$json), 0, 32) . '"';
        $h = [
            'ETag' => $etag,
            'Cache-Control' => ($public ? 'public' : 'private') . ', max-age=' . $maxAge,
        ];
        if (!$public) {
            $h['Vary'] = 'Authorization';
        }
        if (self::etagMatches($q->header('if-none-match'), $etag)) {
            return new Response(304, [], $h, '');
        }
        return new Response(200, $data, $h);
    }

    public static function etagMatches(string $header, string $etag): bool
    {
        $header = trim($header);
        if ($header === '') {
            return false;
        }
        if ($header === '*') {
            return true;
        }
        foreach (explode(',', $header) as $t) {
            $t = trim($t);
            if (str_starts_with($t, 'W/')) {
                $t = substr($t, 2);
            }
            if ($t === $etag) {
                return true;
            }
        }
        return false;
    }

    public static function bad(string $msg): ApiException
    {
        return new ApiException(400, 'invalid_request', $msg);
    }

    public static function notFound(string $msg = 'Kayıt bulunamadı.'): ApiException
    {
        return new ApiException(404, 'not_found', $msg);
    }

    /** Zorunlu metin: kırpılır, 1..max karakter. @param array<string,mixed> $b */
    public static function str(array $b, string $k, int $max, int $min = 1): string
    {
        $v = $b[$k] ?? null;
        if (!is_string($v)) {
            throw self::bad("$k metin olmalı.");
        }
        $v = trim($v);
        $n = mb_strlen($v);
        if ($n < $min || $n > $max) {
            throw self::bad($min > 0 ? "$k $min-$max karakter olmalı." : "$k en çok $max karakter olmalı.");
        }
        return $v;
    }

    /** İsteğe bağlı metin: yok/null/'' => null. @param array<string,mixed> $b */
    public static function optStr(array $b, string $k, int $max): ?string
    {
        if (!array_key_exists($k, $b) || $b[$k] === null) {
            return null;
        }
        if (!is_string($b[$k])) {
            throw self::bad("$k metin olmalı.");
        }
        $v = trim($b[$k]);
        if (mb_strlen($v) > $max) {
            throw self::bad("$k en çok $max karakter olmalı.");
        }
        return $v === '' ? null : $v;
    }

    /** Kimlik biçimi (şemadaki `kimlik` alanı). */
    public static function isId(mixed $v): bool
    {
        return is_string($v) && preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $v) === 1;
    }

    /** @param array<string,mixed> $b */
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

    /** Sorgu dizesinden kimlik (yok => null). */
    public static function qId(Request $q, string $k): ?string
    {
        $v = $q->query[$k] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        if (!self::isId($v)) {
            throw self::bad("$k geçersiz.");
        }
        return $v;
    }

    /** Virgülle ayrılmış kimlik listesi (en çok $max). @return list<string> */
    public static function qIds(Request $q, string $k, int $max = 20): array
    {
        $v = $q->query[$k] ?? null;
        if ($v === null || $v === '') {
            return [];
        }
        if (!is_string($v)) {
            throw self::bad("$k geçersiz.");
        }
        $ids = array_values(array_unique(array_filter(array_map('trim', explode(',', $v)), static fn($x) => $x !== '')));
        if (count($ids) > $max) {
            throw self::bad("$k en çok $max değer alır.");
        }
        foreach ($ids as $id) {
            if (!self::isId($id)) {
                throw self::bad("$k geçersiz.");
            }
        }
        return $ids;
    }

    /** limit sorgu parametresi (1..max, yoksa varsayılan). */
    public static function qLimit(Request $q, int $def, int $max): int
    {
        $v = $q->query['limit'] ?? null;
        if ($v === null || $v === '') {
            return $def;
        }
        if (!is_string($v) || preg_match('/^[0-9]{1,4}$/D', $v) !== 1 || (int)$v < 1) {
            throw self::bad('limit 1 ile ' . $max . ' arasında olmalı.');
        }
        return min((int)$v, $max);
    }

    /**
     * ISO-8601 zaman ya da YYYY-MM-DD (UTC gece yarısı) -> unix sn. Geçersizse 400.
     */
    public static function time(mixed $v, string $k): int
    {
        if (!is_string($v) || $v === '' || strlen($v) > 40) {
            throw self::bad("$k ISO-8601 zaman olmalı.");
        }
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/D', $v) === 1) {
            $d = \DateTimeImmutable::createFromFormat('!Y-m-d', $v, new \DateTimeZone('UTC'));
            if ($d === false || $d->format('Y-m-d') !== $v) {
                throw self::bad("$k geçerli bir tarih olmalı.");
            }
            return $d->getTimestamp();
        }
        if (preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d{1,9})?)?(Z|[+-]\d{2}:?\d{2})$/D', $v) !== 1) {
            throw self::bad("$k ISO-8601 zaman olmalı (saat dilimiyle).");
        }
        try {
            return (new \DateTimeImmutable($v))->getTimestamp();
        } catch (\Exception) {
            throw self::bad("$k geçerli bir zaman olmalı.");
        }
    }

    /** YYYY-MM-DD doğrulaması. */
    public static function day(mixed $v, string $k): string
    {
        if (!is_string($v) || preg_match('/^\d{4}-\d{2}-\d{2}$/D', $v) !== 1) {
            throw self::bad("$k YYYY-MM-DD olmalı.");
        }
        $d = \DateTimeImmutable::createFromFormat('!Y-m-d', $v, new \DateTimeZone('UTC'));
        if ($d === false || $d->format('Y-m-d') !== $v) {
            throw self::bad("$k geçerli bir tarih olmalı.");
        }
        return $v;
    }

    /** Opak sayfa imleci: (created_at, id). */
    public static function cursorEncode(string $createdIso, string $id): string
    {
        return rtrim(strtr(base64_encode($createdIso . '|' . $id), '+/', '-_'), '=');
    }

    /** @return array{0:string,1:string}|null */
    public static function cursorDecode(Request $q): ?array
    {
        $v = $q->query['cursor'] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        if (!is_string($v) || strlen($v) > 300) {
            throw self::bad('cursor geçersiz.');
        }
        $raw = base64_decode(strtr($v, '-_', '+/'), true);
        $parts = is_string($raw) ? explode('|', $raw, 2) : [];
        if (count($parts) !== 2 || Db::iso($parts[0]) === null || !self::isId($parts[1])) {
            throw self::bad('cursor geçersiz.');
        }
        return [$parts[0], $parts[1]];
    }

    /** JSON metni (jsonb sütunu) -> dizi; null kalır. */
    public static function jsonCol(mixed $v): mixed
    {
        if ($v === null) {
            return null;
        }
        if (is_string($v)) {
            $d = json_decode($v, true);
            return $d;
        }
        return $v;
    }

    /** Boş dizi JSON'da nesne olsun ({}). */
    public static function obj(mixed $v): mixed
    {
        return is_array($v) && $v === [] ? new \stdClass() : $v;
    }
}
