<?php
declare(strict_types=1);

// Kapsam denetimi: Firebase'deki gerçek koleksiyon/yol/hesap/dosya listesini Plan eşlemesiyle karşılaştırır.
// Yalnız okur. Ekrana yalnız adlar ve sayılar yazılır (veri yazılmaz).
// Kullanım: php bin/fs_kapsam.php [--json=<dosya>]
// Çıkış kodu: 0 = her kaynağın eşlemesi var, 1 = eşlenmeyen kaynak var.

use UmreApi\Migration\Plan;

require __DIR__ . '/_cli.php';
require __DIR__ . '/_kaynak.php';

$boot = umre_cli_boot(true);
$k = umre_firebase_kaynak($boot);
$opts = umre_cli_opts(['json:']);
$rep = ['firestore' => [], 'rtdb' => [], 'auth' => [], 'storage' => []];
$eksik = 0;

echo "Firestore:\n";
$k->walk(static function (string $pattern, ?string $parent, array $docs) use (&$rep): void {
    $rep['firestore'][$pattern] ??= ['belge' => 0, 'silinmis_ust' => 0, 'alanlar' => []];
    foreach ($docs as $d) {
        if ($d === null) {
            $rep['firestore'][$pattern]['silinmis_ust']++;
            continue;
        }
        $rep['firestore'][$pattern]['belge']++;
        foreach (array_keys($d) as $f) {
            $rep['firestore'][$pattern]['alanlar'][(string)$f] = ($rep['firestore'][$pattern]['alanlar'][(string)$f] ?? 0) + 1;
        }
    }
});
ksort($rep['firestore']);
foreach ($rep['firestore'] as $p => $r) {
    $durum = Plan::durum($p);
    $eksik += $durum === 'EŞLEME YOK' && $r['belge'] > 0 ? 1 : 0;
    printf("  %-32s belge %5d  silinmiş üst %3d  %s\n", $p, $r['belge'], $r['silinmis_ust'], $durum);
}

echo "Realtime DB kök yolları:\n";
foreach ($k->rtdbRoots() as $root) {
    $v = $k->rtdbGet($root);
    $durum = Plan::rtdbDurum($root);
    $eksik += $durum === 'EŞLEME YOK' ? 1 : 0;
    $rep['rtdb'][$root] = ['anahtar' => is_array($v) ? count($v) : 1, 'durum' => $durum];
    printf("  %-32s anahtar %5d  %s\n", $root, $rep['rtdb'][$root]['anahtar'], $durum);
}

$users = $k->authUsers();
$say = ['hesap' => count($users), 'sifre_ozetli' => 0, 'ozet_gizlenmis' => 0, 'saglayici' => [], 'alanlar' => []];
foreach ($users as $u) {
    $h = (string)($u['passwordHash'] ?? '');
    if ($h !== '') {
        $say[base64_decode($h) === 'REDACTED' ? 'ozet_gizlenmis' : 'sifre_ozetli']++;
    }
    foreach ($u['providerUserInfo'] ?? [] as $p) {
        $id = (string)($p['providerId'] ?? '?');
        $say['saglayici'][$id] = ($say['saglayici'][$id] ?? 0) + 1;
    }
    foreach (array_keys($u) as $f) {
        $say['alanlar'][$f] = ($say['alanlar'][$f] ?? 0) + 1;
    }
}
$say['hash_ayari'] = $k->authHashConfig() !== null;
$rep['auth'] = $say;
echo 'Auth: ' . json_encode($say, JSON_UNESCAPED_UNICODE) . "\n";

echo "Storage:\n";
try {
    $buckets = $k->buckets();
    if ($buckets === []) {
        echo "  kova yok\n";
    }
    foreach ($buckets as $b) {
        $obj = $k->objects($b);
        $rep['storage'][$b] = ['dosya' => count($obj), 'bayt' => array_sum(array_column($obj, 'size'))];
        printf("  %-48s dosya %5d  bayt %d\n", $b, $rep['storage'][$b]['dosya'], $rep['storage'][$b]['bayt']);
        $eksik += count($obj) > 0 ? 1 : 0; // Storage taşıma aracı yok; dosya çıkarsa elle ele alınmalı
    }
} catch (\Throwable $e) {
    $rep['storage'] = ['hata' => $e->getMessage()];
    echo '  okunamadı: ' . $e->getMessage() . "\n";
}

if (is_string($opts['json'] ?? null)) {
    file_put_contents($opts['json'], json_encode($rep, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
}
echo $eksik === 0 ? "KAPSAM TAM\n" : "EŞLENMEYEN KAYNAK: $eksik\n";
exit($eksik === 0 ? 0 : 1);
