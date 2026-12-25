<?php
declare(strict_types=1);

namespace UmreApi;

/**
 * sql/NNN_*.sql göç dosyalarını sırayla uygular; uygulananlar schema_migrations'a yazılır.
 * İdempotent: ikinci çalıştırma hiçbir şey yapmaz. Aynı anda iki çalıştırma danışma kilidiyle
 * (pg_advisory_lock) sıraya girer.
 *
 * Dosya kendi BEGIN/COMMIT'ini içerebilir (psql ile de çalışsın diye); içermiyorsa burada tek
 * işleme sarılır. Sürüm satırı dosyada yoksa burada eklenir (ON CONFLICT DO NOTHING).
 */
final class Migrator
{
    private const LOCK_KEY = 7_220_014_601; // sabit, rastgele

    public function __construct(private Db $db, private string $dir)
    {
    }

    /** @return list<string> sıralı sürüm adları (dosya adı, .sql olmadan) */
    public function available(): array
    {
        $out = [];
        foreach (glob(rtrim($this->dir, '/\\') . '/[0-9][0-9][0-9]_*.sql') ?: [] as $f) {
            $out[] = basename($f, '.sql');
        }
        sort($out, SORT_STRING);
        return $out;
    }

    /** @return list<string> */
    public function applied(): array
    {
        if ($this->db->value("SELECT to_regclass('public.schema_migrations')::text") === null) {
            return [];
        }
        return array_map('strval', array_column($this->db->all('SELECT version FROM schema_migrations ORDER BY version'), 'version'));
    }

    /** @return list<string> bekleyen sürümler */
    public function pending(): array
    {
        return array_values(array_diff($this->available(), $this->applied()));
    }

    /**
     * @param callable(string):void|null $log
     * @return list<string> bu çalıştırmada uygulananlar
     */
    public function migrate(?callable $log = null): array
    {
        $log ??= static function (string $s): void {
        };
        $this->db->run('SELECT pg_advisory_lock(?)', [self::LOCK_KEY]);
        $done = [];
        try {
            foreach ($this->pending() as $v) {
                $sql = (string)file_get_contents(rtrim($this->dir, '/\\') . '/' . $v . '.sql');
                $q = $this->db->pdo()->quote($v);
                $record = "INSERT INTO schema_migrations (version) VALUES ($q) ON CONFLICT DO NOTHING;";
                if (preg_match('/^\s*BEGIN\s*;/mi', $sql) === 1) {
                    $script = $sql . "\n" . $record;
                } else {
                    $script = "BEGIN;\n" . $sql . "\n;" . $record . "\nCOMMIT;";
                }
                $log("uygulanıyor: $v");
                try {
                    $this->db->execScript($script);
                } catch (\Throwable $e) {
                    try {
                        $this->db->execScript('ROLLBACK');
                    } catch (\Throwable $e2) {
                        // işlem yoksa sorun değil
                    }
                    throw new \RuntimeException("Göç başarısız ($v): " . $e->getMessage(), 0, $e);
                }
                if (!in_array($v, $this->applied(), true)) {
                    throw new \RuntimeException("Göç uygulandı ama schema_migrations'a yazılmadı: $v");
                }
                $done[] = $v;
            }
        } finally {
            $this->db->run('SELECT pg_advisory_unlock(?)', [self::LOCK_KEY]);
        }
        return $done;
    }
}
