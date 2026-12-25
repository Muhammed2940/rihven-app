<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\Ts;

/**
 * Döküm biçimi: koleksiyon başına bir `<ad>.ndjson`; her satır `{"id","parent","data"}`.
 * Firestore zaman damgası `{"__ts": epoch}` olarak saklanır (JSON'da kaybolmasın).
 * Alt koleksiyonda `parent` üst belgenin kimliğidir (`hatim_groups/<parent>/parts`).
 */
final class Ndjson
{
    public static function file(string $dir, string $name): string
    {
        return rtrim($dir, '/\\') . '/' . str_replace(['/*/', '/'], '__', $name) . '.ndjson';
    }

    /** @param mixed $v @return mixed */
    public static function enc($v)
    {
        if ($v instanceof Ts) {
            return ['__ts' => $v->t];
        }
        if (is_array($v)) {
            return array_map([self::class, 'enc'], $v);
        }
        return $v;
    }

    /** @param mixed $v @return mixed */
    public static function dec($v)
    {
        if (is_array($v)) {
            if (count($v) === 1 && array_key_exists('__ts', $v) && is_int($v['__ts'])) {
                return new Ts($v['__ts']);
            }
            return array_map([self::class, 'dec'], $v);
        }
        return $v;
    }

    /** @param resource $fh @param array<string,mixed> $data */
    public static function write($fh, string $id, ?string $parent, array $data): void
    {
        fwrite($fh, json_encode(['id' => $id, 'parent' => $parent, 'data' => self::enc($data)],
            JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRESERVE_ZERO_FRACTION | JSON_THROW_ON_ERROR) . "\n");
    }

    /**
     * Satırları okur; bozuk satır [$onBad] ile bildirilir ve atlanır.
     * @return \Generator<int, array{id:string,parent:?string,data:array<string,mixed>}>
     */
    public static function read(string $file, ?callable $onBad = null): \Generator
    {
        if (!is_file($file)) {
            return;
        }
        $fh = fopen($file, 'rb');
        if ($fh === false) {
            return;
        }
        $n = 0;
        try {
            while (($line = fgets($fh)) !== false) {
                $n++;
                $line = trim($line);
                if ($line === '') {
                    continue;
                }
                $j = json_decode($line, true);
                if (!is_array($j) || !is_string($j['id'] ?? null) || !is_array($j['data'] ?? null)) {
                    if ($onBad !== null) {
                        $onBad($n, $line);
                    }
                    continue;
                }
                yield ['id' => $j['id'], 'parent' => is_string($j['parent'] ?? null) ? $j['parent'] : null, 'data' => self::dec($j['data'])];
            }
        } finally {
            fclose($fh);
        }
    }
}
