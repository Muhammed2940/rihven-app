<?php
declare(strict_types=1);

// Erişim jetonu (ES256 / P-256) imza anahtarı üretir: <gizli klasör>/jwt/<kid>.pem (yalnız sahibi okur).
// Kullanım:  php bin/jwt_keygen.php [kid]
// Çıktıdaki satırları config.php'ye ekleyin. Anahtar döndürme: yeni kid üretin, jwt_keys'e ekleyin,
// jwt_active_kid'i yenisi yapın; eskisini en az access_ttl (15 dk) kadar listede bırakıp sonra silin.

use UmreApi\Auth\TokenService;
use UmreApi\Factory;

require __DIR__ . '/_cli.php';

$kid = $argv[1] ?? ('k' . gmdate('Ymd'));
if (preg_match('/^[A-Za-z0-9_-]{1,40}$/D', $kid) !== 1) {
    fwrite(STDERR, "kid yalnız harf, rakam, _ ve - (en çok 40).\n");
    exit(2);
}
$dir = Factory::privateDir(dirname(__DIR__)) . '/jwt';
if (!is_dir($dir) && !mkdir($dir, 0700, true) && !is_dir($dir)) {
    fwrite(STDERR, "Klasör oluşturulamadı: $dir\n");
    exit(1);
}
$file = $dir . '/' . $kid . '.pem';
if (is_file($file)) {
    fwrite(STDERR, "Zaten var: $file (başka bir kid verin).\n");
    exit(1);
}
file_put_contents($file, TokenService::generateKeyPem());
@chmod($file, 0600);
echo "Üretildi: $file\n\nconfig.php:\n    'jwt_keys' => ['$kid' => 'jwt/$kid.pem'],\n    'jwt_active_kid' => '$kid',\n";
