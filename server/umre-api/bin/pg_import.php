<?php
declare(strict_types=1);

// Dökümü PostgreSQL'e aktarır (taşıma adım 3). Yeniden çalıştırılabilir (upsert).
// Kullanım:
//   php bin/pg_import.php --dir=private/export/<tarih> [--dry-run]
//   --dry-run: her şeyi dener, sonunda geri alır (prova; veritabanı değişmez).
// Bozuk satırlar <dir>/hatalar.ndjson'a yazılır; rapor <dir>/import_rapor.json.
// Önce: php bin/migrate.php. Sonra: php bin/pg_verify.php --dir=...

use UmreApi\Config;
use UmreApi\Db;
use UmreApi\Factory;
use UmreApi\Migration\Importer;
use UmreApi\Migration\Schema;

require __DIR__ . '/_cli.php';

$opts = getopt('', ['dir:', 'dry-run']);
$dir = $opts['dir'] ?? null;
if (!is_string($dir) || !is_dir($dir)) {
    fwrite(STDERR, "--dir=<döküm klasörü> gerekli.\n");
    exit(2);
}
$privateDir = Factory::privateDir(dirname(__DIR__));
$cfg = Config::withDefaults((array)require $privateDir . '/config.php');
$db = Db::fromConfig($cfg);
if ($db === null) {
    fwrite(STDERR, "db_dsn yok (config.php).\n");
    exit(2);
}
$dry = isset($opts['dry-run']);
$imp = new Importer($db, new Schema($db), time());
try {
    $rep = $imp->run($dir, $dry, static fn(string $m) => print("  $m\n"));
} catch (\Throwable $e) {
    fwrite(STDERR, 'İçe aktarma geri alındı: ' . $e->getMessage() . "\n");
    exit(1);
}
file_put_contents(rtrim($dir, '/\\') . '/import_rapor.json', json_encode($rep, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
foreach ($rep['warnings'] as $k => $n) {
    echo "  uyarı $k: $n\n";
}
if ($rep['missing_tables'] !== []) {
    echo '  tablosu olmayan: ' . implode(', ', $rep['missing_tables']) . "\n";
}
printf("%s: %d hata (ayrıntı hatalar.ndjson)\n", $dry ? 'PROVA (geri alındı)' : 'İçe aktarma tamam', $rep['errors']);
exit($rep['errors'] > 0 ? 3 : 0);
