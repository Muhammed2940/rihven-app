<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\Db;
use UmreApi\Ts;

/**
 * Döküm klasörünü PostgreSQL'e aktarır (bin/pg_import.php). Tek işlem içinde, satır başına SAVEPOINT:
 * bozuk satır durdurmaz, `hatalar.ndjson`'a yazılır. `INSERT … ON CONFLICT DO UPDATE` ile yeniden
 * çalıştırılabilir. Tablo sırası FK'lerden hesaplanır; kendine dönen FK'ler ikinci geçişte yazılır.
 * Karşılığı olmayan referans (silinmiş sefer, kullanıcı …) boş bırakılabiliyorsa NULL yapılır ve
 * uyarı sayılır, zorunluysa satır hataya düşer. `dryRun` her şeyi deneyip geri alır (prova).
 */
final class Importer
{
    /** @var array{tables:array<string,array{ok:int,error:int}>,warnings:array<string,int>,skipped_fields:array<string,int>,errors:int,missing_tables:list<string>} */
    public array $report = ['tables' => [], 'warnings' => [], 'skipped_fields' => [], 'errors' => 0, 'missing_tables' => [], 'orphans' => []];

    /** @var array<string,array<string,true>> "tablo.sütun" → değerler */
    private array $refCache = [];
    /** @var resource|null */
    private $errFh = null;
    private int $sp = 0;

    /**
     * @param ?string $filesDir `files` deposu (görsellerin yazılacağı yer; null: yalnız satır)
     * @param ?\Closure $encrypt fn(uid, düz): string, ilk_sifreler.sifre → sifre_enc
     */
    public function __construct(private Db $db, private Schema $schema, private int $now, private string $rootUid = '',
        private ?string $filesDir = null, private ?\Closure $encrypt = null)
    {
    }

    private bool $dry = false;

    /** @return array<string,mixed> rapor */
    public function run(string $dir, bool $dryRun = false, ?callable $log = null): array
    {
        $this->dry = $dryRun;
        $this->errFh = fopen(rtrim($dir, '/\\') . '/hatalar.ndjson', 'wb') ?: null;
        $rows = [];
        $patches = [];
        $collect = function (array $items, string $src) use (&$rows, &$patches): void {
            foreach ($items as [$table, $row]) {
                if (str_starts_with($table, 'patch:')) {
                    $patches[] = [substr($table, 6), $row, $src];
                } else {
                    $rows[$table][] = [$row, $src];
                }
            }
        };
        $maps = Plan::maps();
        foreach (Plan::COLLECTIONS as $col) {
            if (in_array($col, Plan::SKIP, true)) {
                continue;
            }
            $table = Plan::TABLES[$col] ?? $col;
            if (!isset($maps[$col]) && !$this->schema->has($table)) {
                $this->report['missing_tables'][] = $col;
                continue;
            }
            $idCol = Plan::ID[$col] ?? $this->pkCol($table);
            foreach (Ndjson::read(Ndjson::file($dir, $col), fn(int $n, string $l) => $this->error($col, "satır $n okunamadı", ['line' => mb_substr($l, 0, 300)])) as $doc) {
                $src = $col . '/' . ($doc['parent'] !== null ? $doc['parent'] . '/' : '') . $doc['id'];
                if (isset($maps[$col])) {
                    $collect($maps[$col]($doc['id'], $doc['parent'], $doc['data']), $src);
                    continue;
                }
                $row = $doc['data'];
                if ($idCol !== null) {
                    $row = [$idCol => $doc['id']] + $row;
                }
                if (isset(Plan::PARENT[$col])) {
                    $row = [Plan::PARENT[$col] => $doc['parent']] + $row;
                }
                $collect([[$table, $row]], $src);
            }
        }
        foreach (Ndjson::read(Ndjson::file($dir, 'rtdb')) as $doc) {
            $collect(Plan::rtdb($doc['id'], $doc['data']), 'rtdb/' . $doc['id']);
        }

        $authFile = rtrim($dir, '/\\') . '/firebase_auth.json';
        if (is_file($authFile)) {
            $j = json_decode((string)file_get_contents($authFile), true);
            if (is_array($j)) {
                $types = [];
                foreach ($rows['users'] ?? [] as [$u]) {
                    $types[(string)$u['id']] = (string)($u['user_type'] ?? 'misafir');
                }
                $collect(Plan::authExport($j, $types, $this->rootUid), 'firebase_auth.json');
            } else {
                $this->error('firebase_auth.json', 'JSON okunamadı');
            }
        }
        $pdo = $this->db->pdo();
        $pdo->beginTransaction();
        try {
            $deferred = [];
            $names = array_values(array_unique(array_map(static fn($t) => str_replace('yoksa:', '', (string)$t), array_keys($rows))));
            foreach ($this->schema->order($names) as $table) {
                if (!$this->schema->has($table)) {
                    $this->report['missing_tables'][] = $table;
                    continue;
                }
                $this->report['tables'][$table] ??= ['ok' => 0, 'error' => 0];
                foreach ($rows[$table] ?? [] as [$row, $src]) {
                    $this->insert($table, $row, $src, $deferred);
                }
                // `yoksa:<tablo>`: var olan satır korunur (asıl kaynak önce yazılmıştır).
                foreach ($rows['yoksa:' . $table] ?? [] as [$row, $src]) {
                    $this->insert($table, $row, $src, $deferred, true);
                }
                if ($log !== null) {
                    $log(sprintf('%-24s %5d tamam, %d hata', $table, $this->report['tables'][$table]['ok'], $this->report['tables'][$table]['error']));
                }
            }
            foreach ($deferred as [$table, $key, $set, $src]) {
                $this->update($table, $key, $set, $src);
            }
            foreach ($patches as [$table, $row, $src]) {
                $key = $row['_key'];
                unset($row['_key']);
                $this->update($table, $key, $row, $src);
            }
            if ($dryRun) {
                $pdo->rollBack();
            } else {
                $pdo->commit();
            }
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        } finally {
            if ($this->errFh !== null) {
                fclose($this->errFh);
                $this->errFh = null;
            }
        }
        return $this->report;
    }

    private function pkCol(string $table): ?string
    {
        $pk = $this->schema->keys[$table][0] ?? null;
        return $pk !== null && count($pk) === 1 ? $pk[0] : null;
    }

    /** @param array<string,mixed> $raw @param list<array{0:string,1:array<string,mixed>,2:array<string,mixed>,3:string}> $deferred */
    private function insert(string $table, array $raw, string $src, array &$deferred, bool $keep = false): void
    {
        $bytes = $raw['_bytes'] ?? null;
        unset($raw['_bytes']);
        if ($table === 'ilk_sifreler' && is_string($raw['sifre'] ?? null) && $this->encrypt !== null) {
            $raw['sifre_enc'] = ($this->encrypt)((string)$raw['user_id'], $raw['sifre']);
        }
        try {
            $row = $this->normalize($table, $raw, $src);
        } catch (RowError $e) {
            // Zorunlu bağlantısı (kullanıcı, dükkan, token …) silinmiş kayıt: yeni şemada tutulamaz.
            // Hata sayılmaz; kaynağı raporda durur (döküm arşivde kalır).
            $this->warn("yetim_atlandi:$table");
            $this->report['orphans'][] = $src;
            return;
        }
        // Kendine dönen FK: önce boş yazılır, tüm satırlar girince güncellenir.
        $self = [];
        foreach ($this->schema->fks[$table] ?? [] as $c => [$rt]) {
            if ($rt === $table && ($row[$c] ?? null) !== null) {
                $self[$c] = $row[$c];
                $row[$c] = null;
            }
        }
        // audit_logs kimliğini PG üretir; yeniden çalıştırmada aynı kayıt ikinci kez eklenmez.
        if ($table === 'audit_logs' && $this->db->value(
            'SELECT 1 FROM audit_logs WHERE action = ? AND created_at = ? AND actor_uid IS NOT DISTINCT FROM ? AND target_id IS NOT DISTINCT FROM ?',
            [$row['action'] ?? null, $row['created_at'] ?? null, $row['actor_uid'] ?? null, $row['target_id'] ?? null]
        ) !== null) {
            return;
        }
        $key = $this->schema->conflictKey($table, $row);
        $cols = array_keys($row);
        $sql = 'INSERT INTO ' . $table . ' (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')';
        if ($key !== null) {
            $upd = array_values(array_diff($cols, $key));
            $sql .= ' ON CONFLICT (' . implode(', ', $key) . ') ' . ($upd === [] || $keep
                ? 'DO NOTHING'
                : 'DO UPDATE SET ' . implode(', ', array_map(static fn($c) => "$c = EXCLUDED.$c", $upd)));
        }
        $write = function () use ($sql, $row, $bytes): void {
            if (is_string($bytes) && $this->filesDir !== null && !$this->dry) {
                $full = $this->filesDir . '/' . substr((string)$row['storage_path'], 5);
                if ((!is_dir(dirname($full)) && !mkdir(dirname($full), 0750, true)) || file_put_contents($full, $bytes) !== strlen($bytes)) {
                    throw new \RuntimeException("Dosya yazılamadı: $full");
                }
            }
            $this->db->exec($sql, array_values($row));
        };
        if ($this->guarded($write, $src, $table)) {
            $this->report['tables'][$table]['ok']++;
            foreach ($row as $c => $v) {
                if ($v !== null && isset($this->refCache[$table . '.' . $c])) {
                    $this->refCache[$table . '.' . $c][(string)$v] = true;
                }
            }
            if ($self !== [] && $key !== null) {
                $deferred[] = [$table, array_intersect_key($row, array_flip($key)), $self, $src];
            }
        } else {
            $this->report['tables'][$table]['error']++;
        }
    }

    /** @param array<string,mixed> $key @param array<string,mixed> $set */
    private function update(string $table, array $key, array $set, string $src): void
    {
        try {
            $set = array_intersect_key($this->normalize($table, $set + $key, $src, true), $set);
        } catch (RowError $e) {
            $this->error($src, $e->getMessage(), ['table' => $table, 'op' => 'update']);
            return;
        }
        if ($set === []) {
            return;
        }
        $sql = 'UPDATE ' . $table . ' SET ' . implode(', ', array_map(static fn($c) => "$c = ?", array_keys($set)))
            . ' WHERE ' . implode(' AND ', array_map(static fn($c) => "$c = ?", array_keys($key)));
        $this->guarded(function () use ($sql, $set, $key, $table): void {
            if ($this->db->exec($sql, [...array_values($set), ...array_values($key)]) === 0) {
                $this->warn("guncellenecek_satir_yok:$table");
            }
        }, $src, $table);
    }

    private function guarded(callable $fn, string $src, string $table): bool
    {
        $sp = 'sp' . (++$this->sp);
        $pdo = $this->db->pdo();
        $pdo->exec("SAVEPOINT $sp");
        try {
            $fn();
            $pdo->exec("RELEASE SAVEPOINT $sp");
            return true;
        } catch (\PDOException $e) {
            $pdo->exec("ROLLBACK TO SAVEPOINT $sp");
            $this->error($src, self::pgMessage($e), ['table' => $table, 'sqlstate' => Db::sqlState($e)]);
            return false;
        }
    }

    private static function pgMessage(\PDOException $e): string
    {
        $m = $e->getMessage();
        $i = strpos($m, 'ERROR:');
        return trim($i === false ? $m : substr($m, $i + 6));
    }

    /**
     * Alanları sütun türüne çevirir, bilinmeyen alanları atar, FK'leri denetler.
     * @param array<string,mixed> $raw @return array<string,mixed>
     */
    private function normalize(string $table, array $raw, string $src, bool $partial = false): array
    {
        $cols = $this->schema->cols[$table];
        $row = [];
        if (isset($raw['updated_by_uid']) && isset($cols['updated_by']) && !isset($cols['updated_by_uid'])) {
            $raw['updated_by'] = $raw['updated_by_uid'];
            unset($raw['updated_by_uid']);
        }
        foreach ($raw as $k => $v) {
            $k = (string)$k;
            if (!isset($cols[$k]) && ($v === null || $k === 'demo_seed' || in_array($k, Plan::CONSUMED[$table] ?? [], true))) {
                continue;
            }
            if (!isset($cols[$k])) {
                $this->report['skipped_fields']["$table.$k"] = ($this->report['skipped_fields']["$table.$k"] ?? 0) + 1;
                continue;
            }
            if ($cols[$k]['identity']) {
                continue;
            }
            $row[$k] = $this->value($cols[$k], $v, isset($this->schema->fks[$table][$k]));
        }
        foreach ($row as $c => $v) {
            if ($v === null || !isset($this->schema->fks[$table][$c])) {
                continue;
            }
            [$rt, $rc] = $this->schema->fks[$table][$c];
            if ($rt === $table || isset($this->exists($rt, $rc)[(string)$v])) {
                continue;
            }
            if ($cols[$c]['nullable']) {
                $row[$c] = null;
                $this->warn("yetim_referans:$table.$c");
            } else {
                throw new RowError("$c = $v için $rt kaydı yok");
            }
        }
        if (!$partial) {
            foreach ($cols as $c => $m) {
                if ($m['identity'] || $m['nullable'] || ($row[$c] ?? null) !== null) {
                    continue;
                }
                if ($m['default']) {
                    unset($row[$c]);
                    continue;
                }
                $row[$c] = $this->zero($m['type']);
                if (!array_key_exists($c, $raw)) {
                    $this->warn("varsayilan:$table.$c");
                }
            }
        }
        return $row;
    }

    /** @return array<string,true> */
    private function exists(string $table, string $col): array
    {
        $k = $table . '.' . $col;
        if (!isset($this->refCache[$k])) {
            $this->refCache[$k] = [];
            foreach ($this->db->all("SELECT $col::text AS v FROM $table") as $r) {
                $this->refCache[$k][(string)$r['v']] = true;
            }
        }
        return $this->refCache[$k];
    }

    /** @param array{type:string,nullable:bool} $m @param mixed $v @return mixed */
    private function value(array $m, $v, bool $isFk)
    {
        $t = $m['type'];
        if ($v === '' && $m['nullable']) { // plan §6.1: '' → NULL
            return null;
        }
        if ($isFk && $v === 'all') {
            return null; // eski "tüm acenteler / tüm dükkanlar"
        }
        if ($v === null) {
            return null;
        }
        switch (true) {
            case $t === 'timestamp with time zone' || $t === 'timestamp without time zone':
                return self::ts($v);
            case $t === 'date':
                if ($v instanceof Ts) {
                    return gmdate('Y-m-d', $v->t);
                }
                return is_string($v) && preg_match('/^\d{4}-\d{2}-\d{2}/', $v) === 1 ? substr($v, 0, 10) : null;
            case $t === 'jsonb' || $t === 'json':
                return json_encode(self::plain($v), JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRESERVE_ZERO_FRACTION);
            case $t === 'boolean':
                return ($v === true || $v === 1 || $v === 'true') ? 't' : 'f';
            case in_array($t, ['integer', 'bigint', 'smallint'], true):
                return is_numeric($v) ? (int)$v : null;
            case in_array($t, ['numeric', 'double precision', 'real'], true):
                return is_numeric($v) ? (float)$v : null;
            case str_ends_with($t, '[]'):
                $list = is_array($v) ? array_values($v) : [$v];
                return '{' . implode(',', array_map(static fn($x) => '"' . addcslashes((string)(is_scalar($x) ? $x : json_encode($x)), '"\\') . '"', $list)) . '}';
            default:
                if ($v instanceof Ts) {
                    return $v->toRfc3339();
                }
                return is_scalar($v) ? (is_bool($v) ? ($v ? 'true' : 'false') : (string)$v) : json_encode(self::plain($v), JSON_UNESCAPED_UNICODE);
        }
    }

    /** @param mixed $v */
    private static function ts($v): ?string
    {
        if ($v instanceof Ts) {
            return Db::ts($v->t);
        }
        if (is_int($v) || is_float($v)) {
            $s = (int)$v;
            return Db::ts($s > 100000000000 ? intdiv($s, 1000) : $s); // ms ya da sn
        }
        if (is_string($v) && $v !== '' && strtotime($v) !== false) {
            return $v;
        }
        return null;
    }

    /** @param mixed $v @return mixed */
    private static function plain($v)
    {
        if ($v instanceof Ts) {
            return $v->toRfc3339();
        }
        return is_array($v) ? array_map([self::class, 'plain'], $v) : $v;
    }

    /** @return mixed */
    private function zero(string $t)
    {
        return match (true) {
            $t === 'boolean' => 'f',
            in_array($t, ['integer', 'bigint', 'smallint', 'numeric', 'double precision', 'real'], true) => 0,
            $t === 'timestamp with time zone' => Db::ts($this->now),
            $t === 'date' => gmdate('Y-m-d', $this->now),
            $t === 'jsonb' || $t === 'json' => '{}',
            str_ends_with($t, '[]') => '{}',
            default => '',
        };
    }

    private function warn(string $k): void
    {
        $this->report['warnings'][$k] = ($this->report['warnings'][$k] ?? 0) + 1;
    }

    /** @param array<string,mixed> $extra */
    private function error(string $src, string $msg, array $extra = []): void
    {
        $this->report['errors']++;
        if ($this->errFh !== null) {
            fwrite($this->errFh, json_encode(['src' => $src, 'error' => $msg] + $extra, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES) . "\n");
        }
    }
}

/** @internal */
final class RowError extends \RuntimeException
{
}
