<?php
declare(strict_types=1);

// Veritabanı göçleri: sql/NNN_*.sql dosyalarını sırayla uygular (idempotent).
// Kullanım:
//   php bin/migrate.php            config.php'deki db_dsn/db_user/db_pass ile
//   php bin/migrate.php --status   yalnız durumu göster
//   php bin/migrate.php --dsn="pgsql:host=127.0.0.1;port=5433;dbname=umre_dev" --user=postgres
// Ortam değişkeni UMRE_DB_DSN (ve UMRE_DB_USER / UMRE_DB_PASS) config'i geçersiz kılar.
// Plesk: SSH yoksa "Zamanlanmış Görevler > PHP betiği > bin/migrate.php" ile bir kez "Şimdi çalıştır".

use UmreApi\Config;
use UmreApi\Db;
use UmreApi\Factory;
use UmreApi\Migrator;

require __DIR__ . '/_cli.php';

$opts = getopt('', ['dsn:', 'user:', 'pass:', 'status']);
$cfg = [];
$privateDir = Factory::privateDir(dirname(__DIR__));
if (is_file($privateDir . '/config.php')) {
    $cfg = Config::withDefaults((array)require $privateDir . '/config.php');
}
foreach (['dsn' => 'db_dsn', 'user' => 'db_user', 'pass' => 'db_pass'] as $o => $k) {
    $env = getenv('UMRE_DB_' . strtoupper($o));
    if (is_string($opts[$o] ?? null)) {
        $cfg[$k] = $opts[$o];
    } elseif (is_string($env) && $env !== '') {
        $cfg[$k] = $env;
    }
}
$db = Db::fromConfig($cfg);
if ($db === null) {
    fwrite(STDERR, "db_dsn yok (config.php, --dsn ya da UMRE_DB_DSN).\n");
    exit(2);
}
$m = new Migrator($db, dirname(__DIR__) . '/sql');
try {
    if (isset($opts['status'])) {
        echo 'Uygulanmış: ' . (implode(', ', $m->applied()) ?: '-') . "\n";
        echo 'Bekleyen:   ' . (implode(', ', $m->pending()) ?: '-') . "\n";
        exit(0);
    }
    $done = $m->migrate(static function (string $s): void {
        echo $s, "\n";
    });
    echo $done === [] ? "Güncel: uygulanacak göç yok.\n" : 'Uygulandı: ' . implode(', ', $done) . "\n";
} catch (\Throwable $e) {
    fwrite(STDERR, $e->getMessage() . "\n");
    exit(1);
}
