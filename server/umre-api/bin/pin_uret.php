<?php
declare(strict_types=1);

// Taşıma sonrası (adım 4b): giriş yolu taşınamayan hesaplara yeni PIN/şifre (docs/POSTGRES_GECIS.md §6.2).
// Kullanım:
//   php bin/pin_uret.php                 yalnız listeler (değişiklik yok)
//   php bin/pin_uret.php --yaz [--acente=<id>]
// PIN'ler ekrana YAZILMAZ: şifreli ilk_sifreler'e gider; acente admini uygulamada Yönetici Paneli › İlk Şifreler
// ekranından kendi misafirlerininkini görüp dağıtır (30 gün). İlk girişte değiştirmek zorunludur.

use UmreApi\Config;
use UmreApi\Factory;
use UmreApi\Migration\SecretIssuer;

require __DIR__ . '/_cli.php';

$opts = umre_cli_opts(['yaz', 'acente:', 'dsn:', 'user:', 'pass:']);
$privateDir = Factory::privateDir(dirname(__DIR__));
$cfg = Config::withDefaults((array)require $privateDir . '/config.php');
$cfg = umre_cli_dbcfg($cfg, $opts);
if (($cfg['auth_mode'] ?? '') !== 'pg') {
    fwrite(STDERR, "config.php: 'auth_mode' => 'pg' olmalı.\n");
    exit(2);
}
$issuer = new SecretIssuer(Factory::build($cfg, $privateDir, '127.0.0.1')->services());
$list = $issuer->pending();
printf("Giriş yolu olmayan standart hesap: %d\n", count($list));
foreach ($list as $u) {
    printf("  %-28s %-12s %s\n", $u['uid'], $u['user_type'], $u['agency_id'] ?? '-');
}
if (!isset($opts['yaz'])) {
    echo "Değişiklik yapılmadı. Üretmek için: --yaz\n";
    exit(0);
}
$done = $issuer->issue(is_string($opts['acente'] ?? null) ? $opts['acente'] : null);
printf("Yeni PIN/şifre üretildi: %d (Yönetici Paneli › İlk Şifreler ekranından dağıtılır)\n", count($done));
