<?php
declare(strict_types=1);

// YALNIZ yerel geliştirme: php -S 127.0.0.1:8080 -t public bin/yerel_router.php (bin/yerel.ps1 api).
// php -S HTTPS vermez; loopback'ten gelen isteği HTTPS sayar ki uçlar denenebilsin.
// Yalnız PHP'nin yerleşik sunucusunda ve UMRE_YEREL_HTTP=1 iken çalışır (bin/ web'e açık değildir).

if (PHP_SAPI !== 'cli-server' || getenv('UMRE_YEREL_HTTP') !== '1') {
    http_response_code(404);
    exit;
}
$ip = (string)($_SERVER['REMOTE_ADDR'] ?? '');
if ($ip === '127.0.0.1' || $ip === '::1') {
    $_SERVER['HTTPS'] = 'on';
}
require __DIR__ . '/../public/index.php';
