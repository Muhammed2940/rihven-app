<?php
declare(strict_types=1);

// Paralel yarış testleri için ayrı süreç: kendi PDO bağlantısıyla bir istek yapar.
// Kullanım (yalnız tests/pg_tests.php çağırır): php tests/pg_worker.php <spec.json>
// spec: {cfg, now, start_at (microtime), google_certs?, method, path, body, token?, ip}
// Çıktı: {"status": ..., "body": ...}

namespace UmreApi\Tests;

use UmreApi\Clock;

require __DIR__ . '/../src/bootstrap.php';
require __DIR__ . '/Fakes.php';
require __DIR__ . '/PgKit.php';

ini_set('error_log', sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'umre-pg-worker.log');
$spec = json_decode((string)file_get_contents($argv[1]), true);
$clock = new Clock();
$clock->set((int)$spec['now']);
$db = PgKit::db();
$db->pdo(); // bağlantı başlangıç anından önce açılsın
$api = PgKit::api($spec['cfg'], $clock, $db);
if (isset($spec['google_certs'])) {
    $api->services()->googleCerts = new StaticCerts($spec['google_certs']);
}
while (microtime(true) < (float)$spec['start_at']) {
    usleep(200);
}
[$st, $body] = PgKit::call($api, $spec['method'], $spec['path'], $spec['body'] ?? null, $spec['token'] ?? null, $spec['ip'] ?? '9.9.9.9');
echo json_encode(['status' => $st, 'body' => $body]);
