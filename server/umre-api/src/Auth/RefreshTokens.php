<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\Clock;
use UmreApi\Db;
use UmreApi\Jwt;

/**
 * Yenileme jetonları (auth_refresh_tokens), plan §3.3:
 *  - 32 bayt rastgele, base64url (43 karakter), opak. Yalnız SHA-256 özeti saklanır.
 *  - Her kullanımda yenisi verilir (dönüşüm): eskisi revoked_at + revoke_reason='rotated' +
 *    replaced_by ile işaretlenir. Kayan ömür (varsayılan 60 gün).
 *  - Kullanılmış (rotated) jeton tekrar gelirse çalınma sayılır: TÜM aile iptal edilir.
 *  - Aile (family_id) bir girişte doğar; amr ve auth_time aile boyunca korunur.
 *  - Dönüşüm satır kilidiyle (FOR UPDATE) yapılır: aynı jetonla paralel iki istekten yalnız biri
 *    yeni jeton alır, ikincisi "yeniden kullanım" olarak aileyi düşürür.
 */
final class RefreshTokens
{
    public const OK = 'ok';
    public const INVALID = 'invalid';
    public const REUSED = 'reused';
    /** Az önce döndürülmüş jeton yeniden geldi (aynı cihazda iki isolate yarıştı): aile iptal edilmez. */
    public const RACE = 'race';
    public const RACE_GRACE = 30;

    public function __construct(private Db $db, private Clock $clock, private int $ttl = 5184000)
    {
    }

    public function ttl(): int
    {
        return $this->ttl;
    }

    public static function hashOf(string $token): string
    {
        return hash('sha256', $token);
    }

    public static function wellFormed(mixed $t): bool
    {
        return is_string($t) && preg_match('/^[A-Za-z0-9_-]{43}$/D', $t) === 1;
    }

    /**
     * @param array{device_id?:?string,platform?:?string,user_agent?:?string,ip_hash?:?string} $meta
     * @return array{token:string,id:string,family:string}
     */
    public function issue(string $uid, string $amr, int $authTime, ?string $family = null, array $meta = []): array
    {
        $token = Jwt::b64e(random_bytes(32));
        $family ??= self::newId();
        $id = self::newId();
        $now = $this->clock->now();
        $this->db->exec(
            'INSERT INTO auth_refresh_tokens (id, user_id, family_id, token_hash, device_id, platform, user_agent, ip_hash,
                                              created_at, expires_at, amr, auth_time)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [$id, $uid, $family, self::hashOf($token), $meta['device_id'] ?? null, $meta['platform'] ?? null,
             isset($meta['user_agent']) ? mb_substr((string)$meta['user_agent'], 0, 200) : null, $meta['ip_hash'] ?? null,
             Db::ts($now), Db::ts($now + $this->ttl), $amr, Db::ts($authTime)]
        );
        return ['token' => $token, 'id' => $id, 'family' => $family];
    }

    /**
     * Jetonu döndürür.
     * @param array{device_id?:?string,platform?:?string,user_agent?:?string,ip_hash?:?string} $meta
     * @return array{status:string,token?:string,family?:string,user_id?:string,amr?:string,auth_time?:int}
     */
    public function rotate(string $token, array $meta = []): array
    {
        if (!self::wellFormed($token)) {
            return ['status' => self::INVALID];
        }
        $now = $this->clock->now();
        return $this->db->tx(function (Db $db) use ($token, $meta, $now): array {
            $r = $db->one(
                'SELECT t.id, t.user_id, t.family_id, t.amr, extract(epoch FROM t.auth_time)::bigint AS auth_time,
                        extract(epoch FROM t.expires_at)::bigint AS expires_at, t.revoked_at, t.revoke_reason,
                        extract(epoch FROM t.revoked_at)::bigint AS revoked_epoch,
                        t.device_id, t.platform, u.disabled, u.deleted_at
                 FROM auth_refresh_tokens t JOIN users u ON u.id = t.user_id
                 WHERE t.token_hash = ? FOR UPDATE OF t',
                [self::hashOf($token)]
            );
            if ($r === null) {
                return ['status' => self::INVALID];
            }
            if ($r['revoked_at'] !== null) {
                if ($r['revoke_reason'] === 'rotated' && (int)$r['revoked_epoch'] >= $now - self::RACE_GRACE) {
                    // Arka plan servisi ile uygulama aynı anda yeniledi: istemci saklanan yeni jetonu okuyup yeniden dener.
                    return ['status' => self::RACE, 'user_id' => (string)$r['user_id'], 'family' => (string)$r['family_id']];
                }
                if ($r['revoke_reason'] === 'rotated') {
                    $this->revokeFamilyIn($db, (string)$r['family_id'], 'reuse');
                    return ['status' => self::REUSED, 'user_id' => (string)$r['user_id'], 'family' => (string)$r['family_id']];
                }
                return ['status' => self::INVALID];
            }
            if ((int)$r['expires_at'] <= $now) {
                return ['status' => self::INVALID];
            }
            if ($r['disabled'] === true || $r['deleted_at'] !== null) {
                $this->revokeFamilyIn($db, (string)$r['family_id'], 'account_disabled');
                return ['status' => self::INVALID];
            }
            $meta += ['device_id' => $r['device_id'], 'platform' => $r['platform']];
            $new = $this->issue((string)$r['user_id'], (string)$r['amr'], (int)$r['auth_time'], (string)$r['family_id'], $meta);
            $db->exec(
                'UPDATE auth_refresh_tokens SET revoked_at = ?, revoke_reason = \'rotated\', replaced_by = ?, last_used_at = ? WHERE id = ?',
                [Db::ts($now), $new['id'], Db::ts($now), $r['id']]
            );
            return ['status' => self::OK, 'token' => $new['token'], 'family' => $new['family'], 'user_id' => (string)$r['user_id'],
                    'amr' => (string)$r['amr'], 'auth_time' => (int)$r['auth_time']];
        });
    }

    private function revokeFamilyIn(Db $db, string $family, string $reason): int
    {
        return $db->exec(
            'UPDATE auth_refresh_tokens SET revoked_at = ?, revoke_reason = ? WHERE family_id = ? AND revoked_at IS NULL',
            [Db::ts($this->clock->now()), $reason, $family]
        );
    }

    public function revokeFamily(string $family, string $reason): int
    {
        return $this->revokeFamilyIn($this->db, $family, $reason);
    }

    /** Jetonun ailesini iptal eder (çıkış). @return ?string iptal edilen ailenin sahibi */
    public function revokeByToken(string $token, string $reason = 'logout'): ?string
    {
        if (!self::wellFormed($token)) {
            return null;
        }
        $r = $this->db->one('SELECT user_id, family_id FROM auth_refresh_tokens WHERE token_hash = ?', [self::hashOf($token)]);
        if ($r === null) {
            return null;
        }
        $this->revokeFamily((string)$r['family_id'], $reason);
        return (string)$r['user_id'];
    }

    public function revokeAll(string $uid, string $reason): int
    {
        return $this->db->exec(
            'UPDATE auth_refresh_tokens SET revoked_at = ?, revoke_reason = ? WHERE user_id = ? AND revoked_at IS NULL',
            [Db::ts($this->clock->now()), $reason, $uid]
        );
    }

    public static function newId(): string
    {
        $b = random_bytes(16);
        $b[6] = chr((ord($b[6]) & 0x0f) | 0x40);
        $b[8] = chr((ord($b[8]) & 0x3f) | 0x80);
        return vsprintf('%s%s-%s-%s-%s-%s%s%s', str_split(bin2hex($b), 4));
    }
}
