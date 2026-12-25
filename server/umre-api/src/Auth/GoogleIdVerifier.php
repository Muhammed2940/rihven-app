<?php
declare(strict_types=1);

namespace UmreApi\Auth;

use UmreApi\ApiException;
use UmreApi\CertSource;
use UmreApi\Clock;
use UmreApi\Jwt;
use UmreApi\JwtException;
use UmreApi\UpstreamException;

/**
 * Google Sign-In id_token doğrulama (bireysel giriş, plan §3.2):
 * RS256 imza (Google OAuth sertifikaları), iss = accounts.google.com, aud = yapılandırılmış OAuth
 * istemci kimliklerinden biri (Android/iOS/Web), exp, iat, email_verified = true.
 */
final class GoogleIdVerifier
{
    private const LEEWAY = 300;
    private const ISSUERS = ['accounts.google.com', 'https://accounts.google.com'];

    /** @param list<string> $clientIds */
    public function __construct(private CertSource $certs, private Clock $clock, private array $clientIds)
    {
    }

    /**
     * @return array{sub:string,email:?string,name:?string}
     * @throws ApiException 401 invalid_google_token | 503 upstream_error
     */
    public function verify(string $token): array
    {
        if (strlen($token) > 4096) {
            throw self::bad();
        }
        try {
            $p = Jwt::parse($token);
        } catch (JwtException $e) {
            throw self::bad();
        }
        $kid = $p['header']['kid'] ?? null;
        if (($p['header']['alg'] ?? '') !== 'RS256' || !is_string($kid) || $kid === '') {
            throw self::bad();
        }
        try {
            $keys = $this->certs->keys();
            if (!isset($keys[$kid])) {
                $keys = $this->certs->keys(true);
            }
        } catch (UpstreamException $e) {
            error_log('Google sertifika hatası: ' . $e->getMessage());
            throw new ApiException(503, 'upstream_error', 'Google ile giriş geçici olarak kullanılamıyor.');
        }
        if (!isset($keys[$kid]) || !Jwt::verifyRs256($p['input'], $p['sig'], $keys[$kid])) {
            throw self::bad();
        }
        $c = $p['claims'];
        $now = $this->clock->now();
        $aud = $c['aud'] ?? null;
        $verified = $c['email_verified'] ?? null;
        if (
            !in_array($c['iss'] ?? null, self::ISSUERS, true)
            || !is_string($aud) || !in_array($aud, $this->clientIds, true)
            || !is_int($c['exp'] ?? null) || $c['exp'] <= $now
            || !is_int($c['iat'] ?? null) || $c['iat'] > $now + self::LEEWAY
            || !is_string($c['sub'] ?? null) || $c['sub'] === '' || strlen($c['sub']) > 255
            || !($verified === true || $verified === 'true')
        ) {
            throw self::bad();
        }
        return [
            'sub' => $c['sub'],
            'email' => is_string($c['email'] ?? null) ? mb_substr($c['email'], 0, 254) : null,
            'name' => is_string($c['name'] ?? null) ? $c['name'] : null,
        ];
    }

    private static function bad(): ApiException
    {
        return new ApiException(401, 'invalid_google_token', 'Google ile giriş doğrulanamadı. Lütfen tekrar deneyin.');
    }
}
