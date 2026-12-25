<?php
declare(strict_types=1);

namespace UmreApi\Modules\Users;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Services;

/**
 * Hesap açılırken / gizli bilgi yenilenirken üretilen ilk PIN/şifre (web panelinden sonradan dağıtım).
 * AES-256-GCM ile şifreli (anahtar: config 'data_key' base64 32 bayt; yoksa biberden türetilir),
 * ek doğrulama verisi kullanıcı kimliği; 30 gün sonra Maintenance siler.
 * Okuma: global; acente admini yalnız kendi acentesinin misafir/rehber kayıtları.
 */
final class IlkSifreler
{
    public const TTL = 30 * 86400;

    public function __construct(private Services $s)
    {
    }

    private function key(): string
    {
        $k = $this->s->cfg['data_key'] ?? null;
        if (is_string($k) && $k !== '') {
            $raw = base64_decode($k, true);
            if ($raw === false || strlen($raw) !== 32) {
                throw new \RuntimeException('data_key base64 32 bayt olmalı.');
            }
            return $raw;
        }
        return hash_hmac('sha256', 'ilk_sifreler.v1', $this->s->pepper(), true);
    }

    public function encrypt(string $uid, string $plain): string
    {
        $nonce = random_bytes(12);
        $tag = '';
        $ct = openssl_encrypt($plain, 'aes-256-gcm', $this->key(), OPENSSL_RAW_DATA, $nonce, $tag, $uid, 16);
        if ($ct === false) {
            throw new \RuntimeException('ilk şifre şifrelenemedi.');
        }
        return base64_encode($nonce . $ct . $tag);
    }

    public function decrypt(string $uid, string $enc): ?string
    {
        $raw = base64_decode($enc, true);
        if ($raw === false || strlen($raw) < 29) {
            return null;
        }
        $p = openssl_decrypt(substr($raw, 12, -16), 'aes-256-gcm', $this->key(), OPENSSL_RAW_DATA, substr($raw, 0, 12), substr($raw, -16), $uid);
        return $p === false ? null : $p;
    }

    /** Hesap açma / yenileme işlemi içinde çağrılır. */
    public function put(Db $d, string $uid, ?string $agency, string $type, string $loginId, string $secret): void
    {
        $now = $this->s->clock->now();
        $d->exec(
            'INSERT INTO ilk_sifreler (user_id, agency_id, user_type, login_id, sifre_enc, created_at, expires_at)
             VALUES (?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT (user_id) DO UPDATE SET agency_id = EXCLUDED.agency_id, user_type = EXCLUDED.user_type,
               login_id = EXCLUDED.login_id, sifre_enc = EXCLUDED.sifre_enc, created_at = EXCLUDED.created_at, expires_at = EXCLUDED.expires_at',
            [$uid, $agency, $type, $loginId, $this->encrypt($uid, $secret), Db::ts($now), Db::ts($now + self::TTL)]
        );
    }

    /** @param array<string,mixed> $r */
    private function canSee(Ctx $c, array $r): bool
    {
        return $c->isGlobal()
            || ($c->isAgencyAdmin() && Policy::myAgency($c, $r['agency_id'] ?? null) && in_array($r['user_type'], ['misafir', 'rehber'], true));
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private function dto(array $r): array
    {
        return [
            'user_id' => $r['user_id'],
            'user_name' => $r['user_name'] ?? null,
            'agency_id' => $r['agency_id'],
            'user_type' => $r['user_type'],
            'login_id' => $r['login_id'],
            'sifre' => $this->decrypt((string)$r['user_id'], (string)$r['sifre_enc']),
            'created_at' => Db::iso($r['created_at']),
            'expires_at' => Db::iso($r['expires_at']),
        ];
    }

    /** @return list<array<string,mixed>> */
    public function list(Ctx $c, ?string $agency): array
    {
        if ($c->isAgencyAdmin()) {
            Policy::require($c->agency !== null && ($agency === null || $agency === $c->agency));
            $agency = $c->agency;
        } else {
            Policy::require($c->isGlobal());
        }
        $sql = 'SELECT i.*, u.user_name FROM ilk_sifreler i JOIN users u ON u.id = i.user_id
                WHERE i.expires_at > ? AND u.deleted_at IS NULL';
        $p = [Db::ts($this->s->clock->now())];
        if ($agency !== null) {
            $sql .= ' AND i.agency_id = ?';
            $p[] = $agency;
        }
        $out = [];
        foreach ($this->s->db()->all($sql . ' ORDER BY i.created_at DESC, i.user_id LIMIT 5000', $p) as $r) {
            if ($this->canSee($c, $r)) {
                $out[] = $this->dto($r);
            }
        }
        return $out;
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $uid): array
    {
        $r = $this->s->db()->one(
            'SELECT i.*, u.user_name FROM ilk_sifreler i JOIN users u ON u.id = i.user_id WHERE i.user_id = ? AND i.expires_at > ? AND u.deleted_at IS NULL',
            [$uid, Db::ts($this->s->clock->now())]
        );
        if ($r === null || !$this->canSee($c, $r)) {
            throw In::notFound('İlk şifre');
        }
        return $this->dto($r);
    }

    public function delete(Ctx $c, string $uid): void
    {
        $r = $this->s->db()->one('SELECT * FROM ilk_sifreler WHERE user_id = ?', [$uid]);
        if ($r === null || !$this->canSee($c, $r)) {
            throw In::notFound('İlk şifre');
        }
        $this->s->db()->exec('DELETE FROM ilk_sifreler WHERE user_id = ?', [$uid]);
    }
}
