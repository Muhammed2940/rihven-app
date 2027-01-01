<?php
declare(strict_types=1);
// Bir hesabın (varsayılan: kök süper admin, config root_uid) giriş şifresini PostgreSQL'de belirler.
// Şifre klavyeden, ekranda görünmeden iki kez sorulur; komut satırına ve günlüğe yazılmaz.
// Kesmede kök hesabın eski şifresini korumak için: aynı şifreyi burada yeniden girin
// (Firebase özeti dışarı aktarılamaz). Hesabın Kullanıcı ID'si (login_id) yoksa üretilir ve yazdırılır.
//
// Kullanım:  php bin/sifre_belirle.php [--uid=<users.id>]
use UmreApi\Config;
use UmreApi\Factory;

require __DIR__ . '/_cli.php';

$opts = umre_cli_opts(['uid:', 'dsn:', 'user:', 'pass:']);
$privateDir = Factory::privateDir(dirname(__DIR__));
$cfg = Config::withDefaults((array)require $privateDir . '/config.php');
$uid = is_string($opts['uid'] ?? null) ? $opts['uid'] : (string)($cfg['root_uid'] ?? '');
if ($uid === '') {
    fwrite(STDERR, "--uid verin ya da config.php'de root_uid tanımlayın.\n");
    exit(2);
}
$s = Factory::build(umre_cli_dbcfg($cfg, $opts), $privateDir, '127.0.0.1')->services();
$db = $s->db();
$row = $db->one('SELECT id, user_name, user_type FROM users WHERE id = ? AND deleted_at IS NULL', [$uid]);
if ($row === null) {
    fwrite(STDERR, "Kullanıcı bulunamadı: $uid (önce veriler içe aktarılmalı).\n");
    exit(1);
}

$sor = static function (string $metin): string {
    fwrite(STDOUT, $metin);
    $tty = DIRECTORY_SEPARATOR === '/' && posix_isatty(STDIN);
    if ($tty) {
        shell_exec('stty -echo');
    }
    $v = fgets(STDIN);
    if ($tty) {
        shell_exec('stty echo');
    }
    fwrite(STDOUT, "\n");
    return rtrim((string)$v, "\r\n");
};

printf("Hesap: %s (%s)\n", (string)$row['user_name'], (string)$row['user_type']);
$a = $sor('Yeni şifre (en az 12 karakter): ');
if (mb_strlen($a) < 12) {
    fwrite(STDERR, "Şifre en az 12 karakter olmalı.\n");
    exit(2);
}
$b = $sor('Tekrar: ');
if (!hash_equals($a, $b)) {
    fwrite(STDERR, "Şifreler aynı değil.\n");
    exit(2);
}
$acc = $s->accounts();
$acc->storeSecret($uid, 'password', $a, 'cli');
$id = $acc->ensureLoginId($uid);
printf("Şifre kaydedildi. Giriş: Kullanıcı ID %s + bu şifre.\n", $id);
