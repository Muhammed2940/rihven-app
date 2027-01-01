<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\ApiException;
use UmreApi\Clock;
use UmreApi\Jwt;
use UmreApi\JwtException;

/**
 * Erişim jetonu: JWT ES256 (P-256), ömür 15 dk (plan §3.3). Rol/acente JWT'ye KONMAZ.
 * İddialar: iss, aud, sub, amr, gen, sid, auth_time, iat, exp, jti.
 *
 * Anahtarlar config 'jwt_keys' => [kid => PEM ya da PEM dosya yolu]. İmza 'jwt_active_kid' ile
 * atılır; listedeki diğer anahtarlar (özel ya da yalnız genel) eski jetonları doğrulamak için
 * kalır, böylece anahtar döndürme kesintisizdir. Üretim: php bin/jwt_keygen.php
 */
final class TokenService
{
    public const ISS = 'umre-api';
    public const AUD = 'rihven-app';
    public const AMR = ['pin', 'password', 'google', 'apple'];
    private const LEEWAY = 60;

    /** @var array<string,\OpenSSLAsymmetricKey> */
    private array $public = [];
    private ?\OpenSSLAsymmetricKey $signKey = null;

    /** @param array<string,string> $keys kid => PEM (özel ya da genel) */
    public function __construct(array $keys, private string $activeKid, private Clock $clock, private int $ttl = 900)
    {
        foreach ($keys as $kid => $pem) {
            $kid = (string)$kid;
            if (preg_match('/^[A-Za-z0-9_-]{1,40}$/D', $kid) !== 1) {
                throw new \RuntimeException('jwt_keys: geçersiz kid.');
            }
            $priv = str_contains($pem, 'PRIVATE KEY') ? openssl_pkey_get_private($pem) : false;
            $pub = $priv !== false ? $priv : openssl_pkey_get_public($pem);
            if ($pub === false) {
                throw new \RuntimeException("jwt_keys[$kid]: anahtar okunamadı.");
            }
            $d = openssl_pkey_get_details($pub);
            if (($d['type'] ?? null) !== OPENSSL_KEYTYPE_EC || ($d['ec']['curve_name'] ?? '') !== 'prime256v1') {
                throw new \RuntimeException("jwt_keys[$kid]: P-256 (prime256v1) EC anahtarı olmalı.");
            }
            $this->public[$kid] = openssl_pkey_get_public($d['key']);
            if ($kid === $activeKid) {
                if ($priv === false) {
                    throw new \RuntimeException('jwt_active_kid özel anahtar olmalı.');
                }
                $this->signKey = $priv;
            }
        }
        if ($this->signKey === null) {
            throw new \RuntimeException('jwt_active_kid jwt_keys içinde yok.');
        }
    }

    /**
     * Doğrulama anahtarlarının açık yarıları (JWK kümesi); özel anahtar içermez.
     * @return list<array<string,string>>
     */
    public function jwks(): array
    {
        $b64 = static fn(string $x): string => rtrim(strtr(base64_encode(str_pad($x, 32, "\0", STR_PAD_LEFT)), '+/', '-_'), '=');
        $out = [];
        foreach ($this->public as $kid => $k) {
            $d = openssl_pkey_get_details($k);
            $out[] = ['kty' => 'EC', 'crv' => 'P-256', 'alg' => 'ES256', 'use' => 'sig', 'kid' => (string)$kid,
                'x' => $b64($d['ec']['x']), 'y' => $b64($d['ec']['y'])];
        }
        return $out;
    }

    /**
     * @param array<string,mixed> $cfg
     * @throws \RuntimeException yapılandırma eksikse
     */
    public static function fromConfig(array $cfg, string $privateDir, Clock $clock): self
    {
        $keys = [];
        foreach ((array)($cfg['jwt_keys'] ?? []) as $kid => $v) {
            if (!is_string($v) || $v === '') {
                continue;
            }
            if (!str_contains($v, '-----BEGIN')) {
                $path = preg_match('#^([A-Za-z]:)?[/\\\\]#', $v) === 1 ? $v : $privateDir . '/' . $v;
                $pem = @file_get_contents($path);
                if ($pem === false) {
                    throw new \RuntimeException("jwt_keys[$kid]: dosya okunamadı.");
                }
                $v = $pem;
            }
            $keys[(string)$kid] = $v;
        }
        if ($keys === []) {
            throw new \RuntimeException('config.php: jwt_keys tanımlı değil (php bin/jwt_keygen.php).');
        }
        return new self($keys, (string)($cfg['jwt_active_kid'] ?? array_key_first($keys)), $clock, (int)($cfg['access_ttl'] ?? 900));
    }

    public function ttl(): int
    {
        return $this->ttl;
    }

    public function issue(string $uid, string $amr, int $gen, string $sid, int $authTime): string
    {
        $now = $this->clock->now();
        $claims = [
            'iss' => self::ISS,
            'aud' => self::AUD,
            'sub' => $uid,
            'amr' => $amr,
            'gen' => $gen,
            'sid' => $sid,
            'auth_time' => $authTime,
            'iat' => $now,
            'exp' => $now + $this->ttl,
            'jti' => Jwt::b64e(random_bytes(12)),
        ];
        $input = Jwt::b64e(json_encode(['alg' => 'ES256', 'typ' => 'JWT', 'kid' => $this->activeKid]))
            . '.' . Jwt::b64e(json_encode($claims, JSON_UNESCAPED_SLASHES));
        $der = '';
        if (!openssl_sign($input, $der, $this->signKey, OPENSSL_ALGO_SHA256)) {
            throw new \RuntimeException('JWT imzalanamadı.');
        }
        return $input . '.' . Jwt::b64e(self::derToRaw($der));
    }

    /**
     * @return array{sub:string,amr:string,gen:int,sid:string,auth_time:int,iat:int,exp:int}
     * @throws ApiException 401 token_expired | invalid_token
     */
    public function verify(string $jwt): array
    {
        try {
            $p = Jwt::parse($jwt);
        } catch (JwtException $e) {
            throw self::invalid();
        }
        $kid = $p['header']['kid'] ?? null;
        if (($p['header']['alg'] ?? '') !== 'ES256' || !is_string($kid) || !isset($this->public[$kid])
            || strlen($p['sig']) !== 64) {
            throw self::invalid();
        }
        if (openssl_verify($p['input'], self::rawToDer($p['sig']), $this->public[$kid], OPENSSL_ALGO_SHA256) !== 1) {
            throw self::invalid();
        }
        $c = $p['claims'];
        $now = $this->clock->now();
        foreach (['gen', 'auth_time', 'iat', 'exp'] as $k) {
            if (!is_int($c[$k] ?? null)) {
                throw self::invalid();
            }
        }
        if (($c['iss'] ?? null) !== self::ISS || ($c['aud'] ?? null) !== self::AUD
            || !is_string($c['sub'] ?? null) || preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $c['sub']) !== 1
            || !in_array($c['amr'] ?? null, self::AMR, true)
            || !is_string($c['sid'] ?? null) || $c['iat'] > $now + self::LEEWAY || $c['auth_time'] > $now + self::LEEWAY) {
            throw self::invalid();
        }
        if ($c['exp'] <= $now) {
            throw new ApiException(401, 'token_expired', 'Oturum süresi doldu.');
        }
        return $c;
    }

    private static function invalid(): ApiException
    {
        return new ApiException(401, 'invalid_token', 'Oturum geçersiz ya da süresi dolmuş. Lütfen yeniden giriş yapın.');
    }

    /** openssl DER (SEQUENCE{INTEGER r, INTEGER s}) -> JWS ham r||s (64 bayt). */
    public static function derToRaw(string $der): string
    {
        $pos = 0;
        $read = static function () use ($der, &$pos): string {
            if (($der[$pos] ?? '') !== "\x02") {
                throw new \RuntimeException('DER imza hatalı.');
            }
            $len = ord($der[$pos + 1]);
            $v = substr($der, $pos + 2, $len);
            $pos += 2 + $len;
            return str_pad(ltrim($v, "\x00"), 32, "\x00", STR_PAD_LEFT);
        };
        if (($der[0] ?? '') !== "\x30") {
            throw new \RuntimeException('DER imza hatalı.');
        }
        $pos = ord($der[1]) & 0x80 ? 2 + (ord($der[1]) & 0x7f) : 2;
        $r = $read();
        $s = $read();
        return $r . $s;
    }

    /** JWS ham r||s -> openssl DER. */
    public static function rawToDer(string $raw): string
    {
        $int = static function (string $x): string {
            $x = ltrim($x, "\x00");
            if ($x === '' || ord($x[0]) & 0x80) {
                $x = "\x00" . $x;
            }
            return "\x02" . chr(strlen($x)) . $x;
        };
        $body = $int(substr($raw, 0, 32)) . $int(substr($raw, 32, 32));
        return "\x30" . chr(strlen($body)) . $body;
    }

    /** Yeni P-256 özel anahtarı (PEM). Windows'ta openssl.cnf yoksa asgari dosya kullanılır. */
    public static function generateKeyPem(): string
    {
        $opts = ['private_key_type' => OPENSSL_KEYTYPE_EC, 'curve_name' => 'prime256v1'];
        $k = @openssl_pkey_new($opts);
        if ($k === false) {
            // openssl.cnf bulunamadı: asgari dosya. (Bu yolda PHP bit denetimi yapar; EC'de yok sayılan
            // private_key_bits yalnız o denetimi geçmek için.)
            $cnf = sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'umre-openssl-min.cnf';
            file_put_contents($cnf, "[req]\ndistinguished_name=dn\n[dn]\n");
            $opts['config'] = $cnf;
            $opts['private_key_bits'] = 2048;
            $k = openssl_pkey_new($opts);
        }
        if ($k === false) {
            throw new \RuntimeException('EC anahtarı üretilemedi: ' . openssl_error_string());
        }
        $pem = '';
        openssl_pkey_export($k, $pem, null, isset($opts['config']) ? ['config' => $opts['config']] : []);
        return $pem;
    }
}
