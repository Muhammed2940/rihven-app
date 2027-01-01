<?php
declare(strict_types=1);

// E-posta kuyruğunu (Firestore email_outbox, durum 'bekliyor') SMTP ile gönderir.
// Plesk: Zamanlanmış Görevler > PHP betiği > bu dosya, her dakika (* * * * *).
// Kullanım:  php bin/mail_gonder.php

use UmreApi\MailQueue;
use UmreApi\SmtpMailer;

require __DIR__ . '/_cli.php';

$boot = umre_cli_boot(true);
$cfg = $boot['cfg'];
$smtp = $cfg['smtp'] ?? null;
if (!is_array($smtp) || (string)($smtp['host'] ?? '') === '' || (string)($smtp['from'] ?? '') === '') {
    fwrite(STDERR, "config.php: 'smtp' (host, from, ...) tanımlı değil.\n");
    exit(2);
}

// Çakışan çalışmalar (önceki dakika bitmediyse) birbirini beklemeden çıksın.
$lock = fopen($boot['privateDir'] . '/mail_gonder.lock', 'c');
if ($lock === false || !flock($lock, LOCK_EX | LOCK_NB)) {
    echo "Önceki çalışma sürüyor, atlandı.\n";
    exit(0);
}

// pg modunda kuyruk PostgreSQL'dedir (panel ve web formu oraya yazar).
$store = ($cfg['auth_mode'] ?? '') === 'pg'
    ? new \UmreApi\Modules\ControlCenter\PgLeadStore(\UmreApi\Db::fromConfig($cfg))
    : $boot['parts']['db'];
$queue = new MailQueue($store, new SmtpMailer($smtp), $boot['parts']['clock']);
try {
    $r = $queue->run();
} catch (\Throwable $e) {
    error_log('mail_gonder: ' . $e->getMessage());
    fwrite(STDERR, "Hata: kuyruk işlenemedi (ayrıntı sunucu logunda).\n");
    exit(1);
}
echo "Gönderilen: {$r['sent']}, hata: {$r['failed']}, atlanan: {$r['skipped']}\n";
