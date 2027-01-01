<?php
declare(strict_types=1);

// bin/ betiklerinin ortak başlangıcı. Yalnız komut satırından (CLI) çalışır; web'den çağrılamaz
// (bin/ belge kökünün dışındadır, bu kontrol ek güvenlik ağıdır).

use UmreApi\Config;
use UmreApi\Factory;

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

require __DIR__ . '/../src/bootstrap.php';

/**
 * Yapılandırmayı ve servis parçalarını yükler.
 * @return array{cfg:array<string,mixed>,privateDir:string,parts:array<string,mixed>}
 */
function umre_cli_boot(bool $requireServiceAccount): array
{
    $privateDir = Factory::privateDir(dirname(__DIR__));
    $configFile = $privateDir . '/config.php';
    if (!is_file($configFile)) {
        fwrite(STDERR, "config.php bulunamadı: $privateDir\n");
        exit(2);
    }
    $cfg = Config::withDefaults((array)require $configFile);
    try {
        $parts = Factory::parts($cfg, $privateDir, '127.0.0.1');
    } catch (\Throwable $e) {
        fwrite(STDERR, 'Başlatılamadı: ' . $e->getMessage() . "\n");
        exit(2);
    }
    if ($requireServiceAccount && $parts['sa'] === null) {
        fwrite(STDERR, "Bu betik servis hesabı (service-account.json) ister; öykünücü modunda çalışmaz.\n");
        exit(2);
    }
    return ['cfg' => $cfg, 'privateDir' => $privateDir, 'parts' => $parts];
}

/**
 * Seçenekleri okur; tanınmayan bağımsız değişkende DURUR (getopt sessizce yok sayar: `--dsn`
 * tanınmayınca prova komutu canlı veritabanına yazıyordu).
 * @param list<string> $long getopt uzun seçenekleri @return array<string,mixed>
 */
function umre_cli_opts(array $long): array
{
    $flags = [];
    foreach ($long as $l) {
        $flags[rtrim($l, ':')] = str_ends_with($l, ':');
    }
    $args = array_slice($_SERVER['argv'] ?? [], 1);
    for ($i = 0; $i < count($args); $i++) {
        [$name, $val] = array_pad(explode('=', (string)$args[$i], 2), 2, null);
        $key = substr($name, 2);
        // Değerli seçenek yalnız --ad=deger biçiminde kabul edilir (boşluklu yazım getopt'ta karışır).
        if (!str_starts_with($name, '--') || !isset($flags[$key]) || ($flags[$key] && ($val === null || $val === ''))) {
            fwrite(STDERR, "Tanınmayan ya da değersiz seçenek: $name\n");
            exit(2);
        }
    }
    return getopt('', $long) ?: [];
}

/**
 * Hedef veritabanı: --dsn/--user/--pass > UMRE_DB_DSN/USER/PASS > config.php.
 * @param array<string,mixed> $cfg @param array<string,mixed> $opts @return array<string,mixed>
 */
function umre_cli_dbcfg(array $cfg, array $opts): array
{
    foreach (['dsn' => 'db_dsn', 'user' => 'db_user', 'pass' => 'db_pass'] as $o => $k) {
        $env = getenv('UMRE_DB_' . strtoupper($o));
        if (is_string($opts[$o] ?? null)) {
            $cfg[$k] = $opts[$o];
        } elseif (is_string($env) && $env !== '') {
            $cfg[$k] = $env;
        }
    }
    if (preg_match('/dbname=([^;]+)/', (string)($cfg['db_dsn'] ?? ''), $m) === 1) {
        fwrite(STDOUT, "Hedef veritabanı: {$m[1]}\n");
    }
    return $cfg;
}
