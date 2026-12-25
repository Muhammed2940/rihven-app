<?php
declare(strict_types=1);

namespace UmreApi;

use UmreApi\Auth\AuthService;
use UmreApi\Auth\AuthState;
use UmreApi\Auth\GoogleIdVerifier;
use UmreApi\Auth\PgAccounts;
use UmreApi\Auth\PgAudit;
use UmreApi\Auth\PgLockout;
use UmreApi\Auth\Policy;
use UmreApi\Auth\RefreshTokens;
use UmreApi\Auth\TokenService;

/**
 * Modüllerin ortak servis kabı (src/Modules/<X>/routes.php buna erişir). Her parça ilk
 * kullanımda kurulur. Testler parçaları önceden atayarak değiştirebilir (ör. googleCerts).
 */
final class Services
{
    public ?CertSource $googleCerts = null;
    public ?TokenService $tokens = null;
    /** @var callable():string|null login_id üreticisi (test) */
    public $idGen = null;

    private ?RefreshTokens $refresh = null;
    private ?AuthState $state = null;
    private ?PgAccounts $accounts = null;
    private ?PgLockout $lockout = null;
    private ?PgAudit $audit = null;
    private ?Policy $policy = null;
    private ?AuthService $auth = null;

    /** @param array<string,mixed> $cfg Config::withDefaults() çıktısı */
    public function __construct(
        public readonly array $cfg,
        public readonly Clock $clock,
        public readonly HitLimiter $limiter,
        public readonly ?Db $db = null,
        public readonly ?FileCache $cache = null,
        public readonly ?HttpTransport $http = null,
        public readonly ?CustomTokenMinter $minter = null
    ) {
    }

    /** Yeni kimlik/veri yolu (PostgreSQL) açık mı: auth_mode = 'pg'. */
    public function pgMode(): bool
    {
        return ($this->cfg['auth_mode'] ?? 'firebase') === 'pg';
    }

    public function db(): Db
    {
        if ($this->db === null) {
            throw new ApiException(503, 'not_configured', 'Veritabanı yapılandırılmamış.');
        }
        return $this->db;
    }

    public function privateDir(): string
    {
        return (string)($this->cfg['private_dir'] ?? (dirname(__DIR__) . '/private'));
    }

    public function pepper(): string
    {
        return (string)$this->cfg['pepper'];
    }

    public function tokens(): TokenService
    {
        if ($this->tokens === null) {
            try {
                $this->tokens = TokenService::fromConfig($this->cfg, $this->privateDir(), $this->clock);
            } catch (\RuntimeException $e) {
                error_log('JWT yapılandırması: ' . $e->getMessage());
                throw new ApiException(503, 'not_configured', 'Oturum anahtarları yapılandırılmamış.');
            }
        }
        return $this->tokens;
    }

    public function refreshTokens(): RefreshTokens
    {
        return $this->refresh ??= new RefreshTokens($this->db(), $this->clock, (int)$this->cfg['refresh_ttl']);
    }

    public function authState(): AuthState
    {
        return $this->state ??= new AuthState($this->db());
    }

    public function accounts(): PgAccounts
    {
        return $this->accounts ??= new PgAccounts($this->db(), $this->clock, $this->pepper(), $this->cfg, $this->cache, $this->idGen);
    }

    public function lockout(): PgLockout
    {
        return $this->lockout ??= new PgLockout($this->db(), $this->clock, $this->pepper(), (int)$this->cfg['max_failed'], (int)$this->cfg['lock_seconds']);
    }

    public function audit(): PgAudit
    {
        return $this->audit ??= new PgAudit($this->db(), $this->clock);
    }

    public function policy(): Policy
    {
        return $this->policy ??= new Policy($this->db());
    }

    public function google(): GoogleIdVerifier
    {
        $ids = array_values(array_filter((array)($this->cfg['google_client_ids'] ?? []), static fn($s) => is_string($s) && $s !== ''));
        if ($ids === []) {
            throw new ApiException(503, 'not_configured', 'Google ile giriş yapılandırılmamış.');
        }
        if ($this->googleCerts === null) {
            if ($this->http === null || $this->cache === null) {
                throw new ApiException(503, 'not_configured', 'Google ile giriş yapılandırılmamış.');
            }
            $this->googleCerts = new GoogleCerts($this->http, $this->cache, $this->clock, (string)$this->cfg['google_certs_url'], 'google_oauth_certs');
        }
        return new GoogleIdVerifier($this->googleCerts, $this->clock, $ids);
    }

    public function auth(): AuthService
    {
        return $this->auth ??= new AuthService($this);
    }

    /** @var array<string,callable(Services):mixed> */
    private array $factories = [];
    /** @var array<string,mixed> */
    private array $instances = [];

    /**
     * Modül servisi kaydı (src/Modules/<X>/boot.php içinden). Ad '<modul>.<servis>' biçiminde olmalı
     * (ör. 'trips.repo'); aynı ad iki kez kaydedilemez. İlk get() çağrısında bir kez kurulur.
     * @param callable(Services):mixed $factory
     */
    public function register(string $name, callable $factory): void
    {
        if (preg_match('/^[a-z][a-z0-9_]*\.[a-z][a-z0-9_.]*$/D', $name) !== 1 || isset($this->factories[$name])) {
            throw new \LogicException('Geçersiz ya da tekrarlanan servis adı: ' . $name);
        }
        $this->factories[$name] = $factory;
    }

    public function has(string $name): bool
    {
        return isset($this->factories[$name]);
    }

    public function get(string $name): mixed
    {
        if (!array_key_exists($name, $this->instances)) {
            if (!isset($this->factories[$name])) {
                throw new \LogicException('Kayıtlı olmayan servis: ' . $name);
            }
            $this->instances[$name] = ($this->factories[$name])($this);
        }
        return $this->instances[$name];
    }

    /** @var array<string,callable(\UmreApi\Auth\Ctx,string):bool> gerçek zaman kanalı yetkileri (önek => karar) */
    private array $rtChannels = [];

    /**
     * Gerçek zaman kanal öneki için yetki kuralı kaydeder (ör. 'sohbet' => üye mi). Modüller kendi
     * routes.php dosyalarında çağırır; /v1/rt/poll yetkisiz ya da bilinmeyen kanalı sessizce düşürür.
     * @param callable(\UmreApi\Auth\Ctx,string):bool $can
     */
    public function rtChannel(string $prefix, callable $can): void
    {
        if (preg_match('/^[a-z_]{1,30}$/D', $prefix) !== 1 || isset($this->rtChannels[$prefix])) {
            throw new \LogicException('Geçersiz ya da tekrarlanan kanal öneki: ' . $prefix);
        }
        $this->rtChannels[$prefix] = $can;
    }

    public function rtCan(\UmreApi\Auth\Ctx $c, string $channel): bool
    {
        if (preg_match('/^([a-z_]{1,30}):([A-Za-z0-9_.-]{1,128})$/D', $channel, $m) !== 1 || !isset($this->rtChannels[$m[1]])) {
            return false;
        }
        return ($this->rtChannels[$m[1]])($c, $m[2]) === true;
    }

    public function throttle(string $key, int $limit, int $window): void
    {
        $retry = $this->limiter->hit($key, $limit, $window);
        if ($retry > 0) {
            throw new ApiException(429, 'rate_limited', 'Çok fazla deneme yaptınız. Lütfen biraz bekleyip tekrar deneyin.', ['retry_after' => $retry]);
        }
    }

    public function rootUid(): ?string
    {
        $u = (string)($this->cfg['root_uid'] ?? '');
        return $u !== '' ? $u : null;
    }
}
