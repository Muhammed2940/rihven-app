<?php
declare(strict_types=1);

// Firestore + RTDB dökümü (taşıma adım 2). Servis hesabıyla okur (kurallar atlanır), yazmaz.
// Kullanım: php bin/fs_export.php [--out=private/export/<tarih>]
// Çıktı: <koleksiyon>.ndjson, rtdb.ndjson, ozet.json. Klasör private/ altında kalmalı (kişisel veri).
// Sıra ve kesme planı: docs/POSTGRES_GECIS.md §6.1, docs/KESME_PROVASI.md.

use UmreApi\Migration\Exporter;
use UmreApi\Migration\Plan;

require __DIR__ . '/_cli.php';
require __DIR__ . '/_kaynak.php';

umask(0077); // döküm kişisel veri ve şifre özeti içerir

$boot = umre_cli_boot(true);
$opts = umre_cli_opts(['out:']);
$out = is_string($opts['out'] ?? null) ? $opts['out'] : $boot['privateDir'] . '/export/' . gmdate('Ymd-His');
$t0 = microtime(true);
try {
    $k = umre_firebase_kaynak($boot);
    // Listede olmayan koleksiyon/yol sessizce atlanmasın (alt koleksiyonlar için: bin/fs_kapsam.php).
    $bilinmeyen = [
        ...array_filter($k->collectionIds(), static fn(string $c) => Plan::durum($c) === 'EŞLEME YOK' && $c !== 'users'),
        ...array_filter($k->rtdbRoots(), static fn(string $r) => Plan::rtdbDurum($r) === 'EŞLEME YOK'),
    ];
    if ($bilinmeyen !== []) {
        throw new \RuntimeException('eşlemesi olmayan kaynak: ' . implode(', ', $bilinmeyen) . ' (src/Migration/Plan.php)');
    }
    (new Exporter($boot['parts']['db'], $boot['parts']['rtdb']))->run($out, log: static fn(string $m) => print("  $m\n"));
    $users = $k->authUsers();
    file_put_contents("$out/firebase_auth.json", json_encode(['users' => $users], JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR));
    printf("  auth hesapları: %d\n", count($users));
    $hash = $k->authHashConfig();
    if ($hash === null) {
        throw new \RuntimeException('Auth şifre özeti parametreleri okunamadı (servis hesabı yetkisi).');
    }
    file_put_contents("$out/firebase_scrypt.json", json_encode($hash, JSON_THROW_ON_ERROR));
} catch (\Throwable $e) {
    fwrite(STDERR, 'Döküm başarısız: ' . $e->getMessage() . "\n");
    exit(1);
}
printf("Döküm tamam (%.1f sn): %s\n", microtime(true) - $t0, $out);
