<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\Clock;
use UmreApi\Db;
use UmreApi\Secrets;

/**
 * Lockout'un PostgreSQL karşılığı (auth_attempts tablosu). Davranış aynı:
 *  - (kullanıcı, IP/64, gizli bilgi kuşağı) başına; saldırganın ağı kilitlenir, sahibi başka ağdan girer.
 *  - Sayaç doğrulamadan ÖNCE atomik artırılır (INSERT … ON CONFLICT DO UPDATE … RETURNING n):
 *    paralel isteklerde bir zaman diliminde en fazla max_failed gerçek doğrulama yapılır.
 *  - Sınıra ulaşılınca locked_until yazılır; kilit tam lock_seconds sürer.
 *  - Anahtar kuşağı (auth_secrets.updated_at) içerir: yeni PIN verilince eski kilitler düşer.
 */
final class PgLockout
{
    public function __construct(
        private Db $db,
        private Clock $clock,
        private string $pepper,
        private int $maxFailed = 5,
        private int $lockSeconds = 900
    ) {
    }

    private function key(string $kind, string $uid, string $ipKey, string $gen, ?int $slot = null): string
    {
        return substr(Secrets::mac($this->pepper, "$kind|$uid|$ipKey|$gen|" . ($slot ?? '')), 0, 40);
    }

    private function slot(): int
    {
        return intdiv($this->clock->now(), max(1, $this->lockSeconds));
    }

    public function acquire(string $uid, string $ipKey, string $gen): bool
    {
        $now = $this->clock->now();
        $lu = $this->db->value('SELECT extract(epoch FROM locked_until)::bigint FROM auth_attempts WHERE key = ?', [$this->key('lock', $uid, $ipKey, $gen)]);
        if ($lu !== null && (int)$lu > $now) {
            return false;
        }
        $slot = $this->slot();
        $n = (int)$this->db->value(
            'INSERT INTO auth_attempts (key, user_id, n, expires_at) VALUES (?, ?, 1, ?)
             ON CONFLICT (key) DO UPDATE SET n = auth_attempts.n + 1 RETURNING n',
            [$this->key('n', $uid, $ipKey, $gen, $slot), $uid, Db::ts(($slot + 2) * $this->lockSeconds)]
        );
        if ($n > $this->maxFailed) {
            $this->lock($uid, $ipKey, $gen);
            return false;
        }
        return true;
    }

    public function failed(string $uid, string $ipKey, string $gen): void
    {
        $n = (int)($this->db->value('SELECT n FROM auth_attempts WHERE key = ?', [$this->key('n', $uid, $ipKey, $gen, $this->slot())]) ?? 0);
        if ($n >= $this->maxFailed) {
            $this->lock($uid, $ipKey, $gen);
        }
    }

    public function succeeded(string $uid, string $ipKey, string $gen): void
    {
        $this->db->exec('DELETE FROM auth_attempts WHERE key = ?', [$this->key('n', $uid, $ipKey, $gen, $this->slot())]);
    }

    private function lock(string $uid, string $ipKey, string $gen): void
    {
        $now = $this->clock->now();
        // Var olan kilit uzatılmaz (GREATEST): kilitliyken gelen denemeler süreyi sonsuza itmesin.
        $this->db->exec(
            'INSERT INTO auth_attempts (key, user_id, n, locked_until, expires_at) VALUES (?, ?, 0, ?, ?)
             ON CONFLICT (key) DO UPDATE SET
               locked_until = CASE WHEN auth_attempts.locked_until > ? THEN auth_attempts.locked_until ELSE EXCLUDED.locked_until END,
               expires_at = EXCLUDED.expires_at',
            [$this->key('lock', $uid, $ipKey, $gen), $uid, Db::ts($now + $this->lockSeconds), Db::ts($now + 2 * $this->lockSeconds), Db::ts($now)]
        );
        error_log('Giriş kilidi: uid=' . $uid . ' ağ=' . substr(Secrets::mac($this->pepper, $ipKey), 0, 12) . ' süre=' . $this->lockSeconds . 'sn');
    }
}
