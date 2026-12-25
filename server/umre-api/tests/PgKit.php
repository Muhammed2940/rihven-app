<?php
declare(strict_types=1);

// PostgreSQL testlerinin ortak kurulumu (tests/pg_tests.php ve tests/pg_worker.php).

namespace UmreApi\Tests;

use UmreApi\Api;
use UmreApi\Auth\PgRateLimiter;
use UmreApi\Clock;
use UmreApi\Config;
use UmreApi\Db;
use UmreApi\Request;

final class PgKit
{
    /** UMRE_TEST_DSN'den bağlantı. DSN içinde user=/password= olabilir; ayrıca UMRE_TEST_USER/PASS. */
    public static function db(): Db
    {
        $dsn = (string)getenv('UMRE_TEST_DSN');
        $user = getenv('UMRE_TEST_USER');
        $pass = getenv('UMRE_TEST_PASS');
        return new Db($dsn, is_string($user) && $user !== '' ? $user : null, is_string($pass) && $pass !== '' ? $pass : null, ['application_name' => 'umre-test']);
    }

    /** @param array<string,mixed> $cfg */
    public static function api(array $cfg, Clock $clock, Db $db): Api
    {
        $full = Config::withDefaults($cfg);
        return new Api($full, null, null, null, null, new PgRateLimiter($db, $clock), $clock, null, null, null, null, $db);
    }

    /** @param array<string,mixed>|null $body @param array<string,string> $headers @return array{0:int,1:array<string,mixed>,2:array<string,string>} */
    public static function call(Api $api, string $method, string $path, ?array $body = null, ?string $token = null, string $ip = '9.9.9.9', array $headers = []): array
    {
        $h = in_array($method, ['POST', 'PATCH', 'PUT'], true) ? ['content-type' => 'application/json'] : [];
        if ($token !== null) {
            $h['authorization'] = 'Bearer ' . $token;
        }
        $r = $api->handle(new Request($method, $path, $headers + $h, $body === null ? '' : json_encode($body), $ip, true));
        return [$r->status, $r->body, $r->headers];
    }
}
