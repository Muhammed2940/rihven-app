<?php
declare(strict_types=1);

// Firestore + RTDB dökümü (taşıma adım 2). Servis hesabıyla okur (kurallar atlanır), yazmaz.
// Kullanım: php bin/fs_export.php [--out=private/export/<tarih>]
// Çıktı: <koleksiyon>.ndjson, rtdb.ndjson, ozet.json. Klasör private/ altında kalmalı (kişisel veri).
// Sıra ve kesme planı: docs/POSTGRES_GECIS.md §6.1, docs/KESME_PROVASI.md.

use UmreApi\Migration\Exporter;

require __DIR__ . '/_cli.php';

$boot = umre_cli_boot(true);
$opts = getopt('', ['out:']);
$out = is_string($opts['out'] ?? null) ? $opts['out'] : $boot['privateDir'] . '/export/' . gmdate('Ymd-His');
$t0 = microtime(true);
try {
    (new Exporter($boot['parts']['db'], $boot['parts']['rtdb']))->run($out, log: static fn(string $m) => print("  $m\n"));
} catch (\Throwable $e) {
    fwrite(STDERR, 'Döküm başarısız: ' . $e->getMessage() . "\n");
    exit(1);
}
printf("Döküm tamam (%.1f sn): %s\n", microtime(true) - $t0, $out);
