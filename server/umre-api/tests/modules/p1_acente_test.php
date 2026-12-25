<?php
declare(strict_types=1);

// P1 acente çekirdeği: kullanıcı yönetimi, acenteler, katılım, seferler, oteller, odalar, sefer yöneticileri,
// rehber atamaları, ilk şifreler. firestore.rules `users/{uid}` ve acente koleksiyonları için rol × işlem matrisi.

namespace UmreApi\Tests;

use UmreApi\Request;

/** Sorgu dizeli çağrı. @return array{0:int,1:array<string,mixed>,2:array<string,string>} */
function p1q(PgEnv $e, string $method, string $path, array $query, ?string $token, ?array $body = null): array
{
    $h = in_array($method, ['POST', 'PATCH', 'PUT'], true) ? ['content-type' => 'application/json'] : [];
    if ($token !== null) {
        $h['authorization'] = 'Bearer ' . $token;
    }
    $r = $e->api->handle(new Request($method, $path, $h, $body === null ? '' : json_encode($body), '9.9.9.9', true, [], [], $query));
    return [$r->status, $r->body, $r->headers];
}

/** Doğrudan erişim jetonu (amr: password|pin|google). */
function p1tok(PgEnv $e, string $uid, string $amr = 'password'): string
{
    $s = $e->api->services();
    return $s->tokens()->issue($uid, $amr, $s->authState()->gen($uid), 'sid-' . $uid, $e->clock->now());
}

/** Senaryo: iki acente, her rolden kişi, sefer/otel/oda. */
final class P1World
{
    public PgEnv $e;
    public string $A;
    public string $B;
    /** @var array<string,string> ad => uid */
    public array $u = [];
    /** @var array<string,string> ad => jeton */
    public array $t = [];
    public string $tripA;
    public string $tripA2;
    public string $tripB;
    public string $hotelA;
    public string $hotelA2;
    public string $roomA;
    public string $roomA2;
}

function p1World(array $cfg = []): P1World
{
    $w = new P1World();
    $e = $w->e = pgEnv($cfg + ['root_uid' => 'p1_root_' . bin2hex(random_bytes(3))]);
    $w->A = pgAgency($e);
    $w->B = pgAgency($e);
    $root = $e->api->services()->cfg['root_uid'];
    $mk = function (string $name, string $type, ?string $ag, array $extra = []) use ($w, $e) {
        $u = pgUser($e, $type, $ag, $extra + ['user_tc' => newTc()]);
        $w->u[$name] = $u['id'];
        $amr = ($extra['account_kind'] ?? '') === 'bireysel' ? 'google' : ($type === 'misafir' ? 'pin' : 'password');
        $w->t[$name] = p1tok($e, $u['id'], $amr);
        return $u;
    };
    $mk('root', 'super_admin', null, ['id' => $root]);
    $mk('super', 'super_admin', null);
    $mk('yon', 'yonetici', null);
    $mk('destek', 'destek', null);
    $mk('muh', 'muhasebe', null);
    $mk('aaA', 'acente_admin', $w->A);
    $mk('aaA2', 'acente_admin', $w->A);
    $mk('aaB', 'acente_admin', $w->B);
    $mk('rehA', 'rehber', $w->A);
    $mk('rehA2', 'rehber', $w->A);
    $mk('rehB', 'rehber', $w->B);
    $mk('misA', 'misafir', $w->A);
    $mk('misA2', 'misafir', $w->A);
    $mk('misB', 'misafir', $w->B);
    $mk('bir', 'misafir', null, ['account_kind' => 'bireysel', 'auth_provider' => 'google', 'login_id' => null]);
    $mk('birA', 'misafir', $w->A, ['account_kind' => 'bireysel', 'auth_provider' => 'google', 'login_id' => null]);
    // Acentenin açtığı hacı Google oturumuyla gelirse: rol misafir, acente YOK.
    $w->t['misA_google'] = p1tok($e, $w->u['misA'], 'google');

    $db = $e->db;
    $w->tripA = (string)$db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Mekke A', 'mekke') RETURNING id", [$w->A]);
    $w->tripA2 = (string)$db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Medine A', 'medine') RETURNING id", [$w->A]);
    $w->tripB = (string)$db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Mekke B', 'mekke') RETURNING id", [$w->B]);
    $w->hotelA = (string)$db->value("INSERT INTO hotels (agency_id, trip_id, name) VALUES (?, ?, 'Otel A') RETURNING id", [$w->A, $w->tripA]);
    $w->hotelA2 = (string)$db->value("INSERT INTO hotels (agency_id, trip_id, name) VALUES (?, ?, 'Otel A2') RETURNING id", [$w->A, $w->tripA2]);
    $w->roomA = (string)$db->value("INSERT INTO rooms (agency_id, hotel_id, room_number) VALUES (?, ?, '101') RETURNING id", [$w->A, $w->hotelA]);
    $w->roomA2 = (string)$db->value("INSERT INTO rooms (agency_id, hotel_id, room_number) VALUES (?, ?, '201') RETURNING id", [$w->A, $w->hotelA2]);
    // rehA: tripA'ya atanmış; misA tripA'da; misA2 kişi bazlı rehA2'ye bağlı.
    $db->exec('INSERT INTO trip_managers (id, trip_id, user_id, agency_id) VALUES (?, ?, ?, ?)', [$w->tripA . '_' . $w->u['rehA'], $w->tripA, $w->u['rehA'], $w->A]);
    $db->exec('UPDATE users SET mekke_seferi_id = ?, mekke_otel_id = ?, mekke_oda_id = ? WHERE id = ?', [$w->tripA, $w->hotelA, $w->roomA, $w->u['misA']]);
    $db->exec('UPDATE users SET rehber_uid = ? WHERE id = ?', [$w->u['rehA2'], $w->u['misA2']]);
    $db->exec('INSERT INTO guide_assignments (rehber_id, haci_id) VALUES (?, ?)', [$w->u['rehA2'], $w->u['misA2']]);
    return $w;
}

function p1(P1World $w, string $who, string $method, string $path, ?array $body = null, array $query = []): array
{
    return p1q($w->e, $method, $path, $query, $w->t[$who] ?? null, $body);
}

return static function (): void {
    test('P1 users GET: rol × hedef görünürlüğü (firestore.rules users get) ve alan süzgeci', function () {
        $w = p1World();
        // [okuyan, hedef, beklenen: full|limited|404]
        $m = [
            ['misA', 'misA', 'full'], ['misA', 'misA2', 404], ['misA', 'aaA', 'limited'], ['misA', 'rehA', 'limited'],
            ['misA', 'misB', 404], ['misA', 'aaB', 404], ['misA', 'yon', 404], ['misA', 'super', 404],
            ['aaA', 'misA', 'full'], ['aaA', 'rehA', 'full'], ['aaA', 'aaA2', 'full'], ['aaA', 'misB', 404], ['aaA', 'yon', 404], ['aaA', 'bir', 404],
            ['aaA', 'birA', 'full'],
            ['yon', 'misB', 'full'], ['yon', 'super', 'full'], ['super', 'misA', 'full'],
            ['destek', 'misA', 'full'], ['muh', 'aaB', 'full'],
            ['rehA', 'misA', 'full'], ['rehA', 'misA2', 404], ['rehA2', 'misA2', 'full'], ['rehA', 'misB', 404], ['rehA', 'aaA', 'limited'],
            ['rehB', 'misA', 404],
            ['bir', 'aaA', 404], ['bir', 'misA', 404], ['bir', 'bir', 'full'],
            ['birA', 'aaA', 'limited'], ['birA', 'misA', 404],
            ['misA_google', 'aaA', 404], ['misA_google', 'misA', 'full'],
        ];
        foreach ($m as [$who, $target, $exp]) {
            [$st, $b] = p1($w, $who, 'GET', '/v1/users/' . $w->u[$target]);
            if ($exp === 404) {
                same(404, $st, "$who -> $target gizli");
                continue;
            }
            same(200, $st, "$who -> $target: " . json_encode($b));
            if ($exp === 'limited') {
                ok(($b['user']['limited'] ?? false) === true && !array_key_exists('user_tc', $b['user']) && !array_key_exists('login_id', $b['user']),
                    "$who -> $target: personel kaydı alan süzgeçli");
                ok(isset($b['user']['user_tel']) || array_key_exists('user_tel', $b['user']), 'telefon var');
            } else {
                ok(array_key_exists('user_tc', $b['user']) && !isset($b['user']['limited']), "$who -> $target tam kayıt");
            }
        }
        same(404, p1($w, 'aaA', 'GET', '/v1/users/yok_boyle')[0]);
        same(401, p1q($w->e, 'GET', '/v1/users/' . $w->u['misA'], [], null)[0], 'girişsiz');
    });

    test('P1 users liste: yetki WHERE içinde (misafir yok, acente admini kendi, rehber atandığı)', function () {
        $w = p1World();
        $ids = fn(array $b) => array_column($b['items'], 'id');
        foreach (['misA', 'bir', 'birA', 'misA_google'] as $who) {
            same(403, p1($w, $who, 'GET', '/v1/users')[0], "$who listeleyemez");
        }
        [$st, $b] = p1($w, 'aaA', 'GET', '/v1/users');
        same(200, $st);
        ok(in_array($w->u['misA'], $ids($b), true) && !in_array($w->u['misB'], $ids($b), true) && !in_array($w->u['yon'], $ids($b), true), 'yalnız kendi acentesi');
        same(403, p1($w, 'aaA', 'GET', '/v1/users', null, ['agency_id' => $w->B])[0], 'başka acente filtresi');
        [, $b] = p1($w, 'rehA', 'GET', '/v1/users');
        same([$w->u['misA']], $ids($b), 'rehber yalnız sefer bazlı atandığı hacı');
        [, $b] = p1($w, 'rehA2', 'GET', '/v1/users');
        same([$w->u['misA2']], $ids($b), 'rehber yalnız kişi bazlı atandığı hacı');
        [, $b] = p1($w, 'destek', 'GET', '/v1/users', null, ['agency_id' => $w->B, 'type' => 'misafir']);
        same([$w->u['misB']], $ids($b), 'destek filtreli');
        [, $b] = p1($w, 'yon', 'GET', '/v1/users', null, ['trip_id' => $w->tripA]);
        same([$w->u['misA']], $ids($b), 'sefere göre');
        $tc = $w->e->db->value('SELECT user_tc FROM users WHERE id = ?', [$w->u['misA']]);
        [, $b] = p1($w, 'aaA', 'GET', '/v1/users', null, ['tc' => $tc]);
        same([$w->u['misA']], $ids($b), 'TC ile arama');
        [, $b] = p1($w, 'aaB', 'GET', '/v1/users', null, ['tc' => $tc]);
        same([], $ids($b), 'başka acente TC araması boş');
        same(400, p1($w, 'yon', 'GET', '/v1/users', null, ['type' => 'hacker'])[0]);
    });

    test('P1 /admin/accounts: oluşturan × tür matrisi; uid denetimden önce; PIN/şifre çalışır; ilk şifre şifreli', function () {
        $w = p1World();
        $types = ['super_admin', 'yonetici', 'acente_admin', 'rehber', 'misafir', 'destek', 'muhasebe'];
        $allow = [
            'super' => $types,
            'root' => $types,
            'yon' => ['acente_admin', 'rehber', 'misafir'],
            'aaA' => ['rehber', 'misafir'],
            'rehA' => [], 'misA' => [], 'destek' => [], 'muh' => [], 'bir' => [],
        ];
        foreach ($allow as $who => $ok) {
            foreach ($types as $t) {
                [$st, $b] = p1($w, $who, 'POST', '/v1/admin/accounts', ['user_type' => $t, 'agency_id' => $w->A, 'user_name' => "$who $t"]);
                same(in_array($t, $ok, true) ? 200 : 403, $st, "$who açar $t: " . json_encode($b));
            }
        }
        same(403, p1($w, 'aaA', 'POST', '/v1/admin/accounts', ['user_type' => 'misafir', 'agency_id' => $w->B])[0], 'başka acenteye açamaz');
        same(400, p1($w, 'yon', 'POST', '/v1/admin/accounts', ['user_type' => 'misafir'])[0], 'acentesiz misafir');
        same(400, p1($w, 'super', 'POST', '/v1/admin/accounts', ['user_type' => 'esnaf', 'agency_id' => $w->A])[0], 'esnaf burada açılmaz');
        same(400, p1($w, 'super', 'POST', '/v1/admin/accounts', ['user_type' => 'misafir', 'agency_id' => 'yok_acente'])[0]);
        same(400, p1($w, 'aaA', 'POST', '/v1/admin/accounts', ['user_type' => 'misafir', 'agency_id' => $w->A, 'login_id' => '1234567'])[0], 'bilinmeyen alan');

        $tc = newTc();
        [$st, $b] = p1($w, 'aaA', 'POST', '/v1/admin/accounts', ['user_type' => 'misafir', 'agency_id' => $w->A, 'user_name' => 'Hacı Bir',
            'user_tel' => '0555', 'user_tc' => $tc, 'cinsiyet' => 'Kadın', 'dogum_tarihi' => '08.04.1983', 'rehber_uid' => $w->u['rehA2']]);
        same(200, $st, json_encode($b));
        ok(preg_match('/^[0-9]{6}$/', $b['secret']) === 1, 'misafire PIN');
        same('08.04.1983', $b['user']['dogum_tarihi']);
        same($w->u['rehA2'], $b['user']['rehber_uid']);
        same(1, (int)$w->e->db->value('SELECT count(*) FROM guide_assignments WHERE rehber_id = ? AND haci_id = ?', [$w->u['rehA2'], $b['uid']]), 'rehber aynası');
        same(200, pgLogin($w->e, $b['login_id'], $b['secret'])[0], 'verilen PIN ile giriş');
        $a = $w->e->db->one("SELECT * FROM audit_logs WHERE action = 'user_create' AND target_id = ?", [$b['uid']]);
        ok($a !== null && $a['status'] === 'ok' && !str_contains((string)$a['details'], $b['secret']), 'denetim: hedef uid, gizli bilgi yok');
        $enc = (string)$w->e->db->value('SELECT sifre_enc FROM ilk_sifreler WHERE user_id = ?', [$b['uid']]);
        ok($enc !== '' && !str_contains($enc, $b['secret']), 'ilk şifre şifreli saklanır');
        [$st, $il] = p1($w, 'aaA', 'GET', '/v1/ilk-sifreler/' . $b['uid']);
        same(200, $st);
        same($b['secret'], $il['sifre'], 'acente admini çözülmüş ilk şifreyi görür');
        same(404, p1($w, 'aaB', 'GET', '/v1/ilk-sifreler/' . $b['uid'])[0], 'başka acente görmez');
        same(404, p1($w, 'rehA', 'GET', '/v1/ilk-sifreler/' . $b['uid'])[0], 'rehber görmez');
        [, $list] = p1($w, 'aaA', 'GET', '/v1/ilk-sifreler');
        ok(in_array($b['uid'], array_column($list['items'], 'user_id'), true));
        ok(!in_array('acente_admin', array_column($list['items'], 'user_type'), true), 'acente admini başka yetkilinin şifresini görmez');
        [, $list] = p1($w, 'yon', 'GET', '/v1/ilk-sifreler');
        ok(in_array('acente_admin', array_column($list['items'], 'user_type'), true), 'genel admin hepsini görür');
        same(403, p1($w, 'misA', 'GET', '/v1/ilk-sifreler')[0]);
        $w->e->clock->advance(31 * 86400);
        same(404, p1q($w->e, 'GET', '/v1/ilk-sifreler/' . $b['uid'], [], p1tok($w->e, $w->u['aaA']))[0], '30 gün sonra yok');

        [$st, $b2] = p1q($w->e, 'POST', '/v1/admin/accounts', [], p1tok($w->e, $w->u['aaA']), ['user_type' => 'misafir', 'agency_id' => $w->A, 'user_tc' => $tc]);
        same(409, $st, 'aynı TC: ' . json_encode($b2));
        same('tc_exists', $b2['error']);
        same('failed', $w->e->db->value("SELECT status FROM audit_logs WHERE action = 'user_create' ORDER BY id DESC LIMIT 1"), 'başarısız denetim');
        [$st, $b3] = p1q($w->e, 'POST', '/v1/admin/accounts', [], p1tok($w->e, $w->u['super']), ['user_type' => 'yonetici']);
        same(200, $st);
        ok(strlen($b3['secret']) === 10, 'personele 10 karakter şifre');
        same(null, $b3['user']['agency_id']);
    });

    test('P1 /admin/accounts: yakın zamanlı giriş şartı ve hız sınırı', function () {
        $w = p1World(['create_limit' => 2]);
        $w->e->clock->advance(43201);
        [$st, $b] = p1q($w->e, 'POST', '/v1/admin/accounts', [], $w->t['aaA'], ['user_type' => 'misafir', 'agency_id' => $w->A]);
        // erişim jetonu 15 dk: süresi dolmuş jetonla 401 (token_expired); taze jeton + eski auth_time => reauth_required
        same(401, $st);
        $s = $w->e->api->services();
        $old = $s->tokens()->issue($w->u['aaA'], 'password', $s->authState()->gen($w->u['aaA']), 'x', PG_T0);
        same('reauth_required', p1q($w->e, 'POST', '/v1/admin/accounts', [], $old, ['user_type' => 'misafir', 'agency_id' => $w->A])[1]['error']);
        $fresh = $s->tokens()->issue($w->u['aaA'], 'password', $s->authState()->gen($w->u['aaA']), 'x', $w->e->clock->now());
        same(200, p1q($w->e, 'POST', '/v1/admin/accounts', [], $fresh, ['user_type' => 'misafir', 'agency_id' => $w->A])[0]);
        same(200, p1q($w->e, 'POST', '/v1/admin/accounts', [], $fresh, ['user_type' => 'misafir', 'agency_id' => $w->A])[0]);
        same(429, p1q($w->e, 'POST', '/v1/admin/accounts', [], $fresh, ['user_type' => 'misafir', 'agency_id' => $w->A])[0]);
    });

    test('P1 reset-secret: yetki, eski gizli bilgi ve oturumlar düşer, kök korunur', function () {
        $w = p1World();
        $e = $w->e;
        $m = pgUser($e, 'misafir', $w->A);
        [, $sess] = pgLogin($e, $m['login_id'], $m['secret']);
        [$st, $b] = p1($w, 'aaA', 'POST', '/v1/admin/reset-secret', ['uid' => $m['id']]);
        same(200, $st, json_encode($b));
        same($m['login_id'], $b['login_id']);
        same(401, pgLogin($e, $m['login_id'], $m['secret'])[0], 'eski PIN geçmez');
        same(200, pgLogin($e, $m['login_id'], $b['secret'])[0], 'yeni PIN');
        same(401, pgCall($e, 'POST', '/v1/auth/refresh', ['refresh_token' => $sess['refresh_token']])[0], 'eski oturum kapandı');
        same(401, pgCall($e, 'GET', '/v1/me', null, $sess['access_token'])[0], 'eski erişim jetonu geçersiz');
        $exp = [
            ['aaB', 'misA', 403], ['aaA', 'aaA2', 403], ['aaA', 'aaA', 403], ['rehA', 'misA', 403], ['destek', 'misA', 403],
            ['yon', 'super', 403], ['super', 'root', 403], ['aaA', 'birA', 403], ['aaA', 'rehA', 200], ['misA', 'misA2', 403],
            ['root', 'super', 200], ['yon', 'aaA', 200], // son: yenilenen kişinin jetonu düşer
        ];
        foreach ($exp as [$who, $target, $code]) {
            same($code, p1($w, $who, 'POST', '/v1/admin/reset-secret', ['uid' => $w->u[$target]])[0], "$who yeniler $target");
        }
        same(403, p1q($e, 'POST', '/v1/admin/reset-secret', [], p1tok($e, $w->u['aaA2']), ['uid' => 'yok_kisi'])[0], 'yok = yetkisiz (varlık sızmaz)');
        ok($e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'secret_reset' AND target_id = ? AND status = 'ok'", [$m['id']]) == 1);
    });

    test('P1 users PATCH: kendi alanları, yönetici dalı (rol/acente/hesap türü), kök koruması', function () {
        $w = p1World();
        $cases = [
            ['misA', 'misA', ['user_name' => 'X'], 403],
            ['misA', 'misA', ['last_active_at' => true], 200],
            ['misA', 'misA', ['user_type' => 'acente_admin'], 403],
            ['misA', 'misA', ['agency_id' => $w->B], 403],
            ['misA', 'misA2', ['user_name' => 'X'], 404],
            ['bir', 'bir', ['user_name' => 'Kendi Adım', 'location_consent' => true], 200],
            ['bir', 'bir', ['agency_id' => $w->A], 403],
            ['bir', 'bir', ['account_kind' => 'standart'], 403],
            ['aaA', 'misA', ['user_name' => 'Yeni Ad', 'user_tel' => '05551112233', 'dogum_tarihi' => '1990-02-03'], 200],
            ['aaA', 'misA2', ['user_type' => 'rehber'], 200],
            ['aaA', 'misA', ['user_type' => 'acente_admin'], 403],
            ['aaA', 'misA', ['agency_id' => $w->B], 403],
            ['aaA', 'misB', ['user_name' => 'X'], 404],
            ['aaA', 'aaA2', ['user_name' => 'X'], 403],
            ['aaA', 'aaA', ['user_type' => 'yonetici'], 403],
            ['aaA', 'misA', ['account_kind' => 'bireysel'], 403],
            ['aaA', 'misA', ['location_consent' => true], 403],
            ['aaA', 'misA', ['disabled' => true], 403],
            ['aaA', 'birA', ['user_name' => 'Bağlı Bireysel'], 200],
            ['rehA', 'misA', ['user_name' => 'X'], 403],
            ['destek', 'misA', ['user_name' => 'X'], 403],
            ['muh', 'misA', ['user_name' => 'X'], 403],
            ['yon', 'aaB', ['user_type' => 'misafir'], 200],
            ['yon', 'misB', ['user_type' => 'yonetici'], 403],
            ['yon', 'super', ['user_name' => 'X'], 403],
            ['yon', 'destek', ['user_name' => 'X'], 403],
            ['yon', 'misB', ['account_kind' => 'bireysel'], 403],
            ['super', 'root', ['user_name' => 'X'], 403],
            ['root', 'root', ['user_name' => 'Kök'], 200],
            ['super', 'destek', ['user_type' => 'muhasebe'], 200],
            ['super', 'super', ['user_type' => 'yonetici'], 403],
            ['aaA', 'misA', ['login_id' => '1234567'], 400],
            ['aaA', 'misA', ['auth_migrated' => true], 400],
            ['aaA', 'misA', ['user_tc' => '12345678901'], 400],
            ['aaA', 'misA', ['dogum_tarihi' => '31.02.1990'], 400],
            ['aaA', 'misA', ['mekke_seferi_id' => $w->tripB], 400],
            ['aaA', 'misA', ['rehber_uid' => $w->u['rehB']], 400],
            ['aaA', 'misA', ['rehber_uid' => $w->u['aaA']], 400],
            ['aaA', 'misA', ['mekke_oda_id' => $w->roomA2], 400],
        ];
        foreach ($cases as $i => [$who, $target, $body, $code]) {
            [$st, $b] = p1($w, $who, 'PATCH', '/v1/users/' . $w->u[$target], $body);
            same($code, $st, "#$i $who -> $target " . json_encode($body) . ': ' . json_encode($b));
        }
        $u = $w->e->db->one('SELECT * FROM users WHERE id = ?', [$w->u['misA']]);
        same('Yeni Ad', $u['user_name']);
        same('1990-02-03', $u['dogum_tarihi']);
        same('misafir', $w->e->db->value('SELECT user_type FROM users WHERE id = ?', [$w->u['aaB']]));
        ok($w->e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'role_change' AND target_id = ?", [$w->u['aaB']]) == 1, 'rol değişimi denetimli');
        same(401, p1($w, 'aaB', 'GET', '/v1/me')[0], 'rolü değişenin eski jetonu yenilenmeli');
        // Sefer/otel/oda ataması ve acente değişimi temizliği
        [$st, $b] = p1($w, 'aaA', 'PATCH', '/v1/users/' . $w->u['misA'], ['medine_seferi_id' => $w->tripA2, 'medine_otel_id' => $w->hotelA2, 'medine_oda_id' => $w->roomA2]);
        same(200, $st, json_encode($b));
        same($w->roomA2, $b['user']['medine_oda_id']);
        [$st, $b] = p1($w, 'yon', 'PATCH', '/v1/users/' . $w->u['misA2'], ['agency_id' => $w->B]);
        same(200, $st, json_encode($b));
        same(null, $b['user']['rehber_uid'], 'acente değişince rehber bağı düşer');
        same(0, (int)$w->e->db->value('SELECT count(*) FROM guide_assignments WHERE haci_id = ?', [$w->u['misA2']]));
        // Rehber, rehberlikten çıkınca kişi bazlı atamaları kalkar
        $w->e->db->exec('UPDATE users SET rehber_uid = ? WHERE id = ?', [$w->u['rehA2'], $w->u['misA']]);
        $w->e->db->exec('INSERT INTO guide_assignments (rehber_id, haci_id) VALUES (?, ?)', [$w->u['rehA2'], $w->u['misA']]);
        same(200, p1($w, 'aaA', 'PATCH', '/v1/users/' . $w->u['rehA2'], ['user_type' => 'misafir'])[0]);
        same(null, $w->e->db->value('SELECT rehber_uid FROM users WHERE id = ?', [$w->u['misA']]));
        same(0, (int)$w->e->db->value('SELECT count(*) FROM guide_assignments WHERE rehber_id = ?', [$w->u['rehA2']]));
        // Devre dışı bırakma yalnız süper admin; oturum kapanır
        same(200, p1($w, 'super', 'PATCH', '/v1/users/' . $w->u['misB'], ['disabled' => true])[0]);
        same(401, p1($w, 'misB', 'GET', '/v1/me')[0]);
    });

    test('P1 users DELETE: bireysel kendisi; personel matrisi; silinen giremez, kimliği boşa çıkmaz', function () {
        $w = p1World();
        $e = $w->e;
        $m = pgUser($e, 'misafir', $w->A);
        $w->u['m'] = $m['id'];
        $cases = [
            ['misA', 'misA', 403], ['aaA', 'birA', 403], ['aaA', 'misB', 404], ['aaA', 'aaA2', 403], ['rehA', 'misA', 403],
            ['destek', 'misA', 403], ['yon', 'destek', 403], ['super', 'root', 403], ['aaA', 'aaA', 403],
            ['bir', 'bir', 200], ['aaA', 'm', 200], ['yon', 'aaB', 200], ['super', 'muh', 200], ['birA', 'birA', 200],
        ];
        foreach ($cases as [$who, $target, $code]) {
            $tok = $w->t[$who];
            same($code, p1q($e, 'DELETE', '/v1/users/' . $w->u[$target], [], $tok)[0], "$who siler $target");
        }
        same(401, pgLogin($e, $m['login_id'], $m['secret'])[0], 'silinen giremez');
        same(404, p1($w, 'aaA', 'GET', '/v1/users/' . $m['id'])[0]);
        same($m['login_id'], $e->db->value('SELECT login_id FROM users WHERE id = ?', [$m['id']]), 'giriş ID yeniden kullanılmaz');
        same(1, (int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'user_delete' AND target_id = ?", [$m['id']]));
        same(401, p1($w, 'bir', 'GET', '/v1/me')[0], 'kendini silen bireyselin oturumu kapandı');
    });

    test('P1 rehber ataması (guide-assignments) ve acenteden ayrılma (unlink, leave-agency)', function () {
        $w = p1World();
        [$st, $b] = p1($w, 'aaA', 'PUT', '/v1/guide-assignments/' . $w->u['rehA'] . '/' . $w->u['misA2']);
        same(200, $st, json_encode($b));
        same([$w->u['misA2']], $b['haci_ids']);
        same($w->u['rehA'], $w->e->db->value('SELECT rehber_uid FROM users WHERE id = ?', [$w->u['misA2']]));
        same(0, (int)$w->e->db->value('SELECT count(*) FROM guide_assignments WHERE rehber_id = ?', [$w->u['rehA2']]), 'eski rehberin aynası kalktı');
        same(200, p1($w, 'rehA', 'GET', '/v1/guide-assignments/' . $w->u['rehA'])[0], 'rehber kendi atamalarını okur');
        same(404, p1($w, 'rehA2', 'GET', '/v1/guide-assignments/' . $w->u['rehA'])[0]);
        same(404, p1($w, 'aaB', 'GET', '/v1/guide-assignments/' . $w->u['rehA'])[0]);
        same(404, p1($w, 'aaB', 'PUT', '/v1/guide-assignments/' . $w->u['rehB'] . '/' . $w->u['misA'])[0], 'başka acentenin hacısı');
        same(400, p1($w, 'aaA', 'PUT', '/v1/guide-assignments/' . $w->u['rehB'] . '/' . $w->u['misA'])[0], 'başka acentenin rehberi');
        same(403, p1($w, 'rehA', 'PUT', '/v1/guide-assignments/' . $w->u['rehA'] . '/' . $w->u['misA'])[0], 'rehber kendine atayamaz');
        [, $b] = p1($w, 'aaA', 'DELETE', '/v1/guide-assignments/' . $w->u['rehA'] . '/' . $w->u['misA2']);
        same([], $b['haci_ids']);

        same(409, p1($w, 'aaA', 'POST', '/v1/users/' . $w->u['misA'] . '/unlink')[0], 'acente hacısı ayrılmaz');
        same(404, p1($w, 'aaB', 'POST', '/v1/users/' . $w->u['birA'] . '/unlink')[0]);
        $w->e->db->exec('UPDATE users SET mekke_seferi_id = ? WHERE id = ?', [$w->tripA, $w->u['birA']]);
        [$st, $b] = p1($w, 'birA', 'POST', '/v1/me/leave-agency');
        same(200, $st, json_encode($b));
        same(null, $b['user']['agency_id']);
        same(null, $b['user']['mekke_seferi_id'], 'atamalar temizlendi');
        same(1, (int)$w->e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'agency_unlink' AND target_id = ?", [$w->u['birA']]));
    });

    test('P1 katılım: kod (tek kullanımlık, süreli), talep, onay, ret; rol matrisi', function () {
        $w = p1World();
        $e = $w->e;
        foreach (['misA' => 403, 'rehA' => 403, 'bir' => 403, 'aaB' => 403, 'destek' => 403, 'aaA' => 201, 'yon' => 201] as $who => $code) {
            same($code, p1($w, $who, 'POST', '/v1/agencies/' . $w->A . '/codes', ['note' => 'Grup 1'])[0], "$who kod açar");
        }
        [$st, $k] = p1($w, 'aaA', 'POST', '/v1/agencies/' . $w->A . '/codes', ['note' => 'Kafile', 'ttl_seconds' => 3600]);
        same(201, $st);
        $code = $k['code']['code'];
        ok(preg_match('/^[A-HJ-NP-Z2-9]{6}$/', $code) === 1);
        same(400, p1($w, 'aaA', 'POST', '/v1/agencies/' . $w->A . '/codes', ['ttl_seconds' => 8 * 86400])[0], 'en çok 7 gün');
        same(403, p1($w, 'aaB', 'GET', '/v1/agencies/' . $w->A . '/codes')[0]);
        [, $l] = p1($w, 'aaA', 'GET', '/v1/agencies/' . $w->A . '/codes');
        same(3, count($l['items']));
        [$st, $pv] = p1($w, 'bir', 'GET', '/v1/agency-codes/' . strtolower($code));
        same(200, $st);
        same('Kafile', $pv['note']);
        same(404, p1($w, 'bir', 'GET', '/v1/agency-codes/AAAAAA')[0]);

        foreach (['misA', 'birA', 'aaA', 'misA_google'] as $who) {
            same(403, p1($w, $who, 'POST', '/v1/link-requests', ['code' => $code])[0], "$who talep açamaz");
        }
        [$st, $r] = p1($w, 'bir', 'POST', '/v1/link-requests', ['code' => $code, 'lang' => 'tr']);
        same(201, $st, json_encode($r));
        same($w->A, $r['request']['agency_id']);
        same('Kafile', $r['request']['code_note']);
        same(404, p1($w, 'bir', 'GET', '/v1/agency-codes/' . $code)[0], 'kod tükendi');
        same(0, (int)$e->db->value('SELECT count(*) FROM agency_codes WHERE code = ?', [$code]));
        // ikinci talep: önce yeni kod
        [, $k2] = p1($w, 'aaA', 'POST', '/v1/agencies/' . $w->A . '/codes');
        same(409, p1($w, 'bir', 'POST', '/v1/link-requests', ['code' => $k2['code']['code']])[0], 'tek açık talep');
        same(200, p1($w, 'bir', 'GET', '/v1/link-requests/' . $w->u['bir'])[0]);
        same(404, p1($w, 'aaB', 'GET', '/v1/link-requests/' . $w->u['bir'])[0]);
        same(404, p1($w, 'misA', 'GET', '/v1/link-requests/' . $w->u['bir'])[0]);
        [, $lr] = p1($w, 'aaA', 'GET', '/v1/agencies/' . $w->A . '/link-requests');
        same([$w->u['bir']], array_column($lr['items'], 'uid'));
        same(403, p1($w, 'aaB', 'GET', '/v1/agencies/' . $w->A . '/link-requests')[0]);
        same(404, p1($w, 'aaB', 'POST', '/v1/link-requests/' . $w->u['bir'] . '/approve')[0]);
        same(404, p1($w, 'misA', 'POST', '/v1/link-requests/' . $w->u['bir'] . '/approve')[0]);
        same(200, p1($w, 'aaA', 'POST', '/v1/link-requests/' . $w->u['bir'] . '/approve')[0]);
        same($w->A, $e->db->value('SELECT agency_id FROM users WHERE id = ?', [$w->u['bir']]), 'acenteye bağlandı');
        same(0, (int)$e->db->value('SELECT count(*) FROM agency_link_requests WHERE user_id = ?', [$w->u['bir']]));
        $tok = p1tok($e, $w->u['bir'], 'google');
        [, $me] = p1q($e, 'GET', '/v1/me', [], $tok);
        same($w->A, $me['agency']['id'], 'bireysel Google oturumu artık acenteli');
        same(1, (int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'agency_link_approve' AND target_id = ?", [$w->u['bir']]));

        // Ret ve geri çekme; süresi dolan kod
        $b2 = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel', 'auth_provider' => 'google', 'login_id' => null]);
        $t2 = p1tok($e, $b2['id'], 'google');
        same(201, p1q($e, 'POST', '/v1/link-requests', [], $t2, ['code' => $k2['code']['code']])[0]);
        same(200, p1($w, 'aaA', 'DELETE', '/v1/link-requests/' . $b2['id'])[0], 'acente reddeder');
        [, $k3] = p1($w, 'aaA', 'POST', '/v1/agencies/' . $w->A . '/codes', ['ttl_seconds' => 600]);
        $e->clock->advance(601);
        same(404, p1q($e, 'POST', '/v1/link-requests', [], p1tok($e, $b2['id'], 'google'), ['code' => $k3['code']['code']])[0], 'süresi dolan kod');
        same(200, p1q($e, 'DELETE', '/v1/agencies/' . $w->A . '/codes/' . $k3['code']['code'], [], p1tok($e, $w->u['aaA']))[0]);
    });

    test('P1 katılım yarışı: aynı kodla 8 paralel talep -> yalnız biri', function () {
        $w = p1World();
        $e = $w->e;
        [, $k] = p1($w, 'aaA', 'POST', '/v1/agencies/' . $w->A . '/codes');
        $toks = [];
        for ($i = 0; $i < 8; $i++) {
            $b = pgUser($e, 'misafir', null, ['account_kind' => 'bireysel', 'auth_provider' => 'google', 'login_id' => null]);
            $toks[] = p1tok($e, $b['id'], 'google');
        }
        $res = parallel(8, fn(int $i) => ['method' => 'POST', 'path' => '/v1/link-requests', 'body' => ['code' => $k['code']['code']], 'token' => $toks[$i]],
            pgCfg(['root_uid' => $e->api->services()->cfg['root_uid']]), PG_T0);
        $codes = array_count_values(array_map(fn($r) => (string)$r['status'], $res));
        ksort($codes);
        same(['201' => 1, '404' => 7], $codes, json_encode(array_slice($res, 0, 2)));
    });

    test('P1 acenteler: okuma kuralı, yazma süper admin, giriş sayfası', function () {
        $w = p1World();
        [, $l] = p1($w, 'misA', 'GET', '/v1/agencies');
        same([$w->A], array_column($l['items'], 'id'), 'misafir yalnız kendi acentesi');
        [, $l] = p1($w, 'bir', 'GET', '/v1/agencies');
        same([], $l['items']);
        [, $l] = p1($w, 'destek', 'GET', '/v1/agencies');
        ok(count($l['items']) >= 2);
        same(404, p1($w, 'misA', 'GET', '/v1/agencies/' . $w->B)[0]);
        same(200, p1($w, 'muh', 'GET', '/v1/agencies/' . $w->B)[0]);
        foreach (['yon', 'aaA', 'destek', 'misA'] as $who) {
            same(403, p1($w, $who, 'POST', '/v1/agencies', ['name' => 'X'])[0], "$who acente açamaz");
            same(403, p1($w, $who, 'PATCH', '/v1/agencies/' . $w->A, ['name' => 'X'])[0], "$who acente düzenleyemez");
        }
        [$st, $a] = p1($w, 'super', 'POST', '/v1/agencies', ['name' => 'Yeni Acente', 'phone' => '0212', 'is_active' => true]);
        same(201, $st, json_encode($a));
        $nid = $a['agency']['id'];
        [$st, $a] = p1($w, 'super', 'PATCH', '/v1/agencies/' . $nid, ['description' => 'Açıklama', 'is_active' => false]);
        same(200, $st);
        same(false, $a['agency']['is_active']);
        same(400, p1($w, 'super', 'PATCH', '/v1/agencies/' . $nid, ['giris_slug' => 'x'])[0]);
        same(409, p1($w, 'super', 'DELETE', '/v1/agencies/' . $w->A)[0], 'kullanıcısı olan acente silinmez');
        same(403, p1($w, 'yon', 'DELETE', '/v1/agencies/' . $nid)[0]);
        same(200, p1($w, 'super', 'DELETE', '/v1/agencies/' . $nid)[0]);
        same(404, p1($w, 'super', 'GET', '/v1/agencies/' . $nid)[0]);

        same(403, p1($w, 'aaA', 'PUT', '/v1/agencies/' . $w->A . '/giris', ['slug' => 'acente-a', 'ad' => 'Acente A'])[0]);
        [$st, $g] = p1($w, 'yon', 'PUT', '/v1/agencies/' . $w->A . '/giris', ['slug' => 'acente-a-' . substr($w->A, -6), 'ad' => 'Acente A']);
        same(200, $st, json_encode($g));
        $slug = $g['giris']['slug'];
        same(409, p1($w, 'yon', 'PUT', '/v1/agencies/' . $w->B . '/giris', ['slug' => $slug, 'ad' => 'Çakışma'])[0], 'slug başka acentede');
        [$st, $pub] = p1q($w->e, 'GET', '/v1/public/acente/' . $slug, [], null);
        same(200, $st, 'girişsiz okunur');
        same('Acente A', $pub['ad']);
        same($slug, $w->e->db->value('SELECT giris_slug FROM agencies WHERE id = ?', [$w->A]));
        same(200, p1($w, 'yon', 'PUT', '/v1/agencies/' . $w->A . '/giris', ['slug' => $slug, 'ad' => 'Acente A', 'aktif' => false])[0]);
        same(404, p1q($w->e, 'GET', '/v1/public/acente/' . $slug, [], null)[0], 'pasif sayfa görünmez');
    });

    test('P1 seferler/oteller/odalar: okuma (rehber atandığı), yazma sameAgency, silmede atamalar temizlenir', function () {
        $w = p1World();
        $e = $w->e;
        $ids = fn(array $b) => array_column($b['items'], 'id');
        [, $l] = p1($w, 'misA', 'GET', '/v1/trips');
        same([$w->tripA2, $w->tripA], $ids($l), 'misafir kendi acentesinin seferleri (tarihsiz: ada göre)');
        [, $l] = p1($w, 'rehA', 'GET', '/v1/trips');
        same([$w->tripA], $ids($l), 'rehber yalnız atandığı sefer');
        same(404, p1($w, 'rehA', 'GET', '/v1/trips/' . $w->tripA2)[0]);
        same(200, p1($w, 'rehA', 'GET', '/v1/trips/' . $w->tripA)[0]);
        same(404, p1($w, 'misB', 'GET', '/v1/trips/' . $w->tripA)[0]);
        same(403, p1($w, 'misA', 'GET', '/v1/trips', null, ['agency_id' => $w->B])[0]);
        [, $l] = p1($w, 'bir', 'GET', '/v1/trips');
        same(403, p1($w, 'bir', 'GET', '/v1/trips')[0], 'acentesiz bireysel');
        [, $l] = p1($w, 'yon', 'GET', '/v1/trips', null, ['agency_id' => $w->B]);
        same([$w->tripB], $ids($l));
        [, $l] = p1($w, 'rehA', 'GET', '/v1/hotels');
        same([$w->hotelA], $ids($l), 'rehber yalnız seferinin otelleri');
        [, $l] = p1($w, 'rehA', 'GET', '/v1/rooms');
        same([$w->roomA], $ids($l), 'rehber yalnız seferinin odaları');
        same(404, p1($w, 'rehA', 'GET', '/v1/rooms/' . $w->roomA2)[0]);
        [, $l] = p1($w, 'misA', 'GET', '/v1/rooms', null, ['hotel_id' => $w->hotelA2]);
        same([$w->roomA2], $ids($l));

        foreach (['misA', 'rehA', 'destek', 'muh', 'aaB'] as $who) {
            same(403, p1($w, $who, 'POST', '/v1/trips', ['agency_id' => $w->A, 'name' => 'X', 'location' => 'mekke'])[0], "$who sefer açamaz");
        }
        [$st, $t] = p1($w, 'aaA', 'POST', '/v1/trips', ['name' => 'Ramazan', 'location' => 'mekke', 'start_date' => '2027-03-01T00:00:00Z', 'end_date' => '2027-03-10T00:00:00.000Z']);
        same(201, $st, json_encode($t));
        same($w->A, $t['trip']['agency_id'], 'acente admininin acentesi');
        same('2027-03-01T00:00:00Z', $t['trip']['start_date']);
        $nt = $t['trip']['id'];
        same(400, p1($w, 'aaA', 'PATCH', '/v1/trips/' . $nt, ['end_date' => '2027-02-01T00:00:00Z'])[0], 'bitiş < başlangıç');
        same(400, p1($w, 'aaA', 'PATCH', '/v1/trips/' . $nt, ['agency_id' => $w->B])[0]);
        same(404, p1($w, 'aaB', 'PATCH', '/v1/trips/' . $nt, ['name' => 'X'])[0]);
        same(403, p1($w, 'misA', 'PATCH', '/v1/trips/' . $nt, ['name' => 'X'])[0]);
        same(200, p1($w, 'yon', 'PATCH', '/v1/trips/' . $nt, ['name' => 'Ramazan 2', 'note' => null])[0]);
        [$st, $h] = p1($w, 'aaA', 'POST', '/v1/hotels', ['trip_id' => $nt, 'name' => 'Hilton', 'city' => 'Mekke', 'capacity' => 100, 'lat' => 21.42, 'lng' => 39.82]);
        same(201, $st, json_encode($h));
        same(21.42, $h['hotel']['lat']);
        same(400, p1($w, 'aaA', 'POST', '/v1/hotels', ['trip_id' => $w->tripB, 'name' => 'X'])[0], 'başka acentenin seferi');
        same(403, p1($w, 'aaA', 'POST', '/v1/hotels', ['agency_id' => $w->B, 'name' => 'X'])[0]);
        $nh = $h['hotel']['id'];
        [$st, $r] = p1($w, 'aaA', 'POST', '/v1/rooms', ['hotel_id' => $nh, 'room_number' => 305, 'capacity' => 4, 'gender' => 'Kadın']);
        same(201, $st, json_encode($r));
        same('305', $r['room']['room_number']);
        same(404, p1($w, 'aaB', 'POST', '/v1/rooms', ['hotel_id' => $nh, 'room_number' => '1'])[0]);
        $nr = $r['room']['id'];
        same(400, p1($w, 'aaA', 'PATCH', '/v1/rooms/' . $nr, ['hotel_id' => 'yok'])[0]);
        same(200, p1($w, 'aaA', 'PATCH', '/v1/rooms/' . $nr, ['capacity' => 3])[0]);
        // Kişiyi yeni sefer/otel/odaya ata, sonra sil: atamalar temizlenir
        same(200, p1($w, 'aaA', 'PATCH', '/v1/users/' . $w->u['misA2'], ['mekke_seferi_id' => $nt, 'mekke_otel_id' => $nh, 'mekke_oda_id' => $nr])[0]);
        same(200, p1($w, 'aaA', 'DELETE', '/v1/rooms/' . $nr)[0]);
        same(null, $e->db->value('SELECT mekke_oda_id FROM users WHERE id = ?', [$w->u['misA2']]));
        same(200, p1($w, 'aaA', 'DELETE', '/v1/hotels/' . $nh)[0]);
        same(null, $e->db->value('SELECT mekke_otel_id FROM users WHERE id = ?', [$w->u['misA2']]));
        same($nt, $e->db->value('SELECT mekke_seferi_id FROM users WHERE id = ?', [$w->u['misA2']]));
        same(403, p1($w, 'misA', 'DELETE', '/v1/trips/' . $nt)[0]);
        same(200, p1($w, 'aaA', 'DELETE', '/v1/trips/' . $nt)[0]);
        same(null, $e->db->value('SELECT mekke_seferi_id FROM users WHERE id = ?', [$w->u['misA2']]));
        // Gerçek zaman: acente kanalında olaylar
        $since = (int)$e->db->value('SELECT max(seq) FROM rt_events') - 50;
        [, $ev] = p1($w, 'misA', 'GET', '/v1/rt/poll', null, ['k' => 'agency:' . $w->A, 'since' => (string)max(0, $since)]);
        $turs = array_column($ev['events'], 'tur');
        ok(in_array('trip_deleted', $turs, true) && in_array('hotel_deleted', $turs, true), 'rt olayları: ' . json_encode($turs));
    });

    test('P1 sefer yöneticileri: atama yetkisi, rehber yalnız kendi kaydı, misafir okur', function () {
        $w = p1World();
        [$st, $m] = p1($w, 'aaA', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA2, 'user_id' => $w->u['rehA2']]);
        same(200, $st, json_encode($m));
        same($w->tripA2 . '_' . $w->u['rehA2'], $m['trip_manager']['id'], 'sabit kimlik');
        same(200, p1($w, 'aaA', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA2, 'user_id' => $w->u['rehA2']])[0], 'tekrar: dokunulmaz');
        same(400, p1($w, 'aaA', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA2, 'user_id' => $w->u['misA']])[0], 'misafir yönetici olamaz');
        same(400, p1($w, 'aaA', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA2, 'user_id' => $w->u['rehB']])[0], 'başka acentenin rehberi');
        same(200, p1($w, 'aaA', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA2, 'user_id' => $w->u['yon']])[0], 'genel yönetici atanabilir');
        same(404, p1($w, 'aaB', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA2, 'user_id' => $w->u['rehB']])[0]);
        same(403, p1($w, 'rehA', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA, 'user_id' => $w->u['rehA2']])[0]);
        same(403, p1($w, 'misA', 'POST', '/v1/trip-managers', ['trip_id' => $w->tripA, 'user_id' => $w->u['rehA2']])[0]);
        [, $l] = p1($w, 'rehA', 'GET', '/v1/trip-managers');
        same([$w->u['rehA']], array_values(array_unique(array_column($l['items'], 'user_id'))), 'rehber yalnız kendi atamaları');
        same(403, p1($w, 'rehA', 'GET', '/v1/trip-managers', null, ['user_id' => $w->u['rehA2']])[0]);
        [, $l] = p1($w, 'misA', 'GET', '/v1/trip-managers', null, ['trip_id' => $w->tripA2]);
        same(2, count($l['items']), 'misafir rehber iletişim için okur');
        [, $l] = p1($w, 'aaB', 'GET', '/v1/trip-managers');
        same([], $l['items']);
        same(403, p1($w, 'bir', 'GET', '/v1/trip-managers')[0]);
        [, $l] = p1($w, 'rehA2', 'GET', '/v1/trips');
        same([$w->tripA2], array_column($l['items'], 'id'), 'atanınca rehber seferi görür');
        same(200, p1($w, 'aaA', 'DELETE', '/v1/trip-managers/' . $w->tripA2 . '/' . $w->u['rehA2'])[0]);
        same(404, p1($w, 'rehA2', 'GET', '/v1/trips/' . $w->tripA2)[0], 'atama kalkınca görmez');
    });
};
