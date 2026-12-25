<?php
declare(strict_types=1);

namespace UmreApi\Modules\Shops;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Auth\RefreshTokens;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Secrets;
use UmreApi\Services;

/**
 * Esnaf hesabı (yalnız süper admin): dükkan başına tek `users` satırı (user_type esnaf, shop_id dolu),
 * giriş kodu `shops.merchant_code` (6 karakter, karışmayan harfler) + 6 haneli PIN (`auth_secrets`, kind pin).
 * Girişi P0b'nin `POST /v1/auth/merchant {merchant_code, pin}` ucu yapar (kod → shops.owner_uid → PIN).
 *
 * Firebase'den farkı: PIN sıfırlama aynı hesapta yeni PIN'dir (oturumlar kapanır); hesap kapatma
 * kullanıcıyı yumuşak siler (işlemlerde kasiyer kaydı olduğu için satır kalır) ve PIN'i siler.
 */
final class MerchantAccountService
{
    private const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

    public function __construct(private readonly Services $s)
    {
    }

    private function db(): Db
    {
        return $this->s->db();
    }

    private static function pin(array $b): string
    {
        $p = $b['pin'] ?? null;
        if ($p === null || $p === '') {
            return Secrets::pin();
        }
        if (!is_string($p) || preg_match('/^\d{6}$/D', $p) !== 1) {
            throw P3::bad('PIN 6 haneli olmalı.');
        }
        if (Secrets::isWeakPin($p)) {
            throw P3::bad('PIN çok kolay tahmin edilir.');
        }
        return $p;
    }

    private function freeCode(Db $d, ?string $keep): string
    {
        if (is_string($keep) && $keep !== '') {
            return $keep;
        }
        for ($i = 0; $i < 20; $i++) {
            $c = Secrets::pick(self::CODE_CHARS, 6);
            if ($d->value('SELECT 1 FROM shops WHERE merchant_code = ?', [$c]) === null) {
                return $c;
            }
        }
        throw new \RuntimeException('Boş esnaf kodu bulunamadı.');
    }

    /** @param array<string,mixed> $r */
    private static function liveOwner(Db $d, array $r): ?string
    {
        $o = $r['owner_uid'] ?? null;
        if (!is_string($o) || $o === '') {
            return null;
        }
        return $d->value("SELECT id FROM users WHERE id = ? AND deleted_at IS NULL AND user_type = 'esnaf'", [$o]) === null ? null : $o;
    }

    /** POST /v1/shops/{id}/merchant-account {pin?} → {uid, merchant_code, pin}. @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, string $shopId, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['pin']);
        $pin = self::pin($b);
        $this->s->throttle('merchant:create:' . $c->uid, 100, 86400);
        $uid = RefreshTokens::newId();
        $now = Db::ts($this->s->clock->now());
        $aid = $this->s->audit()->start($c->actor(), 'merchant_create', 'shop', $shopId, '', ['uid' => $uid]);
        try {
            $out = $this->db()->tx(function (Db $d) use ($c, $shopId, $pin, $uid, $now): array {
                $r = $d->one('SELECT * FROM shops WHERE id = ? FOR UPDATE', [$shopId]);
                if ($r === null) {
                    throw P3::notFound('Dükkan bulunamadı.');
                }
                if (self::liveOwner($d, $r) !== null) {
                    throw P3::conflict('merchant_exists', 'Bu dükkanın esnaf hesabı zaten var.');
                }
                $code = $this->freeCode($d, $r['merchant_code'] ?? null);
                $d->exec(
                    "INSERT INTO users (id, user_type, agency_id, user_name, user_tel, shop_id, auth_provider, created_at, updated_at)
                     VALUES (?, 'esnaf', ?, ?, ?, ?, 'pin', ?, ?)",
                    [$uid, $r['agency_id'], (string)$r['name'], ($r['phone'] ?? '') === '' ? null : $r['phone'], $shopId, $now, $now]
                );
                $this->s->accounts()->storeSecret($uid, 'pin', $pin, $c->uid);
                $d->exec('UPDATE shops SET owner_uid = ?, merchant_code = ?, updated_at = ? WHERE id = ?', [$uid, $code, $now, $shopId]);
                return ['code' => $code, 'name' => (string)$r['name']];
            });
        } catch (\Throwable $e) {
            $this->s->audit()->finish($aid, ['status' => 'failed']);
            throw $e;
        }
        $this->s->audit()->finish($aid, ['status' => 'ok', 'details' => ['uid' => $uid, 'merchant_code' => $out['code']]]);
        return ['uid' => $uid, 'merchant_code' => $out['code'], 'pin' => $pin];
    }

    /** POST /v1/shops/{id}/merchant-account/reset {pin?}: aynı hesaba yeni PIN, tüm oturumlar kapanır. @param array<string,mixed> $b @return array<string,mixed> */
    public function reset(Ctx $c, string $shopId, array $b): array
    {
        Policy::require($c->isSuper());
        Json::only($b, ['pin']);
        $pin = self::pin($b);
        $this->s->throttle('merchant:reset:' . $c->uid, 60, 3600);
        $out = $this->db()->tx(function (Db $d) use ($c, $shopId, $pin): array {
            $r = $d->one('SELECT * FROM shops WHERE id = ? FOR UPDATE', [$shopId]);
            if ($r === null) {
                throw P3::notFound('Dükkan bulunamadı.');
            }
            $uid = self::liveOwner($d, $r);
            if ($uid === null) {
                throw P3::notFound('Bu dükkanın esnaf hesabı yok.');
            }
            $code = $this->freeCode($d, $r['merchant_code'] ?? null);
            $this->s->accounts()->storeSecret($uid, 'pin', $pin, $c->uid);
            $d->exec('UPDATE shops SET merchant_code = ? WHERE id = ?', [$code, $shopId]);
            $this->s->refreshTokens()->revokeAll($uid, 'secret_reset');
            $this->s->authState()->bump($uid);
            $this->s->audit()->record($c->actor(), 'merchant_create', 'shop', $shopId, ['uid' => $uid, 'merchant_code' => $code, 'pin_reset' => true]);
            return ['uid' => $uid, 'code' => $code];
        });
        return ['uid' => $out['uid'], 'merchant_code' => $out['code'], 'pin' => $pin];
    }

    /** DELETE /v1/shops/{id}/merchant-account: hesap kapanır (yumuşak silme, PIN silinir, owner_uid NULL). */
    public function close(Ctx $c, string $shopId): void
    {
        Policy::require($c->isSuper());
        $now = Db::ts($this->s->clock->now());
        $this->db()->tx(function (Db $d) use ($c, $shopId, $now): void {
            $r = $d->one('SELECT * FROM shops WHERE id = ? FOR UPDATE', [$shopId]);
            if ($r === null) {
                throw P3::notFound('Dükkan bulunamadı.');
            }
            $uid = self::liveOwner($d, $r);
            $d->exec('UPDATE shops SET owner_uid = NULL, updated_at = ? WHERE id = ?', [$now, $shopId]);
            if ($uid !== null) {
                $d->exec('UPDATE users SET deleted_at = ?, disabled = true, updated_at = ? WHERE id = ?', [$now, $now, $uid]);
                $d->exec('DELETE FROM auth_secrets WHERE user_id = ?', [$uid]);
                $this->s->refreshTokens()->revokeAll($uid, 'account_closed');
                $this->s->authState()->bump($uid);
            }
            $this->s->audit()->record($c->actor(), 'user_delete', 'shop', $shopId, ['uid' => $uid ?? '', 'user_type' => 'esnaf']);
        });
    }
}
