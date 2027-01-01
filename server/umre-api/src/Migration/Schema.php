<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\Db;

/**
 * PostgreSQL şemasını `information_schema`/`pg_catalog`'tan okur: sütun türleri, varsayılanlar,
 * kimlik (identity) sütunları, benzersiz anahtarlar ve tek sütunlu FK'ler. İçe aktarma sırası FK'lere
 * göre hesaplanır; kendine dönen FK'ler (ör. point_adjustments.reverts_id) ikinci geçişe kalır.
 */
final class Schema
{
    /** @var array<string,array<string,array{type:string,nullable:bool,default:bool,identity:bool}>> */
    public array $cols = [];
    /** @var array<string,list<list<string>>> PK önce, sonra UNIQUE kısıtları */
    public array $keys = [];
    /** @var array<string,array<string,array{0:string,1:string}>> tablo → sütun → [hedef tablo, hedef sütun] */
    public array $fks = [];
    /** @var array<string,list<string>> tablo → bağlı olduğu tablolar (çok sütunlu FK'ler dahil; sıralama için) */
    private array $deps = [];

    public function __construct(Db $db)
    {
        foreach ($db->all(
            "SELECT table_name, column_name, data_type, udt_name, is_nullable, column_default, is_identity, is_generated
               FROM information_schema.columns WHERE table_schema = 'public' ORDER BY table_name, ordinal_position"
        ) as $r) {
            $type = $r['data_type'] === 'ARRAY' ? ltrim((string)$r['udt_name'], '_') . '[]' : (string)$r['data_type'];
            $this->cols[$r['table_name']][$r['column_name']] = [
                'type' => $type,
                'nullable' => $r['is_nullable'] === 'YES',
                'default' => $r['column_default'] !== null,
                'identity' => $r['is_identity'] === 'YES' || $r['is_generated'] === 'ALWAYS',
            ];
        }
        foreach ($db->all(
            "SELECT c.conrelid::regclass::text AS t, c.contype, c.conkey, c.confrelid::regclass::text AS rt, c.confkey,
                    (SELECT array_agg(a.attname ORDER BY k.i) FROM unnest(c.conkey) WITH ORDINALITY k(n, i)
                       JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = k.n) AS cols,
                    (SELECT array_agg(a.attname ORDER BY k.i) FROM unnest(c.confkey) WITH ORDINALITY k(n, i)
                       JOIN pg_attribute a ON a.attrelid = c.confrelid AND a.attnum = k.n) AS rcols
               FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace
              WHERE n.nspname = 'public' AND c.contype IN ('p', 'u', 'f')
              ORDER BY c.contype, c.conname"
        ) as $r) {
            $cols = self::arr((string)$r['cols']);
            if ($r['contype'] === 'f') {
                $this->deps[$r['t']][] = (string)$r['rt'];
                if (count($cols) === 1) {
                    $this->fks[$r['t']][$cols[0]] = [(string)$r['rt'], self::arr((string)$r['rcols'])[0]];
                }
                continue;
            }
            $this->keys[$r['t']][] = $cols;
        }
        // Benzersiz dizinler (CREATE UNIQUE INDEX) de çakışma hedefi olabilir.
        foreach ($db->all(
            "SELECT t.relname AS t, array_agg(a.attname ORDER BY k.i) AS cols
               FROM pg_index x JOIN pg_class t ON t.oid = x.indrelid JOIN pg_namespace n ON n.oid = t.relnamespace
               CROSS JOIN LATERAL unnest(x.indkey) WITH ORDINALITY k(n, i)
               JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = k.n
              WHERE n.nspname = 'public' AND x.indisunique AND x.indpred IS NULL AND NOT x.indisprimary
              GROUP BY t.relname, x.indexrelid"
        ) as $r) {
            $cols = self::arr((string)$r['cols']);
            if (!in_array($cols, $this->keys[$r['t']] ?? [], true)) {
                $this->keys[$r['t']][] = $cols;
            }
        }
    }

    /** @return list<string> */
    private static function arr(string $pg): array
    {
        $s = trim($pg, '{}');
        return $s === '' ? [] : array_map(static fn($x) => trim($x, '"'), explode(',', $s));
    }

    public function has(string $table): bool
    {
        return isset($this->cols[$table]);
    }

    /** Satırdaki sütunlarla kurulabilen ilk anahtar (kimlik sütunu içermeyen). @param array<string,mixed> $row @return list<string>|null */
    public function conflictKey(string $table, array $row): ?array
    {
        foreach ($this->keys[$table] ?? [] as $k) {
            $ok = true;
            foreach ($k as $c) {
                if (!array_key_exists($c, $row) || $row[$c] === null || ($this->cols[$table][$c]['identity'] ?? false)) {
                    $ok = false;
                    break;
                }
            }
            if ($ok) {
                return $k;
            }
        }
        return null;
    }

    /**
     * Verilen tabloları FK bağımlılığına göre sıralar (hedef önce). Döngüde kalanlar sona eklenir.
     * @param list<string> $tables @return list<string>
     */
    public function order(array $tables): array
    {
        $set = array_flip($tables);
        $out = [];
        $state = [];
        $visit = function (string $t) use (&$visit, &$out, &$state, $set): void {
            if (($state[$t] ?? 0) !== 0) {
                return;
            }
            $state[$t] = 1;
            // files.owner_uid -> users -> agencies -> files döngüsü: taşınan dosyaların sahibi yoktur.
            foreach ($t === 'files' ? [] : $this->deps[$t] ?? [] as $rt) {
                if ($rt !== $t && isset($set[$rt])) {
                    $visit($rt);
                }
            }
            $state[$t] = 2;
            $out[] = $t;
        };
        $sorted = $tables;
        sort($sorted);
        foreach ($sorted as $t) {
            $visit($t);
        }
        return $out;
    }
}
