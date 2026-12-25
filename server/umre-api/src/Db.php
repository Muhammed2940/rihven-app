<?php
declare(strict_types=1);

namespace UmreApi;

/**
 * PostgreSQL erişimi (PDO pgsql). Bağlantı ilk sorguda açılır (tembel); /v1/health gibi DB'siz
 * uçlar bağlantı maliyeti ödemez.
 *
 * - Yalnız hazırlanmış ifadeler: run('... WHERE id = :id', ['id' => $x]) ya da ? yer tutucuları.
 * - Değer türleri: bool -> PARAM_BOOL, int -> PARAM_INT, null -> PARAM_NULL, diğerleri metin.
 * - tx(fn): BEGIN … COMMIT; iç içe çağrıda SAVEPOINT. Serileştirme hatası (40001) ve kilitlenme
 *   (40P01) en dıştaki işlemde birkaç kez yeniden denenir. Yarış koruması için SERIALIZABLE
 *   yerine gerektiğinde SELECT … FOR UPDATE ya da INSERT … ON CONFLICT kullanılır.
 * - Oturum: UTC saat dilimi, statement_timeout, application_name.
 */
class Db
{
    private ?\PDO $pdo = null;
    private int $depth = 0;

    /** @param array<string,mixed> $opts statement_timeout_ms, application_name */
    public function __construct(
        private string $dsn,
        private ?string $user = null,
        private ?string $pass = null,
        private array $opts = []
    ) {
    }

    /** config.php'deki db_dsn yoksa null. @param array<string,mixed> $cfg */
    public static function fromConfig(array $cfg): ?self
    {
        $dsn = $cfg['db_dsn'] ?? null;
        if (!is_string($dsn) || $dsn === '') {
            return null;
        }
        if (!str_starts_with($dsn, 'pgsql:')) {
            throw new \RuntimeException('config.php: db_dsn "pgsql:" ile başlamalı.');
        }
        return new self(
            $dsn,
            is_string($cfg['db_user'] ?? null) ? $cfg['db_user'] : null,
            is_string($cfg['db_pass'] ?? null) ? $cfg['db_pass'] : null,
            ['statement_timeout_ms' => (int)($cfg['db_statement_timeout_ms'] ?? 10000)]
        );
    }

    public function pdo(): \PDO
    {
        if ($this->pdo !== null) {
            return $this->pdo;
        }
        if (!extension_loaded('pdo_pgsql')) {
            throw new DbUnavailable('pdo_pgsql eklentisi yüklü değil.');
        }
        $dsn = $this->dsn;
        if (!str_contains($dsn, 'connect_timeout')) {
            $dsn .= (str_ends_with($dsn, ':') || str_ends_with($dsn, ';') ? '' : ';') . 'connect_timeout=5';
        }
        try {
            $pdo = new \PDO($dsn, $this->user, $this->pass, [
                \PDO::ATTR_ERRMODE => \PDO::ERRMODE_EXCEPTION,
                \PDO::ATTR_DEFAULT_FETCH_MODE => \PDO::FETCH_ASSOC,
                \PDO::ATTR_EMULATE_PREPARES => false,
                \PDO::ATTR_STRINGIFY_FETCHES => false,
            ]);
        } catch (\PDOException $e) {
            // Bağlantı ayrıntısı (sunucu, kullanıcı) yalnız logda.
            error_log('PostgreSQL bağlantısı kurulamadı: ' . $e->getMessage());
            throw new DbUnavailable('Veritabanına bağlanılamadı.');
        }
        $timeout = max(0, (int)($this->opts['statement_timeout_ms'] ?? 10000));
        $app = preg_replace('/[^A-Za-z0-9_-]/', '', (string)($this->opts['application_name'] ?? 'umre-api'));
        $pdo->exec("SET TIME ZONE 'UTC'; SET statement_timeout = $timeout; SET application_name = '$app'");
        return $this->pdo = $pdo;
    }

    /** @param array<int|string,mixed> $params */
    public function run(string $sql, array $params = []): \PDOStatement
    {
        $st = $this->pdo()->prepare($sql);
        foreach ($params as $k => $v) {
            $name = is_int($k) ? $k + 1 : (str_starts_with($k, ':') ? $k : ':' . $k);
            $type = match (true) {
                is_bool($v) => \PDO::PARAM_BOOL,
                is_int($v) => \PDO::PARAM_INT,
                $v === null => \PDO::PARAM_NULL,
                default => \PDO::PARAM_STR,
            };
            if (is_float($v)) {
                $v = (string)$v;
            } elseif (is_array($v)) {
                $v = json_encode($v, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
            }
            $st->bindValue($name, $v, $type);
        }
        $st->execute();
        return $st;
    }

    /** @param array<int|string,mixed> $params @return array<string,mixed>|null */
    public function one(string $sql, array $params = []): ?array
    {
        $r = $this->run($sql, $params)->fetch();
        return is_array($r) ? $r : null;
    }

    /** @param array<int|string,mixed> $params @return list<array<string,mixed>> */
    public function all(string $sql, array $params = []): array
    {
        return $this->run($sql, $params)->fetchAll();
    }

    /** İlk satırın ilk sütunu (satır yoksa null). @param array<int|string,mixed> $params */
    public function value(string $sql, array $params = []): mixed
    {
        $v = $this->run($sql, $params)->fetchColumn();
        return $v === false ? null : $v;
    }

    /** Etkilenen satır sayısı. @param array<int|string,mixed> $params */
    public function exec(string $sql, array $params = []): int
    {
        return $this->run($sql, $params)->rowCount();
    }

    /** Parametresiz, çok ifadeli SQL (göç dosyaları). */
    public function execScript(string $sql): void
    {
        $this->pdo()->exec($sql);
    }

    public function inTx(): bool
    {
        return $this->depth > 0;
    }

    /**
     * @template T
     * @param callable(Db):T $fn
     * @return T
     */
    public function tx(callable $fn, int $retries = 3): mixed
    {
        if ($this->depth > 0) {
            $sp = 'sp' . $this->depth;
            $this->pdo()->exec("SAVEPOINT $sp");
            $this->depth++;
            try {
                $r = $fn($this);
                $this->depth--;
                $this->pdo()->exec("RELEASE SAVEPOINT $sp");
                return $r;
            } catch (\Throwable $e) {
                $this->depth--;
                try {
                    $this->pdo()->exec("ROLLBACK TO SAVEPOINT $sp");
                } catch (\Throwable $e2) {
                    // dış işlem zaten bozuk; dıştaki catch geri alır
                }
                throw $e;
            }
        }
        for ($attempt = 0; ; $attempt++) {
            $this->pdo()->beginTransaction();
            $this->depth = 1;
            try {
                $r = $fn($this);
                $this->depth = 0;
                $this->pdo()->commit();
                return $r;
            } catch (\Throwable $e) {
                $this->depth = 0;
                if ($this->pdo()->inTransaction()) {
                    try {
                        $this->pdo()->rollBack();
                    } catch (\Throwable $e2) {
                        // bağlantı koptuysa geri alma da başarısız olur
                    }
                }
                if ($attempt < $retries && self::isRetryable($e)) {
                    usleep(random_int(5_000, 30_000) * ($attempt + 1));
                    continue;
                }
                throw $e;
            }
        }
    }

    public static function isRetryable(\Throwable $e): bool
    {
        return $e instanceof \PDOException && in_array(self::sqlState($e), ['40001', '40P01'], true);
    }

    public static function sqlState(\Throwable $e): string
    {
        if ($e instanceof \PDOException) {
            $s = $e->errorInfo[0] ?? null;
            return is_string($s) ? $s : (string)$e->getCode();
        }
        return '';
    }

    /** 23505: UNIQUE ihlali. */
    public static function isUniqueViolation(\Throwable $e): bool
    {
        return self::sqlState($e) === '23505';
    }

    /** Sağlık denetimi: bağlanır ve SELECT 1 çalıştırır. */
    public function ping(): bool
    {
        try {
            return (int)$this->value('SELECT 1') === 1;
        } catch (\Throwable $e) {
            error_log('DB ping başarısız: ' . $e->getMessage());
            return false;
        }
    }

    /** Unix sn -> timestamptz parametresi (UTC ISO). */
    public static function ts(int $t): string
    {
        return gmdate('Y-m-d\TH:i:s\Z', $t);
    }

    /** timestamptz değerini (PDO metni) ISO-8601 UTC 'Z' biçimine çevirir; null kalır. */
    public static function iso(mixed $v): ?string
    {
        if ($v === null || $v === '') {
            return null;
        }
        $t = strtotime((string)$v);
        return $t === false ? null : gmdate('Y-m-d\TH:i:s\Z', $t);
    }

    /** timestamptz -> unix sn (null kalır). */
    public static function epoch(mixed $v): ?int
    {
        if ($v === null || $v === '') {
            return null;
        }
        $t = strtotime((string)$v);
        return $t === false ? null : $t;
    }
}
