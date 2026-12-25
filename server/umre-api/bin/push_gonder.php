<?php
declare(strict_types=1);

// Push kuyruğunu (PostgreSQL push_outbox) FCM HTTP v1 ile gönderir.
// Plesk: Zamanlanmış Görevler > PHP betiği > bu dosya, her dakika (* * * * *).
// Kullanım:  php bin/push_gonder.php            tek tur
//            php bin/push_gonder.php --loop 55  55 sn boyunca 2 sn'de bir (SOS gecikmesi birkaç sn)
// config.php: 'push' => ['fcm_project' => null (= project_id), 'topic_fallback' => true]

use UmreApi\Clock;
use UmreApi\Config;
use UmreApi\Db;
use UmreApi\Factory;
use UmreApi\FileCache;
use UmreApi\GoogleAccessToken;
use UmreApi\Push\FcmTransport;
use UmreApi\Push\PushQueue;
use UmreApi\ServiceAccount;

require __DIR__ . '/_cli.php';

$privateDir = Factory::privateDir(dirname(__DIR__));
$configFile = $privateDir . '/config.php';
if (!is_file($configFile)) {
    fwrite(STDERR, "config.php bulunamadı: $privateDir\n");
    exit(2);
}
$cfg = Config::withDefaults((array)require $configFile);
$db = Db::fromConfig($cfg);
if ($db === null) {
    fwrite(STDERR, "config.php: PostgreSQL (db_dsn) tanımlı değil.\n");
    exit(2);
}
$saFile = (string)($cfg['service_account_file'] ?? '') !== '' ? (string)$cfg['service_account_file'] : $privateDir . '/service-account.json';
if (!is_file($saFile)) {
    fwrite(STDERR, "Servis hesabı yok ($saFile): FCM'e gönderilemez.\n");
    exit(2);
}
$push = (array)($cfg['push'] ?? []);
$clock = new Clock();
$tokens = new GoogleAccessToken(ServiceAccount::fromFile($saFile), new \UmreApi\CurlHttp(), new FileCache($privateDir . '/cache'), $clock, [FcmTransport::SCOPE]);
$queue = new PushQueue($db, new FcmTransport((string)($push['fcm_project'] ?? $cfg['project_id']), $tokens), $clock, (bool)($push['topic_fallback'] ?? true));

$lock = fopen($privateDir . '/push_gonder.lock', 'c');
if ($lock === false || !flock($lock, LOCK_EX | LOCK_NB)) {
    echo "Önceki çalışma sürüyor, atlandı.\n";
    exit(0);
}

$loop = 0;
$i = array_search('--loop', $argv, true);
if ($i !== false) {
    $loop = max(0, min(58, (int)($argv[$i + 1] ?? 55)));
}
$until = time() + $loop;
$tot = ['rows' => 0, 'sent' => 0, 'invalid' => 0, 'failed' => 0];
do {
    try {
        $r = $queue->run();
    } catch (\Throwable $e) {
        error_log('push_gonder: ' . $e->getMessage());
        fwrite(STDERR, "Hata: kuyruk işlenemedi (ayrıntı sunucu logunda).\n");
        exit(1);
    }
    foreach ($tot as $k => $_) {
        $tot[$k] += $r[$k];
    }
    if ($loop > 0 && time() < $until) {
        sleep(2);
    }
} while ($loop > 0 && time() < $until);
echo "Satır: {$tot['rows']}, giden: {$tot['sent']}, geçersiz jeton: {$tot['invalid']}, hata: {$tot['failed']}\n";
