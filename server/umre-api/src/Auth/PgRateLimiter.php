<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\Clock;
use UmreApi\Db;
use UmreApi\HitLimiter;

/**
 * RateLimiter'ın PostgreSQL karşılığı (rate_limit_hits, UNLOGGED). Kayan pencere günlüğü, dosya
 * sürümüyle aynı anlam: pencerede limit kadar kayıt varsa reddedilir, retry_after en eski kaydın
 * pencereden çıkmasına kalan süredir. Anahtar başına işlem içi danışma kilidi
 * (pg_advisory_xact_lock) paralel isteklerde sayımı kesinleştirir. Anahtar sha256 ile saklanır.
 * Eski kayıtların temizliği Maintenance'ta (istek yolunda yalnız bu anahtarın eskileri silinir).
 */
final class PgRateLimiter implements HitLimiter
{
    public function __construct(private Db $db, private Clock $clock)
    {
    }

    public function hit(string $key, int $limit, int $windowSeconds): int
    {
        $h = hash('sha256', $key);
        $now = $this->clock->now();
        return $this->db->tx(function (Db $db) use ($h, $limit, $windowSeconds, $now): int {
            $db->run('SELECT pg_advisory_xact_lock(hashtextextended(?, 42))', [$h]);
            $db->exec('DELETE FROM rate_limit_hits WHERE key = ? AND at <= ?', [$h, Db::ts($now - $windowSeconds)]);
            $r = $db->one('SELECT count(*)::int AS n, extract(epoch FROM min(at))::bigint AS oldest FROM rate_limit_hits WHERE key = ?', [$h]);
            if ((int)$r['n'] >= $limit) {
                return max(1, (int)$r['oldest'] + $windowSeconds - $now);
            }
            $db->exec('INSERT INTO rate_limit_hits (key, at) VALUES (?, ?)', [$h, Db::ts($now)]);
            return 0;
        });
    }
}
