<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\ApiException;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Me\MeService;
use UmreApi\Request;
use UmreApi\Secrets;
use UmreApi\Services;

/**
 * PostgreSQL kimlik akışları (plan §3; sözleşme: API_SOZLESME.md §2). Firebase'e bağımlılık yok;
 * yalnız geçiş döneminde ('pg_bridge_firebase') girişte ek olarak Firebase custom token döner.
 */
final class AuthService
{
    public const MSG_INVALID = 'Kullanıcı ID veya PIN hatalı ya da çok fazla deneme yapıldı; biraz sonra tekrar deneyin.';

    public function __construct(private Services $s)
    {
    }

    private function cfgInt(string $k): int
    {
        return (int)$this->s->cfg[$k];
    }

    private function invalid(): ApiException
    {
        return new ApiException(401, 'invalid_credentials', self::MSG_INVALID);
    }

    // ------------------------------------------------------------------ istek bağlamı

    /**
     * Bearer erişim jetonunu doğrular ve çağıranı users satırından yükler.
     * @param int|null $maxAuthAge auth_time en fazla bu kadar sn önce olmalı (yönetim uçları)
     */
    public function authenticate(Request $req, ?int $maxAuthAge = null): Ctx
    {
        if (preg_match('/^Bearer\s+(\S+)$/i', $req->header('authorization'), $m) !== 1) {
            throw new ApiException(401, 'unauthorized', 'Bu işlem için giriş yapmalısınız.');
        }
        $c = $this->s->tokens()->verify($m[1]);
        $row = $this->s->db()->one(
            'SELECT u.*, COALESCE(st.token_gen, 1) AS token_gen
             FROM users u LEFT JOIN auth_user_state st ON st.user_id = u.id WHERE u.id = ?',
            [$c['sub']]
        );
        if ($row === null || $row['deleted_at'] !== null) {
            throw new ApiException(401, 'invalid_token', 'Oturum geçersiz ya da süresi dolmuş. Lütfen yeniden giriş yapın.');
        }
        if ($c['gen'] < (int)$row['token_gen']) {
            throw new ApiException(401, 'token_revoked', 'Oturumunuz kapatıldı. Lütfen yeniden giriş yapın.');
        }
        if ($row['disabled'] === true) {
            throw new ApiException(403, 'account_disabled', 'Hesabınız devre dışı bırakılmış.');
        }
        if ($maxAuthAge !== null && $this->s->clock->now() - $c['auth_time'] > $maxAuthAge) {
            throw new ApiException(401, 'reauth_required', 'Güvenlik için çıkış yapıp yeniden giriş yapmanız gerekiyor.');
        }
        unset($row['token_gen']);
        $root = $this->s->rootUid();
        return Ctx::fromUser($row, $c['amr'], $root !== null && Secrets::equals($root, $c['sub']), $c['auth_time'], $c['sid']);
    }

    // ------------------------------------------------------------------ yardımcılar

    /** @param array<string,mixed> $b @return array{device_id:?string,platform:?string,user_agent:?string,ip_hash:string} */
    private function meta(Request $req, array $b): array
    {
        $d = $b['device'] ?? null;
        if ($d !== null && !is_array($d)) {
            throw new ApiException(400, 'invalid_request', 'device bir nesne olmalı.');
        }
        $id = $d['id'] ?? null;
        $pf = $d['platform'] ?? null;
        if (($id !== null && (!is_string($id) || preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $id) !== 1))
            || ($pf !== null && !in_array($pf, ['android', 'ios', 'web', 'diger'], true))) {
            throw new ApiException(400, 'invalid_request', 'device alanı geçersiz.');
        }
        return [
            'device_id' => $id,
            'platform' => $pf,
            'user_agent' => $req->header('user-agent') !== '' ? $req->header('user-agent') : null,
            'ip_hash' => substr(Secrets::mac($this->s->pepper(), Request::ipKey($req->ip)), 0, 32),
        ];
    }

    /** @return array{access_token:string,token_type:string,expires_in:int,refresh_token:string,refresh_expires_in:int} */
    private function pair(string $uid, string $amr, int $authTime, string $refresh, string $family): array
    {
        $t = $this->s->tokens();
        return [
            'access_token' => $t->issue($uid, $amr, $this->s->authState()->gen($uid), $family, $authTime),
            'token_type' => 'Bearer',
            'expires_in' => $t->ttl(),
            'refresh_token' => $refresh,
            'refresh_expires_in' => $this->s->refreshTokens()->ttl(),
        ];
    }

    /** Yeni oturum ailesi + yanıt (jeton çifti, me, isteğe bağlı firebase_token). @param array<string,mixed> $meta @param array<string,mixed> $extra */
    private function session(string $uid, string $amr, array $meta, array $extra = []): array
    {
        $now = $this->s->clock->now();
        // Jeton imzası anahtar eksikse refresh kaydından ÖNCE başarısız olsun.
        $this->s->tokens();
        $r = $this->s->refreshTokens()->issue($uid, $amr, $now, null, $meta);
        $out = $this->pair($uid, $amr, $now, $r['token'], $r['family']) + $extra;
        $ctx = $this->ctxFor($uid, $amr, $now, $r['family']);
        $out['me'] = (new MeService($this->s))->me($ctx);
        if (($this->s->cfg['pg_bridge_firebase'] ?? false) === true && $this->s->minter !== null) {
            try {
                $out['firebase_token'] = $this->s->minter->mint($uid);
            } catch (\Throwable $e) {
                error_log('Firebase köprü jetonu üretilemedi: ' . $e->getMessage());
            }
        }
        return $out;
    }

    private function ctxFor(string $uid, string $amr, int $authTime, string $sid): Ctx
    {
        $row = $this->s->db()->one('SELECT * FROM users WHERE id = ?', [$uid]);
        if ($row === null) {
            throw $this->invalid();
        }
        $root = $this->s->rootUid();
        return Ctx::fromUser($row, $amr, $root !== null && Secrets::equals($root, $uid), $authTime, $sid);
    }

    // ------------------------------------------------------------------ uçlar

    /** POST /v1/auth/login */
    public function login(Request $req): array
    {
        $ipKey = Request::ipKey($req->ip);
        $this->s->throttle('login:global', $this->cfgInt('global_limit'), $this->cfgInt('global_window'));
        $this->s->throttle('login:ip:' . $ipKey, $this->cfgInt('ip_limit'), $this->cfgInt('ip_window'));
        $b = Json::body($req);
        $id = $b['login_id'] ?? null;
        $secret = $b['secret'] ?? null;
        if (!is_string($id) || !is_string($secret)) {
            throw new ApiException(400, 'invalid_request', 'Kullanıcı ID ve şifre gerekli.');
        }
        $meta = $this->meta($req, $b);
        $acc = $this->s->accounts();
        $byTc = ($this->s->cfg['login_by_tc'] ?? true) === true && PgAccounts::isTc($id);
        if ((!Secrets::isLoginId($id) && !$byTc) || strlen($secret) > 128 || $secret === '') {
            $acc->burn($secret);
            throw $this->invalid();
        }
        $row = $this->s->db()->one(
            'SELECT u.id, u.disabled, u.deleted_at, s.kind, s.algo, s.hash, s.legacy_salt, s.must_change, s.updated_at::text AS gen
             FROM users u JOIN auth_secrets s ON s.user_id = u.id
             WHERE ' . ($byTc ? 'u.user_tc = ? AND u.deleted_at IS NULL' : 'u.login_id = ?'),
            [$id]
        );
        // Kimlik başına sınır: kayıtlı olsun olmasın her kimlik sayılır (anahtar HMAC'li). Bulunan
        // hesapta anahtar uid'dir: aynı kişi ID ve TC ile ayrı ayrı sınır kazanamaz.
        $limKey = 'login:id:' . Secrets::mac($this->s->pepper(), $row !== null ? 'uid:' . $row['id'] : $id);
        $idLimited = $this->s->limiter->hit($limKey, $this->cfgInt('account_limit'), $this->cfgInt('account_window')) > 0;
        if ($row === null) {
            $acc->burn($secret);
            throw $this->invalid();
        }
        return $this->finishLogin($row, $secret, $ipKey, $idLimited, $meta);
    }

    /** POST /v1/auth/merchant {merchant_code, pin}: dükkan kodu + PIN; sınır ve kilit /auth/login ile aynı. */
    public function merchant(Request $req): array
    {
        $ipKey = Request::ipKey($req->ip);
        $this->s->throttle('login:global', $this->cfgInt('global_limit'), $this->cfgInt('global_window'));
        $this->s->throttle('login:ip:' . $ipKey, $this->cfgInt('ip_limit'), $this->cfgInt('ip_window'));
        $b = Json::body($req);
        $code = $b['merchant_code'] ?? null;
        $secret = $b['pin'] ?? null;
        if (!is_string($code) || !is_string($secret)) {
            throw new ApiException(400, 'invalid_request', 'Esnaf kodu ve PIN gerekli.');
        }
        $meta = $this->meta($req, $b);
        $acc = $this->s->accounts();
        $code = strtoupper(trim($code));
        if (preg_match('/^[A-Z0-9]{4,12}$/D', $code) !== 1 || strlen($secret) > 128 || $secret === '') {
            $acc->burn($secret);
            throw $this->invalid();
        }
        $row = $this->s->db()->one(
            'SELECT u.id, u.disabled, u.deleted_at, s.kind, s.algo, s.hash, s.legacy_salt, s.must_change, s.updated_at::text AS gen
             FROM shops sh
             JOIN users u ON u.id = sh.owner_uid AND u.shop_id = sh.id AND u.user_type = \'esnaf\'
             JOIN auth_secrets s ON s.user_id = u.id
             WHERE sh.merchant_code = ?',
            [$code]
        );
        $limKey = 'login:id:' . Secrets::mac($this->s->pepper(), $row !== null ? 'uid:' . $row['id'] : 'merchant:' . $code);
        $idLimited = $this->s->limiter->hit($limKey, $this->cfgInt('account_limit'), $this->cfgInt('account_window')) > 0;
        if ($row === null) {
            $acc->burn($secret);
            throw $this->invalid();
        }
        return $this->finishLogin($row, $secret, $ipKey, $idLimited, $meta);
    }

    /**
     * Bulunan hesap için kilit, doğrulama ve oturum açma (login ve merchant ortak).
     * @param array<string,mixed> $row
     * @param array<string,mixed> $meta
     */
    private function finishLogin(array $row, string $secret, string $ipKey, bool $idLimited, array $meta): array
    {
        $acc = $this->s->accounts();
        $uid = (string)$row['id'];
        // Taşınan (pahalı) özet: hesap ve IP başına ayrı, sıkı sınır; aşımda türetme hiç çalışmaz.
        if ($row['algo'] === 'firebase_scrypt' && $this->legacyLimited($uid, $ipKey) > 0) {
            error_log('Giriş reddi (taşınan özet sınırı): uid=' . $uid);
            throw $this->invalid();
        }
        $staff = $row['kind'] === 'password';
        // Personel hesabı kimlik genelinde asla kilitlenmez (kilit DoS'u); yalnız (hesap, ağ) kilidi.
        if ($idLimited && !$staff) {
            error_log('Giriş reddi (ID sınırı): uid=' . $uid);
            $acc->burn($secret);
            throw $this->invalid();
        }
        $gen = (string)$row['gen'];
        $lock = $this->s->lockout();
        if (!$lock->acquire($uid, $ipKey, $gen)) {
            $acc->burn($secret);
            throw $this->invalid();
        }
        if (!$acc->verify($secret, $row)) {
            $lock->failed($uid, $ipKey, $gen);
            throw $this->invalid();
        }
        if ($row['disabled'] === true || $row['deleted_at'] !== null) {
            error_log('Giriş reddi (account_disabled): uid=' . $uid);
            throw $this->invalid();
        }
        $lock->succeeded($uid, $ipKey, $gen);
        if ($acc->needsRehash($row)) {
            try {
                $acc->rehash($uid, $secret);
            } catch (\Throwable $e) {
                error_log('Yeniden özetleme başarısız: uid=' . $uid);
            }
        }
        $amr = $staff ? 'password' : 'pin';
        return $this->session($uid, $amr, $meta, ['must_change_secret' => $row['must_change'] === true]);
    }

    public const LEGACY_PER_ACCOUNT = 5;
    public const LEGACY_PER_IP = 20;

    /** firebase_scrypt doğrulaması için dakikalık sınır. @return int 0: izin; >0: bekleme süresi (sn) */
    private function legacyLimited(string $uid, string $ipKey): int
    {
        $ip = $this->s->limiter->hit('fbscrypt:ip:' . $ipKey, self::LEGACY_PER_IP, 60);
        return $ip > 0 ? $ip : $this->s->limiter->hit('fbscrypt:uid:' . Secrets::mac($this->s->pepper(), $uid), self::LEGACY_PER_ACCOUNT, 60);
    }

    /** POST /v1/auth/google */
    public function google(Request $req): array
    {
        $ipKey = Request::ipKey($req->ip);
        $this->s->throttle('login:global', $this->cfgInt('global_limit'), $this->cfgInt('global_window'));
        $this->s->throttle('login:google:ip:' . $ipKey, $this->cfgInt('ip_limit'), $this->cfgInt('ip_window'));
        $b = Json::body($req);
        $tok = $b['id_token'] ?? null;
        if (!is_string($tok) || $tok === '') {
            throw new ApiException(400, 'invalid_request', 'id_token gerekli.');
        }
        $meta = $this->meta($req, $b);
        $g = $this->s->google()->verify($tok);
        $db = $this->s->db();
        $find = fn(): ?array => $db->one(
            'SELECT u.id, u.disabled, u.deleted_at FROM auth_identities ai JOIN users u ON u.id = ai.user_id
             WHERE ai.provider = \'google\' AND ai.subject = ?',
            [$g['sub']]
        );
        $u = $find();
        $created = false;
        if ($u === null) {
            $kv = $b['kvkk_version'] ?? null;
            if (($b['kvkk_accepted'] ?? null) !== true || !is_string($kv) || $kv === '' || mb_strlen($kv) > 40) {
                throw new ApiException(400, 'kvkk_required', 'Devam etmek için KVKK aydınlatma metnini onaylamanız gerekiyor.');
            }
            $name = self::cleanName(is_string($b['user_name'] ?? null) ? $b['user_name'] : ($g['name'] ?? ''));
            $uid = RefreshTokens::newId();
            $now = $this->s->clock->now();
            try {
                $created = $db->tx(function (Db $db) use ($uid, $name, $g, $kv, $now): bool {
                    $db->exec(
                        'INSERT INTO users (id, user_type, account_kind, auth_provider, user_name, email, kvkk_version, kvkk_accepted_at, created_at)
                         VALUES (?, \'misafir\', \'bireysel\', \'google\', ?, ?, ?, ?, ?)',
                        [$uid, $name, $g['email'], $kv, Db::ts($now), Db::ts($now)]
                    );
                    $ins = $db->value(
                        'INSERT INTO auth_identities (provider, subject, user_id, email, email_verified, created_at, last_login_at)
                         VALUES (\'google\', ?, ?, ?, true, ?, ?) ON CONFLICT DO NOTHING RETURNING user_id',
                        [$g['sub'], $uid, $g['email'], Db::ts($now), Db::ts($now)]
                    );
                    if ($ins === null) {
                        // Aynı Google hesabıyla paralel ilk giriş: diğeri kazandı, bizim kullanıcıyı geri al.
                        throw new GoogleRace();
                    }
                    return true;
                }, 0);
            } catch (GoogleRace $e) {
                $created = false;
            }
            $u = $find();
            if ($u === null) {
                throw new \RuntimeException('Google hesabı oluşturulamadı.');
            }
            if ($created) {
                $this->s->audit()->withIp(substr(Secrets::mac($this->s->pepper(), $ipKey), 0, 32))
                    ->record(['uid' => $uid, 'name' => $name, 'role' => 'misafir'], 'user_create', 'user', $uid, ['via' => 'google']);
            }
        } else {
            $db->exec('UPDATE auth_identities SET last_login_at = ? WHERE provider = \'google\' AND subject = ?', [Db::ts($this->s->clock->now()), $g['sub']]);
        }
        if ($u['disabled'] === true || $u['deleted_at'] !== null) {
            throw $this->invalid();
        }
        return $this->session((string)$u['id'], 'google', $meta, ['created' => $created]);
    }

    /** POST /v1/auth/refresh */
    public function refresh(Request $req): array
    {
        $this->s->throttle('refresh:ip:' . Request::ipKey($req->ip), $this->cfgInt('refresh_ip_limit'), $this->cfgInt('refresh_ip_window'));
        $b = Json::body($req);
        $tok = $b['refresh_token'] ?? null;
        $this->s->tokens();
        $r = $this->s->refreshTokens()->rotate(is_string($tok) ? $tok : '', $this->meta($req, $b));
        if ($r['status'] === RefreshTokens::RACE) {
            throw new ApiException(409, 'refresh_race', 'Oturum yenileniyor, lütfen tekrar deneyin.');
        }
        if ($r['status'] === RefreshTokens::REUSED) {
            error_log('Yenileme jetonu yeniden kullanıldı; aile iptal: uid=' . $r['user_id']);
            $this->s->audit()->record(['uid' => (string)$r['user_id'], 'name' => '', 'role' => ''], 'refresh_reuse', 'session', (string)$r['family']);
            throw new ApiException(401, 'refresh_reused', 'Oturumunuz güvenlik nedeniyle kapatıldı. Lütfen yeniden giriş yapın.');
        }
        if ($r['status'] !== RefreshTokens::OK) {
            throw new ApiException(401, 'invalid_refresh', 'Oturum süresi doldu. Lütfen yeniden giriş yapın.');
        }
        return $this->pair((string)$r['user_id'], (string)$r['amr'], (int)$r['auth_time'], (string)$r['token'], (string)$r['family']);
    }

    /** POST /v1/auth/logout */
    public function logout(Request $req): array
    {
        $b = Json::body($req);
        $all = $b['all'] ?? false;
        if (!is_bool($all)) {
            throw new ApiException(400, 'invalid_request', 'all true/false olmalı.');
        }
        $tok = $b['refresh_token'] ?? null;
        if ($all) {
            $c = $this->authenticate($req);
            $this->s->db()->tx(function () use ($c): void {
                $this->s->refreshTokens()->revokeAll($c->uid, 'logout_all');
                $this->s->authState()->bump($c->uid);
            });
            return ['ok' => true];
        }
        if (is_string($tok)) {
            $this->s->refreshTokens()->revokeByToken($tok, 'logout');
        }
        return ['ok' => true];
    }

    /** POST /v1/auth/change-secret */
    public function changeSecret(Request $req): array
    {
        $c = $this->authenticate($req);
        $this->s->throttle('act:change:' . $c->uid, $this->cfgInt('change_limit'), $this->cfgInt('change_window'));
        $b = Json::body($req);
        $old = $b['old_secret'] ?? null;
        $new = $b['new_secret'] ?? null;
        if (!is_string($old) || !is_string($new)) {
            throw new ApiException(400, 'invalid_request', 'Eski ve yeni şifre gerekli.');
        }
        $sec = $this->s->db()->one('SELECT kind, algo, hash, legacy_salt FROM auth_secrets WHERE user_id = ?', [$c->uid]);
        if ($sec === null || $c->isSocial()) {
            throw new ApiException(409, 'no_secret', 'Bu hesap için Kullanıcı ID ile giriş tanımlı değil.');
        }
        $kind = $sec['kind'] === 'pin' ? 'pin' : 'password';
        if ($kind === 'pin') {
            if (!Secrets::isPin($new)) {
                throw new ApiException(400, 'invalid_secret', 'PIN tam olarak 6 haneli rakam olmalı.');
            }
            if (Secrets::isWeakPin($new)) {
                throw new ApiException(400, 'weak_secret', 'Bu PIN kolay tahmin edilir (ör. 123456, 111111). Başka bir PIN seçin.');
            }
        } elseif (mb_strlen($new) < 8 || strlen($new) > 128) {
            throw new ApiException(400, 'invalid_secret', 'Şifre en az 8, en fazla 128 karakter olmalı.');
        }
        if (Secrets::equals($old, $new)) {
            throw new ApiException(400, 'invalid_secret', 'Yeni bilgi eskisinden farklı olmalı.');
        }
        if (($sec['algo'] ?? '') === 'firebase_scrypt' && ($wait = $this->legacyLimited($c->uid, Request::ipKey($req->ip))) > 0) {
            throw new ApiException(429, 'rate_limited', 'Çok fazla deneme. Biraz sonra tekrar deneyin.', ['retry_after' => $wait]);
        }
        if (strlen($old) > 128 || !$this->s->accounts()->verify($old, $sec)) {
            throw new ApiException(403, 'wrong_old_secret', 'Mevcut ' . ($kind === 'pin' ? 'PIN' : 'şifre') . ' hatalı.');
        }
        $this->s->db()->tx(function () use ($c, $kind, $new): void {
            $this->s->accounts()->storeSecret($c->uid, $kind, $new, $c->uid);
            $this->s->refreshTokens()->revokeAll($c->uid, 'secret_changed');
            $this->s->authState()->bump($c->uid);
        });
        $this->s->audit()->record($c->actor(), 'secret_change', 'user', $c->uid, ['kind' => $kind]);
        return ['ok' => true, 'relogin' => true];
    }

    /** Görünen ad: kontrol karakterleri atılır, 1-80 karakter. */
    public static function cleanName(string $s): string
    {
        $s = trim((string)preg_replace('/[\p{Cc}\p{Cf}\x{2028}\x{2029}]+/u', ' ', $s));
        $s = (string)preg_replace('/\s+/u', ' ', $s);
        $s = mb_substr($s, 0, 80);
        return $s === '' ? 'Kullanıcı' : $s;
    }
}
