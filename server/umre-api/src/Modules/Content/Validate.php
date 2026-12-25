<?php
declare(strict_types=1);

namespace UmreApi\Modules\Content;

/** firestore.rules'taki içerik doğrulamalarının (ynTrMap, ynStr, shortStr) karşılığı. */
final class Validate
{
    /**
     * {tr, en, ar} metin haritası; her biri en çok $max karakter.
     * @return array<string,string>
     */
    public static function trMap(mixed $v, string $k, int $max = 2000): array
    {
        if (!is_array($v) || ($v !== [] && array_is_list($v))) {
            throw P2Http::bad("$k {tr, en, ar} nesnesi olmalı.");
        }
        $out = [];
        foreach ($v as $lang => $text) {
            if (!in_array($lang, ['tr', 'en', 'ar'], true)) {
                throw P2Http::bad("$k yalnız tr, en, ar içerebilir.");
            }
            if (!is_string($text) || mb_strlen($text) > $max) {
                throw P2Http::bad("$k.$lang en çok $max karakter metin olmalı.");
            }
            $out[$lang] = $text;
        }
        return $out;
    }

    /** JSON nesnesi (harita); boş olabilir. @return array<string,mixed> */
    public static function map(mixed $v, string $k, int $maxBytes = 12000): array
    {
        if (!is_array($v) || ($v !== [] && array_is_list($v))) {
            throw P2Http::bad("$k nesne olmalı.");
        }
        $j = json_encode($v, JSON_UNESCAPED_UNICODE);
        if ($j === false || strlen($j) > $maxBytes) {
            throw P2Http::bad("$k çok büyük.");
        }
        return $v;
    }

    /** jsonb'ye yazılacak nesne metni (boş nesne '{}' olarak). @param array<string,mixed> $v */
    public static function json(array $v): string
    {
        return $v === [] ? '{}' : (string)json_encode($v, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    }

    public static function int(mixed $v, string $k, int $min, int $max): int
    {
        if (!is_int($v) || $v < $min || $v > $max) {
            throw P2Http::bad("$k $min-$max arası tamsayı olmalı.");
        }
        return $v;
    }

    public static function bool(mixed $v, string $k): bool
    {
        if (!is_bool($v)) {
            throw P2Http::bad("$k true/false olmalı.");
        }
        return $v;
    }
}
