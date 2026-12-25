<?php
declare(strict_types=1);

// PostgreSQL testleri (P0a + P0b). tests/run.php, UMRE_TEST_DSN tanımlıysa bu dosyayı yükler.
// Veritabanı adı "test" içermeli: public şeması her çalıştırmada SİLİNİP göçlerle yeniden kurulur.
// Yerel: powershell -File bin\yerel.ps1 test

namespace UmreApi\Tests;

use UmreApi\Api;
use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\PgAccounts;
use UmreApi\Auth\PgAudit;
use UmreApi\Auth\PgRateLimiter;
use UmreApi\Auth\Policy;
use UmreApi\Auth\RefreshTokens;
use UmreApi\Auth\TokenService;
use UmreApi\Clock;
use UmreApi\Db;
use UmreApi\Http\Router;
use UmreApi\Jwt;
use UmreApi\Maintenance;
use UmreApi\Migrator;
use UmreApi\Request;
use UmreApi\Response;
use UmreApi\Secrets;

require_once __DIR__ . '/PgKit.php';

const PG_T0 = 1_800_000_000;
const GOOGLE_AUD = 'test-android.apps.googleusercontent.com';

$PGDB = PgKit::db();
$dbName = (string)$PGDB->value('SELECT current_database()');
if (!str_contains($dbName, 'test')) {
    fwrite(STDERR, "UMRE_TEST_DSN veritabanı adı 'test' içermeli (şema silinir): $dbName\n");
    exit(2);
}
$PGDB->execScript('DROP SCHEMA IF EXISTS public CASCADE; CREATE SCHEMA public;');
$GLOBALS['PGDB'] = $PGDB;
$GLOBALS['JWT_PEM'] = TokenService::generateKeyPem();
$GLOBALS['JWT_PEM2'] = TokenService::generateKeyPem();

/** @return array<string,mixed> */
function pgCfg(array $over = []): array
{
    return $over + [
        'auth_mode' => 'pg',
        'pepper' => PEPPER,
        'bcrypt_cost' => 4,
        'argon_memory_kib' => 1024,
        'argon_time' => 1,
        'jwt_keys' => ['k1' => $GLOBALS['JWT_PEM']],
        'jwt_active_kid' => 'k1',
        'root_uid' => 'pg_root',
        'google_client_ids' => [GOOGLE_AUD, 'test-web.apps.googleusercontent.com'],
        'maintenance_every' => 0,
    ];
}

final class PgEnv
{
    public Clock $clock;
    public Db $db;
    public Api $api;
}

function pgEnv(array $cfg = []): PgEnv
{
    $e = new PgEnv();
    $e->clock = new Clock();
    $e->clock->set(PG_T0);
    $e->db = $GLOBALS['PGDB'];
    $e->db->execScript('TRUNCATE rate_limit_hits, auth_attempts');
    $e->api = PgKit::api(pgCfg($cfg), $e->clock, $e->db);
    global $G_PUB;
    $e->api->services()->googleCerts = new StaticCerts(['gk1' => $G_PUB]);
    return $e;
}

function pgCall(PgEnv $e, string $method, string $path, ?array $body = null, ?string $token = null, string $ip = '9.9.9.9', array $headers = []): array
{
    return PgKit::call($e->api, $method, $path, $body, $token, $ip, $headers);
}

/** Benzersiz kimlik/ID üreticileri. */
function uniq(string $p): string
{
    static $n = 0;
    $n++;
    return $p . '_' . $n . '_' . bin2hex(random_bytes(3));
}

function newLoginId(): string
{
    static $used = [];
    do {
        $id = Secrets::loginId();
    } while (isset($used[$id]));
    $used[$id] = true;
    return $id;
}

/** Geçerli algoritmalı, benzersiz sahte TC. */
function newTc(): string
{
    static $used = [];
    do {
        $d = [random_int(1, 9)];
        for ($i = 1; $i < 9; $i++) {
            $d[] = random_int(0, 9);
        }
        $odd = $d[0] + $d[2] + $d[4] + $d[6] + $d[8];
        $even = $d[1] + $d[3] + $d[5] + $d[7];
        $d[] = (($odd * 7 - $even) % 10 + 10) % 10;
        $d[] = array_sum($d) % 10;
        $tc = implode('', $d);
    } while (isset($used[$tc]));
    $used[$tc] = true;
    return $tc;
}

function pgAgency(PgEnv $e, ?string $id = null): string
{
    $id ??= uniq('ag');
    $e->db->exec('INSERT INTO agencies (id, name) VALUES (?, ?)', [$id, 'Acente ' . $id]);
    return $id;
}

/** @param array<string,mixed> $extra @return array{id:string,login_id:string,secret:string} */
function pgUser(PgEnv $e, string $type, ?string $agency = null, array $extra = [], ?string $secret = null): array
{
    $id = $extra['id'] ?? uniq('u');
    unset($extra['id']);
    $lid = array_key_exists('login_id', $extra) ? $extra['login_id'] : newLoginId();
    unset($extra['login_id']);
    $row = ['id' => $id, 'login_id' => $lid, 'user_type' => $type, 'agency_id' => $agency, 'user_name' => 'Ad ' . $id] + $extra;
    $cols = array_keys($row);
    $e->db->exec('INSERT INTO users (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?')) . ')', array_values($row));
    $kind = PgAccounts::kindFor($type);
    $secret ??= $kind === 'pin' ? Secrets::pin() : Secrets::password(10);
    if ($lid !== null) {
        $e->api->services()->accounts()->storeSecret($id, $kind, $secret, null);
    }
    return ['id' => $id, 'login_id' => (string)$lid, 'secret' => $secret];
}

function pgLogin(PgEnv $e, string $id, string $secret, string $ip = '9.9.9.9'): array
{
    return pgCall($e, 'POST', '/v1/auth/login', ['login_id' => $id, 'secret' => $secret], null, $ip);
}

function googleToken(array $o = []): string
{
    global $G_PRIV;
    $now = PG_T0;
    $claims = $o + ['iss' => 'https://accounts.google.com', 'aud' => GOOGLE_AUD, 'sub' => 'g-sub-1', 'email' => 'a@example.com',
        'email_verified' => true, 'name' => 'Google Kişi', 'iat' => $now - 10, 'exp' => $now + 3000];
    foreach ($o as $k => $v) {
        if ($v === null) {
            unset($claims[$k]);
        }
    }
    return Jwt::signRs256($claims, $G_PRIV, ['kid' => 'gk1']);
}

/**
 * Aynı anda n ayrı PHP süreci (ayrı PDO bağlantısı) başlatır; hepsi start_at anında isteği atar.
 * @param callable(int):array<string,mixed> $req i -> {method, path, body, token?, ip?}
 * @return list<array{status:int,body:array<string,mixed>}>
 */
function parallel(int $n, callable $req, array $cfg, int $now, array $extra = []): array
{
    $dir = tmpdir('umre-par-');
    mkdir($dir);
    $start = microtime(true) + 2.5;
    $procs = [];
    for ($i = 0; $i < $n; $i++) {
        $spec = ['cfg' => $cfg, 'now' => $now, 'start_at' => $start] + $extra + $req($i);
        $f = $dir . DIRECTORY_SEPARATOR . "s$i.json";
        file_put_contents($f, json_encode($spec));
        $env = getenv() + ['UMRE_TEST_DSN' => (string)getenv('UMRE_TEST_DSN')];
        $p = proc_open([PHP_BINARY, __DIR__ . '/pg_worker.php', $f], [1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes, null, $env);
        $procs[] = [$p, $pipes];
    }
    $out = [];
    foreach ($procs as [$p, $pipes]) {
        $o = stream_get_contents($pipes[1]);
        $err = stream_get_contents($pipes[2]);
        fclose($pipes[1]);
        fclose($pipes[2]);
        proc_close($p);
        $j = json_decode((string)$o, true);
        $out[] = is_array($j) ? $j : ['status' => -1, 'body' => ['raw' => $o, 'err' => $err]];
    }
    return $out;
}

// =============================================================================== P0a

test('PG: göç boş DB\'de uygulanır, ikinci çalıştırma işlem yapmaz', function () {
    $db = $GLOBALS['PGDB'];
    $m = new Migrator($db, __DIR__ . '/../sql');
    same([], $m->applied(), 'boş DB');
    $done = $m->migrate();
    same(['001_sema', '002_auth_ek', '003_rt_imlec'], array_slice($done, 0, 3), 'çekirdek göçler önce');
    same($m->available(), $done, 'tümü sırayla (modül göçleri 010-049 dahil)');
    foreach ($done as $v) {
        ok(preg_match('/^(00[0-9]|0[1-5][0-9])_[a-z0-9_]+$/D', $v) === 1, "göç adı/numara aralığı: $v");
    }
    same([], $m->migrate(), 'ikinci çalıştırma');
    same([], $m->pending());
    ok((int)$db->value("SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE'") >= 84, '001: 83 tablo (schema_migrations dahil) + 002: rate_limit_hits');
    ok($db->value("SELECT to_regclass('public.v_puan_bakiye')::text") !== null, 'görünüm');
});

test('PG: Db tx geri alma, iç içe savepoint, 40001 yeniden deneme', function () {
    $db = $GLOBALS['PGDB'];
    $db->execScript('CREATE TEMP TABLE tt (v int)');
    try {
        $db->tx(function (Db $d) {
            $d->exec('INSERT INTO tt VALUES (1)');
            throw new \RuntimeException('geri al');
        });
    } catch (\RuntimeException $e) {
    }
    same(0, (int)$db->value('SELECT count(*) FROM tt'), 'dış işlem geri alındı');
    $db->tx(function (Db $d) {
        $d->exec('INSERT INTO tt VALUES (1)');
        try {
            $d->tx(function (Db $d2) {
                $d2->exec('INSERT INTO tt VALUES (2)');
                throw new \RuntimeException('iç');
            });
        } catch (\RuntimeException $e) {
        }
        ok($d->inTx(), 'hâlâ işlemde');
    });
    same([1], array_map('intval', array_column($db->all('SELECT v FROM tt ORDER BY v'), 'v')), 'yalnız iç geri alındı');
    $n = 0;
    $r = $db->tx(function (Db $d) use (&$n) {
        $n++;
        if ($n === 1) {
            $d->execScript("DO \$\$ BEGIN RAISE EXCEPTION 'yaris' USING ERRCODE = '40001'; END \$\$");
        }
        return 'tamam';
    });
    same('tamam', $r);
    same(2, $n, 'serileştirme hatasında bir kez daha denendi');
    same(true, $db->value('SELECT ?::boolean', [true]), 'bool parametre');
    same(5, (int)$db->value('SELECT ?::int + 2', [3]), 'int parametre');
    $db->execScript('DROP TABLE tt');
});

test('PG: GET /v1/health DB ping; DB yoksa 503 down', function () {
    $e = pgEnv();
    [$st, $b] = pgCall($e, 'GET', '/v1/health');
    same(200, $st);
    same(['ok' => true, 'version' => Api::VERSION, 'db' => 'ok'], $b);
    $bad = new Db('pgsql:host=127.0.0.1;port=1;dbname=yok;connect_timeout=1');
    $api = PgKit::api(pgCfg(), $e->clock, $bad);
    [$st, $b] = PgKit::call($api, 'GET', '/v1/health');
    same(503, $st);
    same('down', $b['db']);
    [$st, $b] = PgKit::call($api, 'GET', '/v1/me', null, 'x');
    ok(in_array($st, [401, 503], true), 'DB yokken korumalı uç 401/503');
    [$st, $b] = PgKit::call($api, 'POST', '/v1/auth/login', ['login_id' => '1234567', 'secret' => '123456']);
    same(503, $st);
    same('db_unavailable', $b['error'], 'bağlantı ayrıntısı sızmaz');
});

test('Router: parametreli yol, 404/405, çakışma, modül yükleme', function () {
    $r = new Router();
    $r->get('/v1/x/{id}', fn(Request $q, array $p) => new Response(200, $p));
    $r->delete('/v1/x/{id}', fn(Request $q, array $p) => new Response(204, []));
    $m = $r->match('GET', '/v1/x/ab%20c/');
    same(['id' => 'ab c'], $m['params']);
    same(['GET', 'DELETE'], $m['methods']);
    $m = $r->match('POST', '/v1/x/1');
    ok($m['route'] === null && $m['methods'] !== [], '405');
    $m = $r->match('GET', '/v1/x/1/2');
    same([], $m['methods'], '404');
    $threw = false;
    try {
        $r->get('/v1/x/{baska}', fn() => new Response(200, []));
    } catch (\LogicException $e) {
        $threw = true;
    }
    ok($threw, 'aynı kalıp iki kez eklenemez');
    $e = pgEnv();
    $list = $e->api->router()->list();
    foreach (['POST /v1/auth/login', 'POST /v1/auth/refresh', 'POST /v1/auth/google', 'GET /v1/me', 'GET /v1/me/bootstrap', 'GET /v1/health', 'POST /v1/track'] as $x) {
        ok(in_array($x, $list, true), "yol var: $x");
    }
    ok(in_array('POST /v1/admin/accounts', $list, true), 'pg modunda hesap açma ucu Users modülünden (P1)');
    same(401, pgCall($e, 'POST', '/v1/admin/reset-secret', ['uid' => 'x'])[0], 'Firebase sürümü değil, PG sürümü (giriş ister)');
    same(404, pgCall($e, 'POST', '/v1/track', ['token' => str_repeat('a', 43)])[0], 'pg modunda /v1/track PostgreSQL sürümü (P5)');
    same(415, pgCall($e, 'PATCH', '/v1/me', null, null, '9.9.9.9', ['content-type' => 'text/plain'])[0]);
});

// =============================================================================== P0b: giriş

test('PG login: PIN ile giriş, jeton çifti, me, ES256 imza', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    [$st, $b] = pgLogin($e, $u['login_id'], $u['secret']);
    same(200, $st, json_encode($b));
    same('Bearer', $b['token_type']);
    same(900, $b['expires_in']);
    same(5184000, $b['refresh_expires_in']);
    ok(RefreshTokens::wellFormed($b['refresh_token']), 'yenileme jetonu 43 karakter base64url');
    same(false, $b['must_change_secret']);
    same('misafir', $b['me']['role']);
    same('pin', $b['me']['amr']);
    same($ag, $b['me']['agency']['id']);
    ok(!isset($b['firebase_token']), 'köprü kapalıyken firebase_token yok');
    $p = Jwt::parse($b['access_token']);
    same('ES256', $p['header']['alg']);
    same('k1', $p['header']['kid']);
    same($u['id'], $p['claims']['sub']);
    same('rihven-app', $p['claims']['aud']);
    same(PG_T0 + 900, $p['claims']['exp']);
    ok(!isset($p['claims']['role']) && !isset($p['claims']['agency_id']), 'rol/acente JWT\'de yok');
    same(1, (int)$e->db->value('SELECT count(*) FROM auth_refresh_tokens WHERE user_id = ?', [$u['id']]));
    same(64, strlen((string)$e->db->value('SELECT token_hash FROM auth_refresh_tokens WHERE user_id = ?', [$u['id']])), 'yalnız özet saklanır');
    [$st, $me] = pgCall($e, 'GET', '/v1/me', null, $b['access_token']);
    same(200, $st);
    same($u['id'], $me['user']['id']);
});

test('PG login: TC ile giriş; yanlış ID/PIN/devre dışı/silinmiş tek hata; bcrypt -> argon2id yükseltme', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $tc = newTc();
    $u = pgUser($e, 'misafir', $ag, ['user_tc' => $tc]);
    same(200, pgLogin($e, $tc, $u['secret'])[0], 'TC ile');
    same(401, pgLogin($e, '12345678901', $u['secret'])[0], 'algoritmaya uymayan TC');
    $e2 = pgEnv(['login_by_tc' => false]);
    same('invalid_credentials', pgLogin($e2, $tc, $u['secret'], '8.1.1.1')[1]['error'], 'login_by_tc kapalı');
    $bad = [pgLogin($e, $u['login_id'], '000001', '8.0.0.1'), pgLogin($e, newLoginId(), '123456', '8.0.0.2'), pgLogin($e, 'abc', 'x', '8.0.0.3')];
    $d = pgUser($e, 'misafir', $ag, ['disabled' => true]);
    $bad[] = pgLogin($e, $d['login_id'], $d['secret'], '8.0.0.4');
    $del = pgUser($e, 'misafir', $ag);
    $e->db->exec('UPDATE users SET deleted_at = now() WHERE id = ?', [$del['id']]);
    $bad[] = pgLogin($e, $del['login_id'], $del['secret'], '8.0.0.5');
    foreach ($bad as $i => [$st, $b]) {
        same(401, $st, "hata $i");
        same(['error' => 'invalid_credentials', 'message' => AuthServiceMsg()], $b, "tek mesaj $i");
    }
    same(400, pgCall($e, 'POST', '/v1/auth/login', ['login_id' => 5])[0]);
    // bcrypt_hmac (Firestore'dan taşınan) özet girişte argon2id'ye yükselir.
    $m = pgUser($e, 'misafir', $ag);
    $e->db->exec("UPDATE auth_secrets SET algo = 'bcrypt_hmac', hash = ? WHERE user_id = ?", [Secrets::hash($m['secret'], 4, PEPPER), $m['id']]);
    same(200, pgLogin($e, $m['login_id'], $m['secret'], '8.0.0.6')[0], 'bcrypt özetle giriş');
    same(defined('PASSWORD_ARGON2ID') ? 'argon2id_hmac' : 'bcrypt_hmac', $e->db->value('SELECT algo FROM auth_secrets WHERE user_id = ?', [$m['id']]));
    same(200, pgLogin($e, $m['login_id'], $m['secret'], '8.0.0.6')[0], 'yükseltilmiş özetle giriş');
    // personel şifresi -> amr password
    $s = pgUser($e, 'acente_admin', $ag);
    [$st, $b] = pgLogin($e, $s['login_id'], $s['secret'], '8.0.0.7');
    same('password', $b['me']['amr']);
});

function AuthServiceMsg(): string
{
    return \UmreApi\Auth\AuthService::MSG_INVALID;
}

test('PG kilit: 5 yanlış PIN -> o ağdan doğru PIN de red; başka ağ açık; 15 dk sonra açılır; yeni PIN kilidi düşürür', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $wrong = $u['secret'] === '000001' ? '000002' : '000001';
    for ($i = 0; $i < 5; $i++) {
        same(401, pgLogin($e, $u['login_id'], $wrong, '5.5.5.5')[0]);
    }
    same(401, pgLogin($e, $u['login_id'], $u['secret'], '5.5.5.5')[0], 'kilitliyken doğru PIN reddedilir');
    same(200, pgLogin($e, $u['login_id'], $u['secret'], '6.6.6.6')[0], 'başka ağdan giriş açık');
    same(200, pgLogin($e, $u['login_id'], $u['secret'], '2001:db8:1:2::9')[0], 'IPv6 başka /64');
    $e->clock->advance(901);
    same(200, pgLogin($e, $u['login_id'], $u['secret'], '5.5.5.5')[0], '15 dk sonra açılır');
    // Yeniden kilitle, sonra yeni PIN ver: kuşak değişir, kilit düşer.
    for ($i = 0; $i < 6; $i++) {
        pgLogin($e, $u['login_id'], $wrong, '5.5.5.5');
    }
    same(401, pgLogin($e, $u['login_id'], $u['secret'], '5.5.5.5')[0]);
    $e->clock->advance(1);
    $new = Secrets::pin();
    $e->api->services()->accounts()->storeSecret($u['id'], 'pin', $new, null);
    same(200, pgLogin($e, $u['login_id'], $new, '5.5.5.5')[0], 'yeni PIN ile kilit yok');
    ok((int)$e->db->value("SELECT count(*) FROM auth_attempts WHERE key ~ '^[0-9a-f]{40}$'") >= 1, 'anahtarlar HMAC, IP düz yok');
    same(0, (int)$e->db->value("SELECT count(*) FROM auth_attempts WHERE key LIKE '%5.5.5.5%'"));
});

test('PG kilit yarışı: 20 paralel yanlış PIN -> sayaç kayıpsız, kilit devrede, doğru PIN de red', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    // 1) Sınır yüksekken 20 paralel deneme: atomik sayaç tam 20 (kayıp güncelleme yok).
    $u0 = pgUser($e, 'misafir', $ag);
    $w0 = $u0['secret'] === '000001' ? '000002' : '000001';
    $res = parallel(20, fn(int $i) => ['method' => 'POST', 'path' => '/v1/auth/login', 'body' => ['login_id' => $u0['login_id'], 'secret' => $w0], 'ip' => '7.7.7.6'],
        pgCfg(['max_failed' => 100]), PG_T0);
    same(20, count(array_filter($res, fn($r) => $r['status'] === 401)), 'hepsi 401: ' . json_encode(array_slice($res, 0, 2)));
    same(20, (int)$e->db->value('SELECT max(n) FROM auth_attempts WHERE user_id = ?', [$u0['id']]), 'atomik sayaç: kayıp güncelleme yok');
    // 2) Sınır 5: dilimdeki gerçek doğrulama sayısı en çok 5 (n > 5 olan istekler doğrulamadan döner), kilit yazılır.
    $u = pgUser($e, 'misafir', $ag);
    $wrong = $u['secret'] === '000001' ? '000002' : '000001';
    $res = parallel(20, fn(int $i) => ['method' => 'POST', 'path' => '/v1/auth/login', 'body' => ['login_id' => $u['login_id'], 'secret' => $wrong], 'ip' => '7.7.7.7'], pgCfg(), PG_T0);
    $codes = array_count_values(array_map(fn($r) => (string)$r['status'], $res));
    same(['401' => 20], $codes, 'hepsi 401: ' . json_encode(array_slice($res, 0, 2)));
    $n = (int)$e->db->value('SELECT max(n) FROM auth_attempts WHERE user_id = ?', [$u['id']]);
    ok($n >= 5 && $n <= 20, "sayaç $n");
    ok($e->db->value('SELECT max(locked_until) FROM auth_attempts WHERE user_id = ?', [$u['id']]) !== null, 'kilit yazıldı');
    same(401, pgLogin($e, $u['login_id'], $u['secret'], '7.7.7.7')[0], 'kilit: doğru PIN reddedilir');
    same(200, pgLogin($e, $u['login_id'], $u['secret'], '7.7.7.8')[0], 'başka ağ açık');
});

test('PG hız sınırları: IP 30/10dk, kimlik başına 50/saat (personel muaf), global; retry_after', function () {
    $e = pgEnv(['ip_limit' => 3, 'account_limit' => 4, 'global_limit' => 1000]);
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    for ($i = 0; $i < 3; $i++) {
        pgLogin($e, $u['login_id'], '000009', '4.4.4.4');
    }
    [$st, $b, $h] = pgLogin($e, $u['login_id'], $u['secret'], '4.4.4.4');
    same(429, $st);
    same('rate_limited', $b['error']);
    ok($b['retry_after'] > 0 && $h['Retry-After'] === (string)$b['retry_after'], 'retry_after');
    // kimlik sınırı: farklı IP'lerden 4 deneme (ilk 3 yukarıda), sonra doğru PIN bile red (misafir)
    pgLogin($e, $u['login_id'], '000009', '4.4.5.1');
    same(401, pgLogin($e, $u['login_id'], $u['secret'], '4.4.5.2')[0], 'kimlik sınırı dolunca misafir girişi red');
    $s = pgUser($e, 'yonetici');
    for ($i = 0; $i < 5; $i++) {
        pgLogin($e, $s['login_id'], 'yanlis-sifre', '4.4.6.' . $i);
    }
    same(200, pgLogin($e, $s['login_id'], $s['secret'], '4.4.7.1')[0], 'personel kimlik sınırından muaf');
    $e3 = pgEnv(['global_limit' => 2]);
    pgLogin($e3, '1234567', 'x', '1.0.0.1');
    pgLogin($e3, '1234567', 'x', '1.0.0.2');
    same(429, pgLogin($e3, '1234567', 'x', '1.0.0.3')[0], 'global sınır');
});

test('PgRateLimiter: kayan pencere, 20 paralel istekte tam limit kadar izin', function () {
    $db = $GLOBALS['PGDB'];
    $c = new Clock();
    $c->set(PG_T0);
    $l = new PgRateLimiter($db, $c);
    $k = uniq('rl');
    same(0, $l->hit($k, 2, 60));
    same(0, $l->hit($k, 2, 60));
    same(60, $l->hit($k, 2, 60));
    $c->advance(30);
    same(30, $l->hit($k, 2, 60));
    $c->advance(31);
    same(0, $l->hit($k, 2, 60), 'pencereden çıkınca izin');
    $e = pgEnv(['ip_limit' => 5, 'global_limit' => 1000]);
    $res = parallel(20, fn(int $i) => ['method' => 'POST', 'path' => '/v1/auth/login', 'body' => ['login_id' => '1234567', 'secret' => 'x'], 'ip' => '3.3.3.3'], pgCfg(['ip_limit' => 5, 'global_limit' => 1000]), PG_T0);
    $codes = array_count_values(array_map(fn($r) => (string)$r['status'], $res));
    ksort($codes);
    same(['401' => 5, '429' => 15], $codes, 'tam 5 izin');
});

// =============================================================================== P0b: jetonlar

test('PG refresh: dönüşüm; eski jeton tekrar gelince TÜM aile iptal; başka aile etkilenmez', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $l1 = pgLogin($e, $u['login_id'], $u['secret'])[1];
    $l2 = pgLogin($e, $u['login_id'], $u['secret'], '9.9.9.8')[1]; // ikinci cihaz
    $e->clock->advance(100);
    [$st, $r1] = pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $l1['refresh_token']]);
    same(200, $st);
    ok($r1['refresh_token'] !== $l1['refresh_token'], 'yeni yenileme jetonu');
    same(['access_token', 'token_type', 'expires_in', 'refresh_token', 'refresh_expires_in'], array_keys($r1));
    $c = Jwt::parse($r1['access_token'])['claims'];
    same(PG_T0, $c['auth_time'], 'auth_time korunur');
    same(Jwt::parse($l1['access_token'])['claims']['sid'], $c['sid'], 'aynı aile');
    [$st, $r2] = pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $r1['refresh_token']]);
    same(200, $st, 'zincir devam eder');
    // 30 sn içinde eski jeton: aynı cihazda iki isolate yarışı sayılır; jeton verilmez, aile korunur.
    [$st, $b] = pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $r1['refresh_token']]);
    same([409, 'refresh_race'], [$st, $b['error']], 'yarış toleransı');
    // Saldırgan eski (kullanılmış) jetonu süre geçince getirir:
    $e->clock->advance(RefreshTokens::RACE_GRACE + 1);
    [$st, $b] = pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $l1['refresh_token']]);
    same(401, $st);
    same('refresh_reused', $b['error']);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $r2['refresh_token']])[1]['error'], 'ailenin en yeni jetonu da iptal');
    same(200, pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $l2['refresh_token']])[0], 'diğer cihazın ailesi etkilenmez');
    same(1, (int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'refresh_reuse' AND actor_uid = ?", [$u['id']]), 'denetim kaydı');
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => 'kisa'])[1]['error']);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => str_repeat('A', 43)])[1]['error']);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', [])[1]['error']);
});

test('PG refresh yarışı: aynı jetonla 20 paralel istek -> en çok 1 başarı, diğerleri refresh_race, aile korunur', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $l = pgLogin($e, $u['login_id'], $u['secret'])[1];
    $res = parallel(20, fn(int $i) => ['method' => 'POST', 'path' => '/v1/auth/refresh', 'body' => ['refresh_token' => $l['refresh_token']], 'ip' => '10.0.0.' . $i], pgCfg(), PG_T0 + 10);
    $codes = array_count_values(array_map(fn($r) => (string)$r['status'] . ':' . ($r['body']['error'] ?? 'ok'), $res));
    ok(($codes['200:ok'] ?? 0) <= 1, 'en çok bir başarı: ' . json_encode($codes));
    same(20, array_sum($codes));
    ok(($codes['409:refresh_race'] ?? 0) >= 19, 'diğerleri yarış: ' . json_encode($codes));
    same(($codes['200:ok'] ?? 0), (int)$e->db->value('SELECT count(*) FROM auth_refresh_tokens WHERE user_id = ? AND revoked_at IS NULL', [$u['id']]), 'kazananın yeni jetonu geçerli');
});

test('PG refresh: süresi dolmuş, devre dışı/silinmiş hesap -> invalid_refresh', function () {
    $e = pgEnv(['refresh_ttl' => 100]);
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $l = pgLogin($e, $u['login_id'], $u['secret'])[1];
    $e->clock->advance(101);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $l['refresh_token']])[1]['error']);
    $e = pgEnv();
    $u = pgUser($e, 'misafir', $ag);
    $l = pgLogin($e, $u['login_id'], $u['secret'])[1];
    $e->db->exec('UPDATE users SET disabled = true WHERE id = ?', [$u['id']]);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $l['refresh_token']])[1]['error']);
    same(0, (int)$e->db->value('SELECT count(*) FROM auth_refresh_tokens WHERE user_id = ? AND revoked_at IS NULL', [$u['id']]), 'devre dışı: aile iptal');
});

test('PG erişim jetonu: süre, imza, alg, anahtar döndürme, kuşak (token_revoked)', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $l = pgLogin($e, $u['login_id'], $u['secret'])[1];
    $at = $l['access_token'];
    same(401, pgCall($e, 'GET', '/v1/me')[0]);
    same('unauthorized', pgCall($e, 'GET', '/v1/me')[1]['error']);
    [$h, $p, $s] = explode('.', $at);
    $c = json_decode(Jwt::b64d($p), true);
    $c['sub'] = 'baskasi';
    same('invalid_token', pgCall($e, 'GET', '/v1/me', null, "$h." . Jwt::b64e(json_encode($c)) . ".$s")[1]['error'], 'iddia değişince imza bozulur');
    same('invalid_token', pgCall($e, 'GET', '/v1/me', null, Jwt::unsigned(['sub' => $u['id']]))[1]['error'], 'alg none');
    global $SA_PRIV;
    same('invalid_token', pgCall($e, 'GET', '/v1/me', null, Jwt::signRs256(['sub' => $u['id']], $SA_PRIV, ['kid' => 'k1']))[1]['error'], 'RS256 kabul edilmez');
    $other = new TokenService(['k1' => $GLOBALS['JWT_PEM2']], 'k1', $e->clock);
    same('invalid_token', pgCall($e, 'GET', '/v1/me', null, $other->issue($u['id'], 'pin', 1, 's', PG_T0))[1]['error'], 'yabancı anahtar');
    $e->clock->advance(899);
    same(200, pgCall($e, 'GET', '/v1/me', null, $at)[0]);
    $e->clock->advance(1);
    same('token_expired', pgCall($e, 'GET', '/v1/me', null, $at)[1]['error']);
    // Anahtar döndürme: yeni kid imzalar, eski kid ile verilmiş jeton hâlâ doğrulanır.
    $e2 = pgEnv(['jwt_keys' => ['k1' => $GLOBALS['JWT_PEM'], 'k2' => $GLOBALS['JWT_PEM2']], 'jwt_active_kid' => 'k2']);
    $l2 = pgLogin($e2, $u['login_id'], $u['secret'])[1];
    same('k2', Jwt::parse($l2['access_token'])['header']['kid']);
    same(200, pgCall($e2, 'GET', '/v1/me', null, $l['access_token'])[0], 'eski kid ile imzalı jeton geçerli');
    // Kuşak artınca eski erişim jetonu düşer.
    $e2->api->services()->authState()->bump($u['id']);
    same('token_revoked', pgCall($e2, 'GET', '/v1/me', null, $l2['access_token'])[1]['error']);
    $r = pgCall($e2, 'POST', '/v1/auth/refresh', ['refresh_token' => $l2['refresh_token']])[1];
    same(200, pgCall($e2, 'GET', '/v1/me', null, $r['access_token'])[0], 'refresh yeni kuşakla jeton verir');
});

test('PG: rol değişince sonraki istek yeni rolle; devre dışı -> 403; silinmiş -> 401; kök root_uid', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $at = pgLogin($e, $u['login_id'], $u['secret'])[1]['access_token'];
    same('misafir', pgCall($e, 'GET', '/v1/me', null, $at)[1]['role']);
    $e->db->exec("UPDATE users SET user_type = 'rehber' WHERE id = ?", [$u['id']]);
    same('rehber', pgCall($e, 'GET', '/v1/me', null, $at)[1]['role'], 'aynı jeton, yeni rol');
    $e->db->exec('UPDATE users SET disabled = true WHERE id = ?', [$u['id']]);
    same('account_disabled', pgCall($e, 'GET', '/v1/me', null, $at)[1]['error']);
    $e->db->exec('UPDATE users SET disabled = false, deleted_at = now() WHERE id = ?', [$u['id']]);
    same('invalid_token', pgCall($e, 'GET', '/v1/me', null, $at)[1]['error']);
    $root = pgUser($e, 'yonetici', null, ['id' => 'pg_root']);
    [$st, $b] = pgCall($e, 'GET', '/v1/me', null, pgLogin($e, $root['login_id'], $root['secret'])[1]['access_token']);
    same('super_admin', $b['role'], 'root_uid => super_admin');
    same(true, $b['is_root']);
});

test('PG logout: tek aile ve all=true (Bearer gerekir, kuşak artar)', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $a = pgLogin($e, $u['login_id'], $u['secret'])[1];
    $b = pgLogin($e, $u['login_id'], $u['secret'], '9.9.9.7')[1];
    same(['ok' => true], pgCall($e, 'POST', '/v1/auth/logout', ['refresh_token' => $a['refresh_token']])[1]);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $a['refresh_token']])[1]['error']);
    same(200, pgCall($e, 'POST', '/v1/auth/logout', ['refresh_token' => $a['refresh_token']])[0], 'tekrar çıkış 200');
    same(200, pgCall($e, 'POST', '/v1/auth/logout', ['refresh_token' => 'yok'])[0], 'bilinmeyen jeton 200');
    same(200, pgCall($e, 'GET', '/v1/me', null, $b['access_token'])[0], 'diğer oturum açık');
    same(401, pgCall($e, 'POST', '/v1/auth/logout', ['all' => true])[0], 'all için Bearer gerekir');
    same(200, pgCall($e, 'POST', '/v1/auth/logout', ['all' => true], $b['access_token'])[0]);
    same('token_revoked', pgCall($e, 'GET', '/v1/me', null, $b['access_token'])[1]['error']);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $b['refresh_token']])[1]['error']);
    same(400, pgCall($e, 'POST', '/v1/auth/logout', ['all' => 'evet'])[0]);
});

test('PG change-secret: kurallar, tüm oturumlar kapanır, yeni PIN çalışır', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $l = pgLogin($e, $u['login_id'], $u['secret'])[1];
    $at = $l['access_token'];
    same('invalid_secret', pgCall($e, 'POST', '/v1/auth/change-secret', ['old_secret' => $u['secret'], 'new_secret' => '12345'], $at)[1]['error']);
    same('weak_secret', pgCall($e, 'POST', '/v1/auth/change-secret', ['old_secret' => $u['secret'], 'new_secret' => '123456'], $at)[1]['error']);
    same('wrong_old_secret', pgCall($e, 'POST', '/v1/auth/change-secret', ['old_secret' => '000000', 'new_secret' => '583920'], $at)[1]['error']);
    same(400, pgCall($e, 'POST', '/v1/auth/change-secret', ['old_secret' => $u['secret']], $at)[0]);
    $new = $u['secret'] === '583920' ? '583921' : '583920';
    [$st, $b] = pgCall($e, 'POST', '/v1/auth/change-secret', ['old_secret' => $u['secret'], 'new_secret' => $new], $at);
    same(200, $st);
    same(['ok' => true, 'relogin' => true], $b);
    same('token_revoked', pgCall($e, 'GET', '/v1/me', null, $at)[1]['error']);
    same('invalid_refresh', pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $l['refresh_token']])[1]['error']);
    same(401, pgLogin($e, $u['login_id'], $u['secret'], '9.1.1.1')[0], 'eski PIN geçmez');
    same(200, pgLogin($e, $u['login_id'], $new, '9.1.1.2')[0], 'yeni PIN');
    $s = pgUser($e, 'destek');
    $sat = pgLogin($e, $s['login_id'], $s['secret'])[1]['access_token'];
    same('invalid_secret', pgCall($e, 'POST', '/v1/auth/change-secret', ['old_secret' => $s['secret'], 'new_secret' => 'kisa'], $sat)[1]['error'], 'personel en az 8');
    same(200, pgCall($e, 'POST', '/v1/auth/change-secret', ['old_secret' => $s['secret'], 'new_secret' => 'yeni-guclu-sifre'], $sat)[0]);
    same(1, (int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'secret_change' AND actor_uid = ?", [$s['id']]));
});

// =============================================================================== P0b: Google

test('PG Google: ilk girişte KVKK zorunlu, bireysel misafir açılır, sub ile yeniden bulunur', function () {
    $e = pgEnv();
    $sub = uniq('gsub');
    $tok = googleToken(['sub' => $sub, 'email' => 'kisi@example.com']);
    [$st, $b] = pgCall($e, 'POST', '/v1/auth/google', ['id_token' => $tok]);
    same(400, $st);
    same('kvkk_required', $b['error']);
    same(0, (int)$e->db->value("SELECT count(*) FROM auth_identities WHERE subject = ?", [$sub]), 'onaysız hesap açılmaz');
    [$st, $b] = pgCall($e, 'POST', '/v1/auth/google', ['id_token' => $tok, 'kvkk_accepted' => true, 'kvkk_version' => '2025-1', 'user_name' => "  Ali\u{0000}x Veli  "]);
    same(400, $st, 'NUL içeren gövde reddedilir');
    [$st, $b] = pgCall($e, 'POST', '/v1/auth/google', ['id_token' => $tok, 'kvkk_accepted' => true, 'kvkk_version' => '2025-1', 'user_name' => "  Ali   Veli \u{2028}"]);
    same(200, $st, json_encode($b));
    same(true, $b['created']);
    same('google', $b['me']['amr']);
    same('misafir', $b['me']['role']);
    same('bireysel', $b['me']['user']['account_kind']);
    same('Ali Veli', $b['me']['user']['user_name']);
    same('2025-1', $b['me']['user']['kvkk_version']);
    same(null, $b['me']['agency']);
    $uid = $b['me']['user']['id'];
    [$st, $b2] = pgCall($e, 'POST', '/v1/auth/google', ['id_token' => $tok]);
    same(200, $st);
    same(false, $b2['created']);
    same($uid, $b2['me']['user']['id'], 'aynı hesap');
    same(1, (int)$e->db->value('SELECT count(*) FROM users WHERE id = ?', [$uid]));
    same(1, (int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'user_create' AND target_id = ?", [$uid]));
});

test('PG Google: geçersiz jetonlar; personel e-postasına asla bağlanmaz; sosyal oturum personel yetkisi açmaz', function () {
    $e = pgEnv();
    $kv = ['kvkk_accepted' => true, 'kvkk_version' => 'v1'];
    foreach ([
        'aud' => googleToken(['aud' => 'baska.apps.googleusercontent.com']),
        'iss' => googleToken(['iss' => 'https://evil.example']),
        'exp' => googleToken(['exp' => PG_T0 - 1]),
        'email_verified' => googleToken(['email_verified' => false]),
        'sub yok' => googleToken(['sub' => null]),
        'bozuk' => 'a.b.c',
    ] as $why => $t) {
        same('invalid_google_token', pgCall($e, 'POST', '/v1/auth/google', ['id_token' => $t] + $kv)[1]['error'], $why);
    }
    global $OTHER_PRIV;
    same('invalid_google_token', pgCall($e, 'POST', '/v1/auth/google', ['id_token' => Jwt::signRs256(['sub' => 'x'], $OTHER_PRIV, ['kid' => 'gk1'])] + $kv)[1]['error'], 'yabancı imza');
    same(200, pgCall($e, 'POST', '/v1/auth/google', ['id_token' => googleToken(['aud' => 'test-web.apps.googleusercontent.com', 'sub' => uniq('g')])] + $kv)[0], 'ikinci istemci kimliği');
    $e2 = pgEnv(['google_client_ids' => []]);
    same('not_configured', pgCall($e2, 'POST', '/v1/auth/google', ['id_token' => googleToken()] + $kv)[1]['error']);
    // Personel hesabı aynı e-postayla: Google girişi YENİ bireysel hesap açar.
    $ag = pgAgency($e);
    $staff = pgUser($e, 'acente_admin', $ag, ['email' => 'yonetici@acente.example']);
    $b = pgCall($e, 'POST', '/v1/auth/google', ['id_token' => googleToken(['sub' => uniq('g'), 'email' => 'yonetici@acente.example'])] + $kv)[1];
    ok($b['me']['user']['id'] !== $staff['id'], 'personel hesabına bağlanmadı');
    same('misafir', $b['me']['role']);
    // Bir şekilde (taşıma hatası) personel hesabına bağlı Google kimliği: rol yine misafir, acente yok.
    $sub = uniq('g');
    $e->db->exec("INSERT INTO auth_identities (provider, subject, user_id, email_verified) VALUES ('google', ?, ?, true)", [$sub, $staff['id']]);
    $b = pgCall($e, 'POST', '/v1/auth/google', ['id_token' => googleToken(['sub' => $sub])])[1];
    same($staff['id'], $b['me']['user']['id']);
    same('misafir', $b['me']['role'], 'sosyal oturum => misafir');
    same(null, $b['me']['agency'], 'bireysel olmayan hesapta sosyal oturuma acente açılmaz');
    $b = pgCall($e, 'GET', '/v1/me', null, $b['access_token'])[1];
    same('misafir', $b['role']);
    // devre dışı bireysel hesap
    $e->db->exec('UPDATE users SET disabled = true WHERE id = ?', [$staff['id']]);
    same('invalid_credentials', pgCall($e, 'POST', '/v1/auth/google', ['id_token' => googleToken(['sub' => $sub])])[1]['error']);
});

test('PG Google yarışı: aynı Google hesabıyla 10 paralel ilk giriş -> tek kullanıcı', function () {
    $e = pgEnv();
    global $G_PUB;
    $sub = uniq('gpar');
    $tok = googleToken(['sub' => $sub]);
    $res = parallel(10, fn(int $i) => ['method' => 'POST', 'path' => '/v1/auth/google', 'body' => ['id_token' => $tok, 'kvkk_accepted' => true, 'kvkk_version' => 'v1'], 'ip' => '11.0.0.' . $i],
        pgCfg(), PG_T0, ['google_certs' => ['gk1' => $G_PUB]]);
    $ids = array_unique(array_map(fn($r) => $r['body']['me']['user']['id'] ?? ('HATA ' . json_encode($r)), $res));
    same(1, count($ids), 'hepsi aynı hesap: ' . json_encode(array_values($ids)));
    same(1, count(array_filter($res, fn($r) => ($r['body']['created'] ?? null) === true)), 'yalnız biri oluşturdu');
    same(1, (int)$e->db->value("SELECT count(*) FROM auth_identities WHERE subject = ?", [$sub]));
    same(0, (int)$e->db->value("SELECT count(*) FROM users u WHERE u.account_kind = 'bireysel' AND NOT EXISTS (SELECT 1 FROM auth_identities a WHERE a.user_id = u.id)"), 'yetim kullanıcı yok');
});

// =============================================================================== P0b: /me

test('PG PATCH /me: beyaz liste, bireysel ad, touch sunucu zamanı', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $at = pgLogin($e, $u['login_id'], $u['secret'])[1]['access_token'];
    same(400, pgCall($e, 'PATCH', '/v1/me', ['user_type' => 'super_admin'], $at)[0], 'bilinmeyen alan');
    same(400, pgCall($e, 'PATCH', '/v1/me', [], $at)[0]);
    same(403, pgCall($e, 'PATCH', '/v1/me', ['user_name' => 'X'], $at)[0], 'standart hesap adını değiştiremez');
    same(400, pgCall($e, 'PATCH', '/v1/me', ['location_consent' => 'evet'], $at)[0]);
    [$st, $b] = pgCall($e, 'PATCH', '/v1/me', ['location_consent' => true, 'touch' => true], $at);
    same(200, $st);
    same(true, $b['user']['location_consent']);
    same(gmdate('Y-m-d\TH:i:s\Z', PG_T0), $b['user']['last_active_at']);
    same('misafir', $e->db->value('SELECT user_type FROM users WHERE id = ?', [$u['id']]));
    $g = pgCall($e, 'POST', '/v1/auth/google', ['id_token' => googleToken(['sub' => uniq('g')]), 'kvkk_accepted' => true, 'kvkk_version' => 'v1'])[1];
    same('Yeni Ad', pgCall($e, 'PATCH', '/v1/me', ['user_name' => ' Yeni  Ad '], $g['access_token'])[1]['user']['user_name'], 'bireysel adını değiştirir');
});

test('PG /me/bootstrap: sefer/otel/oda, döviz, duyuru süzgeci, ayarlar, ezan', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $ag2 = pgAgency($e);
    $db = $e->db;
    $t1 = uniq('t');
    $t2 = uniq('t');
    $tx = uniq('t');
    foreach ([[$t1, $ag, 'mekke'], [$t2, $ag, 'medine'], [$tx, $ag2, 'mekke']] as [$id, $a, $loc]) {
        $db->exec('INSERT INTO trips (id, agency_id, name, location, start_date, end_date) VALUES (?, ?, ?, ?, ?, ?)', [$id, $a, "S $id", $loc, '2027-01-01T00:00:00Z', '2027-01-10T00:00:00Z']);
    }
    $h1 = uniq('h');
    $db->exec('INSERT INTO hotels (id, agency_id, trip_id, name, lat, lng) VALUES (?, ?, ?, ?, ?, ?)', [$h1, $ag, $t1, 'Otel', 21.4, 39.8]);
    $r1 = uniq('r');
    $db->exec('INSERT INTO rooms (id, agency_id, hotel_id, room_number, capacity) VALUES (?, ?, ?, ?, ?)', [$r1, $ag, $h1, '101', 4]);
    $u = pgUser($e, 'misafir', $ag, ['mekke_seferi_id' => $t1, 'mekke_otel_id' => $h1, 'mekke_oda_id' => $r1, 'medine_seferi_id' => $tx]);
    $other = pgUser($e, 'misafir', $ag);
    $db->exec("INSERT INTO currencies (agency_id, name, value, emoji) VALUES (?, 'USD', 42.35, 'x'), (?, 'EUR', 1, 'y')", [$ag, $ag2]);
    $n = static function (string $title, ?string $trip, ?string $target, string $agency, int $ago) use ($db) {
        $db->exec('INSERT INTO notifications (agency_id, trip_id, target_user_id, title, message, created_at) VALUES (?, ?, ?, ?, ?, ?)',
            [$agency, $trip, $target, $title, 'm', Db::ts(PG_T0 - $ago)]);
    };
    $n('genel', null, null, $ag, 30);
    $n('sefer1', $t1, null, $ag, 20);
    $n('sefer2', $t2, null, $ag, 10);
    $n('bana', null, $u['id'], $ag, 5);
    $n('baskasina', null, $other['id'], $ag, 4);
    $n('baska-acente', null, null, $ag2, 3);
    $db->exec("INSERT INTO platform_settings (id, data) VALUES ('app', '{\"min_build\": 7}'::jsonb) ON CONFLICT (id) DO UPDATE SET data = EXCLUDED.data");
    $day = (new \DateTimeImmutable('@' . PG_T0))->setTimezone(new \DateTimeZone('Asia/Riyadh'))->format('Y-m-d');
    $db->exec("INSERT INTO prayer_times (city, day, imsak, gunes, ogle, ikindi, aksam, yatsi) VALUES ('mekke', ?, '05:00', '06:20', '12:15', '15:30', '17:55', '19:25') ON CONFLICT DO NOTHING", [$day]);

    $at = pgLogin($e, $u['login_id'], $u['secret'])[1]['access_token'];
    [$st, $b] = pgCall($e, 'GET', '/v1/me/bootstrap', null, $at);
    same(200, $st, json_encode($b));
    same($t1, $b['mekke']['trip']['id']);
    same('2027-01-01T00:00:00Z', $b['mekke']['trip']['start_date']);
    same(21.4, $b['mekke']['hotel']['lat']);
    same('101', $b['mekke']['room']['room_number']);
    same(null, $b['medine']['trip'], 'başka acentenin seferi görünmez');
    same([['name' => 'USD', 'value' => 42.35]], array_map(fn($c) => ['name' => $c['name'], 'value' => $c['value']], $b['currencies']));
    same(['bana', 'sefer1', 'genel'], array_column($b['notifications'], 'title'), 'yeniden eskiye, süzgeçli');
    same(['min_build' => 7], $b['settings_app']);
    same('05:00', $b['prayer_times']['mekke']['imsak']);
    same($day, $b['prayer_times']['mekke']['day']);
    same(null, $b['prayer_times']['medine']);
    same(gmdate('Y-m-d\TH:i:s\Z', PG_T0), $b['server_time']);
    // acente admini acentenin tüm duyurularını görür
    $aa = pgUser($e, 'acente_admin', $ag);
    $b = pgCall($e, 'GET', '/v1/me/bootstrap', null, pgLogin($e, $aa['login_id'], $aa['secret'])[1]['access_token'])[1];
    same(['baskasina', 'bana', 'sefer2', 'sefer1', 'genel'], array_column($b['notifications'], 'title'));
    // rehber: atandığı seferin duyuruları
    $rh = pgUser($e, 'rehber', $ag);
    $db->exec('INSERT INTO trip_managers (id, trip_id, user_id, agency_id) VALUES (?, ?, ?, ?)', [$t2 . '_' . $rh['id'], $t2, $rh['id'], $ag]);
    $b = pgCall($e, 'GET', '/v1/me/bootstrap', null, pgLogin($e, $rh['login_id'], $rh['secret'])[1]['access_token'])[1];
    same(['sefer2', 'genel'], array_column($b['notifications'], 'title'));
    same([$t2], $b['me']['trip_manager_of']);
    // acentesiz (genel yönetici): boş listeler
    $y = pgUser($e, 'yonetici');
    $b = pgCall($e, 'GET', '/v1/me/bootstrap', null, pgLogin($e, $y['login_id'], $y['secret'])[1]['access_token'])[1];
    same([], $b['currencies']);
    same([], $b['notifications']);
    same(['trip' => null, 'hotel' => null, 'room' => null], $b['mekke']);
});

// =============================================================================== Policy, Audit, bakım

test('Policy: sameAgency/myAgency/tripOf/rehberSeesUser/paid', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $ag2 = pgAgency($e);
    $pol = new Policy($e->db);
    $ctx = fn(string $type, ?string $a, string $amr = 'pin', array $x = []) => Ctx::fromUser(['id' => $x['id'] ?? uniq('c'), 'user_type' => $type, 'agency_id' => $a, 'account_kind' => $x['kind'] ?? 'standart'], $amr, false);
    ok(Policy::sameAgency($ctx('yonetici', null), $ag2), 'global her acente');
    ok(Policy::sameAgency($ctx('acente_admin', $ag), $ag) && !Policy::sameAgency($ctx('acente_admin', $ag), $ag2), 'acente admini kendi');
    ok(!Policy::sameAgency($ctx('misafir', $ag), $ag), 'misafir yazamaz');
    ok(Policy::myAgency($ctx('misafir', $ag), $ag) && !Policy::myAgency($ctx('yonetici', null), $ag), 'okuma: kendi acentesi');
    ok(!Policy::myAgency($ctx('misafir', $ag, 'google'), $ag), 'sosyal + standart hesap: acente yok');
    ok(Policy::myAgency($ctx('misafir', $ag, 'google', ['kind' => 'bireysel']), $ag), 'sosyal + bireysel: onaylı acente');
    $t = uniq('t');
    $e->db->exec('INSERT INTO trips (id, agency_id, name, location) VALUES (?, ?, ?, ?)', [$t, $ag, 'x', 'mekke']);
    $rh = pgUser($e, 'rehber', $ag);
    $rc = Ctx::fromUser(['id' => $rh['id'], 'user_type' => 'rehber', 'agency_id' => $ag], 'password', false);
    ok(!$pol->tripOf($rc, $t), 'atama yok');
    $e->db->exec('INSERT INTO trip_managers (id, trip_id, user_id, agency_id) VALUES (?, ?, ?, ?)', [$t . '_' . $rh['id'], $t, $rh['id'], $ag]);
    ok($pol->tripOf($rc, $t), 'atama var');
    ok($pol->rehberSeesUser($rc, ['mekke_seferi_id' => $t, 'agency_id' => $ag]), 'sefer bazlı hacı');
    ok($pol->rehberSeesUser($rc, ['rehber_uid' => $rh['id'], 'agency_id' => $ag]), 'kişi bazlı');
    ok(!$pol->rehberSeesUser($rc, ['rehber_uid' => $rh['id'], 'agency_id' => $ag2]), 'başka acente');
    ok($pol->rehberTripDoc($rc, ['agency_id' => $ag, 'trip_id' => $t]) && !$pol->rehberTripDoc($rc, ['agency_id' => $ag, 'trip_id' => null]), 'rehberTripDoc');
    $b = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel', 'login_id' => null]);
    $bc = Ctx::fromUser(['id' => $b['id'], 'user_type' => 'misafir', 'agency_id' => null, 'account_kind' => 'bireysel'], 'google', false);
    ok(!$pol->paid($bc, ['aile'], PG_T0), 'hak yok');
    $e->db->exec("INSERT INTO entitlements (user_id, paket, status, paid_until, source) VALUES (?, 'aile', 'active', ?, 'demo')", [$b['id'], Db::ts(PG_T0 + 10)]);
    ok($pol->paid($bc, ['aile', 'full'], PG_T0) && !$pol->paid($bc, ['umre'], PG_T0) && !$pol->paid($bc, ['aile'], PG_T0 + 10), 'paket ve süre');
    $threw = false;
    try {
        Policy::requireRole($ctx('misafir', $ag), 'super_admin', 'yonetici');
    } catch (ApiException $x) {
        $threw = $x->status === 403;
    }
    ok($threw, 'requireRole 403');
});

test('PgAudit: start/finish; tetikleyici değişiklik ve silmeyi engeller', function () {
    $db = $GLOBALS['PGDB'];
    $c = new Clock();
    $c->set(PG_T0);
    $a = new PgAudit($db, $c);
    $id = $a->start(['uid' => 'x', 'name' => 'Ad', 'role' => 'super_admin'], 'site_publish', 'site', 'repo', '', ['not' => 'n']);
    $a->finish($id, ['status' => 'ok', 'details' => ['http' => 204]]);
    $r = $db->one('SELECT status, details::text AS d, finished_at FROM audit_logs WHERE id = ?', [(int)$id]);
    same('ok', $r['status']);
    same('{"http": 204}', $r['d']);
    ok($r['finished_at'] !== null);
    $threw = 0;
    foreach (["UPDATE audit_logs SET status = 'failed' WHERE id = $id", "DELETE FROM audit_logs WHERE id = $id"] as $sql) {
        try {
            $db->exec($sql);
        } catch (\PDOException $e) {
            $threw++;
        }
    }
    same(2, $threw, 'bitmiş kayıt değişmez, silinmez');
});

test('Maintenance: süresi dolanlar silinir, geçerliler kalır; min_gap', function () {
    $e = pgEnv();
    $db = $e->db;
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    $rt = $e->api->services()->refreshTokens();
    $live = $rt->issue($u['id'], 'pin', PG_T0);
    $db->exec("INSERT INTO auth_refresh_tokens (user_id, family_id, token_hash, expires_at) VALUES (?, 'f', ?, ?)", [$u['id'], hash('sha256', 'eski'), Db::ts(PG_T0 - 1)]);
    $db->exec("INSERT INTO auth_attempts (key, n, expires_at) VALUES (?, 1, ?), (?, 1, ?)", [str_repeat('a', 40), Db::ts(PG_T0 - 1), str_repeat('b', 40), Db::ts(PG_T0 + 100)]);
    $db->exec('INSERT INTO rate_limit_hits (key, at) VALUES (?, ?), (?, ?)', [str_repeat('c', 64), Db::ts(PG_T0 - 3 * 86400), str_repeat('d', 64), Db::ts(PG_T0)]);
    $db->execScript("DELETE FROM system_kv WHERE key = 'maintenance.last'");
    $r = Maintenance::run($db, $e->clock, 600);
    ok($r !== null && $r['auth_refresh_tokens'] >= 1 && $r['auth_attempts'] >= 1 && $r['rate_limit_hits'] >= 1, json_encode($r));
    same(1, (int)$db->value('SELECT count(*) FROM auth_refresh_tokens WHERE id = ?', [$live['id']]), 'geçerli jeton kalır');
    same(1, (int)$db->value('SELECT count(*) FROM auth_attempts WHERE key = ?', [str_repeat('b', 40)]));
    same(1, (int)$db->value('SELECT count(*) FROM rate_limit_hits WHERE key = ?', [str_repeat('d', 64)]));
    same(null, Maintenance::run($db, $e->clock, 600), 'min_gap içinde atlanır');
    $e->clock->advance(601);
    ok(Maintenance::run($db, $e->clock, 600) !== null, 'süre geçince yine çalışır');
});

test('PG mod: Firebase\'siz kurulum; köprü açıkken firebase_token; config DB/JWT eksikse açık hata', function () {
    $e = pgEnv();
    $threw = false;
    try {
        new Api(\UmreApi\Config::withDefaults(pgCfg()), null, null, null, null, new PgRateLimiter($e->db, $e->clock), $e->clock);
    } catch (\RuntimeException $x) {
        $threw = str_contains($x->getMessage(), 'db_dsn');
    }
    ok($threw, 'pg modunda DB zorunlu');
    $api = PgKit::api(pgCfg(['jwt_keys' => []]), $e->clock, $e->db);
    $ag = pgAgency($e);
    $u = pgUser($e, 'misafir', $ag);
    [$st, $b] = PgKit::call($api, 'POST', '/v1/auth/login', ['login_id' => $u['login_id'], 'secret' => $u['secret']]);
    same(503, $st);
    same('not_configured', $b['error']);
    same(0, (int)$e->db->value('SELECT count(*) FROM auth_refresh_tokens WHERE user_id = ?', [$u['id']]), 'anahtar yokken yenileme jetonu yazılmaz');
    global $SA_PRIV;
    $sa = new \UmreApi\ServiceAccount('svc@' . PROJECT . '.iam.gserviceaccount.com', $SA_PRIV, PROJECT);
    $api = new Api(\UmreApi\Config::withDefaults(pgCfg(['pg_bridge_firebase' => true])), null, null, null, new \UmreApi\CustomTokenMinter($sa, $e->clock),
        new PgRateLimiter($e->db, $e->clock), $e->clock, null, null, null, null, $e->db);
    [$st, $b] = PgKit::call($api, 'POST', '/v1/auth/login', ['login_id' => $u['login_id'], 'secret' => $u['secret']], null, '9.2.2.2');
    same(200, $st);
    same($u['id'], Jwt::parse($b['firebase_token'])['claims']['uid'], 'geçiş köprüsü: Firebase custom token');
});

test('PgAccounts: ensureLoginId çakışmada yeniden dener, var olanı korur; isTc', function () {
    $e = pgEnv();
    $ag = pgAgency($e);
    $taken = newLoginId();
    pgUser($e, 'misafir', $ag, ['login_id' => $taken]);
    $free = newLoginId();
    $seq = [$taken, $taken, $free];
    $e->api->services()->idGen = function () use (&$seq) {
        return array_shift($seq);
    };
    $u = pgUser($e, 'misafir', $ag, ['login_id' => null]);
    $acc = new PgAccounts($e->db, $e->clock, PEPPER, pgCfg(), null, $e->api->services()->idGen);
    same($free, $e->db->tx(fn() => $acc->ensureLoginId($u['id'])), 'işlem içinde de çakışmayı atlar');
    same($free, $acc->ensureLoginId($u['id']), 'var olan korunur');
    ok(PgAccounts::isTc('10000000146') && !PgAccounts::isTc('10000000147') && !PgAccounts::isTc('01234567890'), 'TC denetimi');
});

test('PG /v1/rt/poll: since=0 yalnız imleç; yetkiye göre süzme; sıra ve next', function () {
    $e = pgEnv();
    $db = $e->db;
    $ag = pgAgency($e);
    $ag2 = pgAgency($e);
    $t1 = uniq('t');
    $t2 = uniq('t');
    foreach ([$t1, $t2] as $t) {
        $db->exec('INSERT INTO trips (id, agency_id, name, location) VALUES (?, ?, ?, ?)', [$t, $ag, 'x', 'mekke']);
    }
    $u = pgUser($e, 'misafir', $ag, ['mekke_seferi_id' => $t1]);
    $at = pgLogin($e, $u['login_id'], $u['secret'])[1]['access_token'];
    $k = "agency:$ag,agency:$ag2,trip:$t1,trip:$t2,user:{$u['id']},user:baskasi,bilinmeyen:x,bozuk";
    $q = fn(string $since) => $e->api->handle(new Request('GET', '/v1/rt/poll', ['authorization' => 'Bearer ' . $at], '', '9.9.9.9', true, [], [], ['k' => $k, 'since' => $since]));
    $start = $q('0');
    same([], $start->body['events'], 'since=0: geçmiş yok');
    $cur = $start->body['next'];
    ok(is_int($cur) && $cur >= 1, 'imleç en az 1');
    same($cur, $q('')->body['next'] ?? null, 'since yok = since=0');
    $pub = fn(string $ch, string $tur) => \UmreApi\Modules\Realtime\RtEvents::publish($db, $ch, $tur, 'r1');
    $s1 = $pub("agency:$ag", 'notification.created');
    $pub("agency:$ag2", 'gizli');
    $s3 = $pub("trip:$t1", 'event.updated');
    $pub("trip:$t2", 'gizli');
    $s5 = $pub("user:{$u['id']}", 'me.changed');
    $pub('user:baskasi', 'gizli');
    $r = $q((string)$cur);
    same(200, $r->status);
    same([$s1, $s3, $s5], array_column($r->body['events'], 'seq'), 'yalnız yetkili kanallar, sırayla');
    same(['seq' => $s1, 'k' => "agency:$ag", 'tur' => 'notification.created', 'ref_id' => 'r1'], $r->body['events'][0]);
    same($s5, $r->body['next']);
    same(['events' => [], 'next' => $s5], $q((string)$s5)->body, 'yeni olay yok: imleç aynı');
    same(400, $q('abc')->status);
    same(401, pgCall($e, 'GET', '/v1/rt/poll')[0]);
    // acente admini her seferi, global her acenteyi görür
    $aa = pgUser($e, 'acente_admin', $ag);
    $aat = pgLogin($e, $aa['login_id'], $aa['secret'])[1]['access_token'];
    $r = $e->api->handle(new Request('GET', '/v1/rt/poll', ['authorization' => 'Bearer ' . $aat], '', '9.9.9.9', true, [], [], ['k' => "trip:$t2,agency:$ag2", 'since' => (string)$cur]));
    same(['gizli'], array_column($r->body['events'], 'tur'), 'acente admini: kendi acentesinin tüm seferleri, başka acente yok');
});

test('PG modül kaydı: boot.php servis/kanal kaydeder, tekrar ve geçersiz ad reddedilir', function () {
    $e = pgEnv();
    $s = $e->api->services();
    ok($s->rtCan(Ctx::fromUser(['id' => 'x1', 'user_type' => 'misafir', 'agency_id' => 'a1'], 'pin', false, PG_T0, 's'), 'user:x1'), 'Realtime/boot.php kanalları');
    $n = 0;
    $s->register('ornek.sayac', function () use (&$n) {
        $n++;
        return new \ArrayObject();
    });
    ok($s->has('ornek.sayac'));
    ok($s->get('ornek.sayac') === $s->get('ornek.sayac'), 'tek örnek');
    same(1, $n);
    foreach (['ornek.sayac', 'Bad', 'noktasiz', '.x'] as $bad) {
        $thrown = false;
        try {
            $s->register($bad, fn() => 1);
        } catch (\LogicException) {
            $thrown = true;
        }
        ok($thrown, "reddedildi: $bad");
    }
    $thrown = false;
    try {
        $s->get('yok.servis');
    } catch (\LogicException) {
        $thrown = true;
    }
    ok($thrown, 'kayıtsız servis');
});
