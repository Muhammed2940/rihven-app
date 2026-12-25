<?php
declare(strict_types=1);

namespace UmreApi;

/** Kayan pencere hız sınırı: dosya (RateLimiter) ya da PostgreSQL (Auth\PgRateLimiter). */
interface HitLimiter
{
    /**
     * Bir deneme kaydeder.
     * @return int 0 = izin verildi; >0 = reddedildi, bu kadar saniye sonra yeniden denenebilir
     */
    public function hit(string $key, int $limit, int $windowSeconds): int;
}
