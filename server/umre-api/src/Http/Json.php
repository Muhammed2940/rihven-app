<?php
declare(strict_types=1);

namespace UmreApi\Http;

use UmreApi\ApiException;
use UmreApi\Request;
use UmreApi\Response;

/** JSON gövde ayrıştırma ve beyaz liste doğrulaması (modüllerin ortak yardımcıları). */
final class Json
{
    /** @return array<string,mixed> gövde nesnesi (boş gövde: []) */
    public static function body(Request $req): array
    {
        if ($req->body === '') {
            return [];
        }
        $j = str_contains($req->body, "\0") ? null : json_decode($req->body, true, 8);
        if (!is_array($j) || ($j !== [] && array_is_list($j)) || self::hasNul($j)) {
            throw new ApiException(400, 'invalid_request', 'İstek gövdesi geçerli bir JSON nesnesi olmalı.');
        }
        return $j;
    }

    /**
     * Gövdede yalnız izinli alanlar olsun (Firestore kurallarındaki hasOnly karşılığı).
     * @param array<string,mixed> $b @param list<string> $allowed
     */
    public static function only(array $b, array $allowed): void
    {
        $extra = array_diff(array_keys($b), $allowed);
        if ($extra !== []) {
            throw new ApiException(400, 'invalid_request', 'Bilinmeyen alan: ' . implode(', ', array_slice(array_map('strval', $extra), 0, 5)));
        }
    }

    public static function hasNul(mixed $v): bool
    {
        if (is_string($v)) {
            return str_contains($v, "\0");
        }
        if (is_array($v)) {
            foreach ($v as $k => $x) {
                if (self::hasNul((string)$k) || self::hasNul($x)) {
                    return true;
                }
            }
        }
        return false;
    }

    /** @param array<string,mixed> $data */
    public static function ok(array $data, int $status = 200): Response
    {
        return new Response($status, $data);
    }
}
