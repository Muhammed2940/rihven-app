<?php
declare(strict_types=1);

// Taşıma doğrulaması (adım 4): dökümdeki belgeler PG'de var mı, örneklem alanlar eşit mi,
// bağlantısız atamalar ve şifresi taşınmayan hesaplar. Çıkış kodu 0 = geçti.
// Kullanım: php bin/pg_verify.php --dir=private/export/<tarih>

use UmreApi\Config;
use UmreApi\Db;
use UmreApi\Factory;
use UmreApi\Migration\Verifier;

require __DIR__ . '/_cli.php';

$opts = umre_cli_opts(['dir:', 'dsn:', 'user:', 'pass:']);
$dir = $opts['dir'] ?? null;
if (!is_string($dir) || !is_dir($dir)) {
    fwrite(STDERR, "--dir=<döküm klasörü> gerekli.\n");
    exit(2);
}
$cfg = Config::withDefaults((array)require Factory::privateDir(dirname(__DIR__)) . '/config.php');
$db = Db::fromConfig(umre_cli_dbcfg($cfg, $opts));
if ($db === null) {
    fwrite(STDERR, "db_dsn yok (config.php).\n");
    exit(2);
}
$r = (new Verifier($db))->run($dir, (string)($cfg['root_uid'] ?? ''));
foreach ($r['collections'] as $col => $c) {
    printf("  %-20s döküm %5d  eksik %3d  farklı %3d%s\n", $col, $c['exported'], $c['missing'], $c['mismatch'],
        $c['examples'] === [] ? '' : '  (' . implode('; ', $c['examples']) . ')');
}
foreach ($r['orphan_assignments'] as $c => $n) {
    if ($n > 0) {
        echo "  bağlantısız atama users.$c: $n\n";
    }
}
echo "  şifresi taşınmayan hesap: {$r['no_secret_accounts']} (yeni PIN üretilmeli, §6.2)\n";
echo $r['ok'] ? "DOĞRULAMA GEÇTİ\n" : "DOĞRULAMA BAŞARISIZ\n";
file_put_contents(rtrim($dir, '/\\') . '/verify_rapor.json', json_encode($r, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
exit($r['ok'] ? 0 : 1);
