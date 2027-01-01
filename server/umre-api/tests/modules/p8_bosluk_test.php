<?php
declare(strict_types=1);

// P8 geçiş boşlukları: esnaf girişi, genel bildirim, konaklama, chat-pub, hata kaydı, panel CORS, silme temizliği.

namespace UmreApi\Tests;

use UmreApi\Push\PushQueue;
use UmreApi\Request;

return static function (): void {
    $call = static function (PgEnv $e, string $method, string $url, ?array $body = null, ?string $tok = null, array $headers = [], string $ip = '9.9.9.9'): array {
        $u = parse_url($url);
        parse_str($u['query'] ?? '', $qs);
        $h = $headers + (in_array($method, ['POST', 'PATCH', 'PUT'], true) ? ['content-type' => 'application/json'] : []);
        if ($tok !== null) {
            $h['authorization'] = 'Bearer ' . $tok;
        }
        $r = $e->api->handle(new Request($method, (string)$u['path'], $h, $body === null ? '' : (string)json_encode($body), $ip, true, [], [], $qs));
        return [$r->status, $r->body, $r->headers];
    };
    $login = static function (PgEnv $e, string $type, ?string $ag, array $extra = []): array {
        static $ip = 0;
        $u = pgUser($e, $type, $ag, $extra);
        [$st, $b] = pgLogin($e, $u['login_id'], $u['secret'], '10.8.0.' . (++$ip));
        same(200, $st, "giriş $type");
        return ['id' => $u['id'], 'tok' => $b['access_token']];
    };

    test('P8 esnaf girişi: kod + PIN', function () use ($call, $login) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $super = $login($e, 'super_admin', null);
        $shop = uniq('sh');
        $e->db->exec('INSERT INTO shops (id, agency_id, name) VALUES (?, ?, ?)', [$shop, $ag, 'Dükkan']);
        [$st, $b] = $call($e, 'POST', "/v1/shops/$shop/merchant-account", ['pin' => '482913'], $super['tok']);
        ok($st < 300, 'hesap açıldı');
        $code = $b['merchant_code'];
        [$st, $r] = $call($e, 'POST', '/v1/auth/merchant', ['merchant_code' => ' ' . strtolower($code) . ' ', 'pin' => '482913'], null, [], '10.8.1.1');
        same(200, $st);
        same('esnaf', $r['me']['user']['user_type']);
        same($shop, $r['me']['user']['shop_id']);
        ok(isset($r['access_token'], $r['refresh_token']));
        [$st, $r] = $call($e, 'POST', '/v1/auth/merchant', ['merchant_code' => $code, 'pin' => '000001'], null, [], '10.8.1.2');
        same(401, $st);
        same('invalid_credentials', $r['error']);
        [$st] = $call($e, 'POST', '/v1/auth/merchant', ['merchant_code' => 'YOKYOK', 'pin' => '482913'], null, [], '10.8.1.3');
        same(401, $st);
        [$st] = $call($e, 'POST', '/v1/auth/merchant', ['merchant_code' => $code], null, [], '10.8.1.4');
        same(400, $st);
    });

    test('P8 genel bildirim: herkes okur, yalnız süper yazar, genel konusuna push', function () use ($call, $login) {
        $e = pgEnv();
        $super = $login($e, 'super_admin', null);
        $yon = $login($e, 'yonetici', null);
        $govde = ['title' => 'Güncelleme', 'message' => 'Yeni sürüm', 'tur' => 'guncelleme'];
        [$st] = $call($e, 'POST', '/v1/genel-bildirimler', $govde, $yon['tok']);
        same(403, $st);
        [$st, $b] = $call($e, 'POST', '/v1/genel-bildirimler', $govde, $super['tok']);
        same(201, $st);
        $id = $b['id'];
        [$st, $l] = $call($e, 'GET', '/v1/genel-bildirimler?limit=1');
        same(200, $st);
        same($id, $l['items'][0]['id']);
        $row = $e->db->one("SELECT * FROM push_outbox WHERE target = 'genel' ORDER BY id DESC LIMIT 1");
        same('topic', $row['target_kind']);
        same($id, json_decode((string)$row['data'], true)['genel_id']);
        $m = PushQueue::message(['topic' => 'genel'], 't', 'b', [], true);
        same('default', $m['apns']['payload']['aps']['sound']);
        [$st] = $call($e, 'DELETE', "/v1/genel-bildirimler/$id", null, $yon['tok']);
        same(403, $st);
        [$st] = $call($e, 'DELETE', "/v1/genel-bildirimler/$id", null, $super['tok']);
        same(200, $st);
    });

    test('P8 konaklama, chat-pub ve hesap silmede temizlik', function () use ($call, $login) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $m = $login($e, 'misafir', $ag);
        $super = $login($e, 'super_admin', null);
        $aa = $login($e, 'acente_admin', $ag);
        [$st] = $call($e, 'PUT', '/v1/me/konaklama', ['konaklama' => ['telefon' => '1']], $m['tok']);
        same(403, $st, 'bireysel olmayan yazamaz');
        $e->db->exec("UPDATE users SET account_kind = 'bireysel' WHERE id = ?", [$m['id']]);
        $k = ['telefon' => '555', 'gidis' => '2027-02-01', 'mekke' => ['ad' => 'Otel', 'lat' => 21.42, 'lng' => 39.82]];
        [$st, $b] = $call($e, 'PUT', '/v1/me/konaklama', ['konaklama' => $k], $m['tok']);
        same(200, $st);
        same('Otel', $b['konaklama']['mekke']['ad']);
        same('', $b['konaklama']['medine']['ad']);
        [$st] = $call($e, 'PUT', '/v1/me/konaklama', ['konaklama' => ['pasaport' => 'x']], $m['tok']);
        same(400, $st);
        [$st] = $call($e, 'PUT', '/v1/me/konaklama', ['konaklama' => ['gidis' => '01.02.2027']], $m['tok']);
        same(400, $st);
        [$st, $b] = $call($e, 'GET', "/v1/users/{$m['id']}/konaklama", null, $super['tok']);
        same('555', $b['konaklama']['telefon']);
        [$st] = $call($e, 'GET', "/v1/users/{$m['id']}/konaklama", null, $aa['tok']);
        same(403, $st);

        $pub = str_repeat('A', 43);
        [$st] = $call($e, 'PUT', '/v1/me/chat-pub', ['pub' => $pub], $m['tok']);
        same(200, $st);
        [$st, $b] = $call($e, 'GET', "/v1/chat-pubs/{$m['id']}", null, $aa['tok']);
        same($pub, $b['pub']);
        [$st] = $call($e, 'PUT', '/v1/me/chat-pub', ['pub' => 'kisa'], $m['tok']);
        same(400, $st);

        [$st] = $call($e, 'DELETE', "/v1/users/{$m['id']}", null, $super['tok']);
        same(200, $st);
        same(0, (int)$e->db->value('SELECT count(*) FROM konaklama WHERE user_id = ?', [$m['id']]));
        same(0, (int)$e->db->value('SELECT count(*) FROM chat_pubs WHERE user_id = ?', [$m['id']]));
        same('Silinmiş kullanıcı', $e->db->value('SELECT user_name FROM users WHERE id = ?', [$m['id']]));
    });

    test('P8 istemci hata kaydı ve satın alma listesi', function () use ($call, $login) {
        $e = pgEnv();
        $super = $login($e, 'super_admin', null);
        $yon = $login($e, 'yonetici', null);
        $oge = ['error' => 'StateError', 'stack' => str_repeat('x', 9000), 'fatal' => true, 'at' => 'bozuk'];
        [$st] = $call($e, 'POST', '/v1/client-errors', ['items' => array_fill(0, 3, $oge)], null, [], '10.8.2.1');
        same(202, $st, '16 KB üstü gövde bu uçta kabul');
        same(8000, (int)$e->db->value('SELECT max(char_length(stack)) FROM client_errors'));
        [$st] = $call($e, 'POST', '/v1/client-errors', ['items' => []], 'bozuk-jeton', [], '10.8.2.1');
        same(400, $st);
        [$st] = $call($e, 'POST', '/v1/auth/login', ['login_id' => str_repeat('x', 20000), 'secret' => 'y']);
        same(413, $st, 'diğer uçlarda 16 KB sınırı sürüyor');
        [$st] = $call($e, 'GET', '/v1/admin/client-errors', null, $yon['tok']);
        same(403, $st);
        [$st, $b] = $call($e, 'GET', '/v1/admin/client-errors', null, $super['tok']);
        same('StateError', $b['items'][0]['error']);
        [$st] = $call($e, 'GET', '/v1/admin/purchases', null, $yon['tok']);
        same(403, $st);
        [$st, $b] = $call($e, 'GET', '/v1/admin/purchases', null, $super['tok']);
        same(200, $st);
        ok(isset($b['items']));
    });

    test('P8 panel kökeni tüm uçlara CORS ile erişir; diğer kökenler reddedilir', function () use ($call) {
        $e = pgEnv(['panel_origins' => ['https://panel.example']]);
        [$st, , $h] = $call($e, 'OPTIONS', '/v1/agencies', null, null, ['origin' => 'https://panel.example']);
        same(204, $st);
        same('https://panel.example', $h['Access-Control-Allow-Origin']);
        ok(str_contains($h['Access-Control-Allow-Headers'], 'Authorization'));
        [$st, , $h] = $call($e, 'GET', '/v1/agencies', null, null, ['origin' => 'https://panel.example']);
        same(401, $st);
        same('https://panel.example', $h['Access-Control-Allow-Origin']);
        [$st] = $call($e, 'GET', '/v1/agencies', null, null, ['origin' => 'https://kotu.example']);
        same(403, $st);
        [$st] = $call($e, 'OPTIONS', '/v1/yok', null, null, ['origin' => 'https://panel.example']);
        same(403, $st);
    });

    test('P8 acente giriş sayfası okunur (pasif olsa da)', function () use ($call, $login) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $super = $login($e, 'super_admin', null);
        $diger = $login($e, 'acente_admin', pgAgency($e));
        [$st, $b] = $call($e, 'GET', "/v1/agencies/$ag/giris", null, $super['tok']);
        same(200, $st);
        same(null, $b['giris']);
        $slug = 'acente-' . bin2hex(random_bytes(3));
        [$st] = $call($e, 'PUT', "/v1/agencies/$ag/giris", ['slug' => $slug, 'ad' => 'Ad', 'aktif' => false], $super['tok']);
        same(200, $st);
        [, $b] = $call($e, 'GET', "/v1/agencies/$ag/giris", null, $super['tok']);
        same($slug, $b['giris']['slug']);
        [$st] = $call($e, 'GET', "/v1/agencies/$ag/giris", null, $diger['tok']);
        same(404, $st);
    });

    test('P8 web formu PostgreSQL\'e yazar; e-posta kuyruğu gövdesi ve yeniden deneme', function () use ($call, $login) {
        $e = pgEnv(['web_origins' => ['https://site.example']]);
        $super = $login($e, 'super_admin', null);
        $n = (int)$e->db->value('SELECT count(*) FROM leads');
        $r = $e->api->handle(new Request('POST', '/v1/web/lead', ['content-type' => 'multipart/form-data; boundary=x', 'origin' => 'https://site.example'], '', '10.8.3.1', true,
            ['tur' => 'destek', 'adSoyad' => 'Deneme Kişi', 'eposta' => 'a@example.com', 'mesaj' => 'Merhaba dünya', 'kvkk' => 'on', 'sure' => '60000'], []));
        same(200, $r->status, json_encode($r->body));
        same($n + 1, (int)$e->db->value('SELECT count(*) FROM leads'));
        [$st, $b] = $call($e, 'POST', '/v1/admin/email-outbox', ['kime' => 'a@example.com', 'konu' => 'K', 'govde' => 'Metin'], $super['tok']);
        same(201, $st);
        $id = $b['id'];
        [, $l] = $call($e, 'GET', '/v1/admin/email-outbox', null, $super['tok']);
        same('Metin', array_column($l['items'], 'govde', 'id')[$id] ?? null);
        [$st] = $call($e, 'POST', "/v1/admin/email-outbox/$id/retry", [], $super['tok']);
        same(409, $st);
    });

    test('P8 logo, açık listeler, site CORS, yapay zekâ kuyruğu, jwks, panel genel bildirim', function () use ($call, $login) {
        $e = pgEnv(['web_origins' => ['https://site.example']]);
        $ag = pgAgency($e);
        $super = $login($e, 'super_admin', null);
        $file = uniq('f');
        [$st] = $call($e, 'PATCH', "/v1/agencies/$ag", ['logo_file_id' => $file], $super['tok']);
        same(400, $st, 'olmayan dosya');
        [$st, $b] = $call($e, 'PATCH', "/v1/agencies/$ag", ['logo_file_id' => null], $super['tok']);
        same(200, $st);
        ok(array_key_exists('logo_file_id', $b['agency'] ?? $b));
        $slug = 'liste-' . bin2hex(random_bytes(3));
        [$st] = $call($e, 'PUT', "/v1/agencies/$ag/giris", ['slug' => $slug, 'ad' => 'Ad', 'aktif' => true], $super['tok']);
        same(200, $st);
        [$st, $b, $h] = $call($e, 'GET', '/v1/public/acente-girisleri', null, null, ['origin' => 'https://site.example']);
        same(200, $st);
        same('https://site.example', $h['Access-Control-Allow-Origin']);
        ok(in_array($slug, array_column($b['items'], 'slug'), true));
        [$st, $b] = $call($e, 'GET', '/v1/public/acenteler');
        ok(in_array($ag, array_column($b['items'], 'id'), true));
        [$st] = $call($e, 'GET', '/v1/agencies', null, $super['tok'], ['origin' => 'https://site.example']);
        same(403, $st, 'site kökeni oturumlu uçlara erişemez');

        [$st, $b] = $call($e, 'POST', '/v1/admin/rehber-ai-istekleri', ['ad' => 'Yer'], $super['tok']);
        same(201, $st);
        $id = $b['istek']['id'];
        [$st, $b] = $call($e, 'POST', "/v1/admin/rehber-ai-istekleri/$id/al", [], $super['tok']);
        same(200, $st);
        same('isleniyor', $b['istek']['durum']);
        [$st] = $call($e, 'POST', "/v1/admin/rehber-ai-istekleri/$id/al", [], $super['tok']);
        same(409, $st);
        [$st, $b] = $call($e, 'PATCH', "/v1/admin/rehber-ai-istekleri/$id", ['durum' => 'tamam', 'gorsel' => false], $super['tok']);
        same(200, $st);
        same(false, $b['istek']['gorsel']);

        [$st, $b] = $call($e, 'GET', '/v1/jwks.json');
        same(200, $st);
        same('EC', $b['keys'][0]['kty']);
        ok(!isset($b['keys'][0]['d']), 'özel anahtar yok');

        [$st] = $call($e, 'POST', '/v1/admin/genel-bildirimler', ['title' => 'a', 'message' => 'b'], $super['tok']);
        same(201, $st);
        [$st, $b] = $call($e, 'GET', '/v1/admin/genel-bildirimler', null, $super['tok']);
        same($super['id'], $b['items'][0]['created_by']);
        [$st, $b] = $call($e, 'GET', '/v1/admin/purchases?from=2020-01-01T00:00:00Z&limit=2000', null, $super['tok']);
        same(200, $st);
    });

    test('P8 firebase_scrypt: taşınan şifreyle giriş, sonra yeni algoritmaya yükseltme', function () use ($call) {
        $dir = sys_get_temp_dir() . '/umre_scrypt_' . bin2hex(random_bytes(4));
        mkdir($dir);
        $p = ['signerKey' => base64_encode(random_bytes(64)), 'saltSeparator' => base64_encode("\x07"), 'rounds' => 2, 'memoryCost' => 4];
        file_put_contents($dir . '/firebase_scrypt.json', json_encode($p));
        try {
            $e = pgEnv(['private_dir' => $dir]);
            $u = pgUser($e, 'super_admin', null);
            $salt = random_bytes(12);
            $key = \UmreApi\Migration\FirebaseScrypt::scrypt('Eski-Sifre-1', $salt . "\x07", 16, 2, 32);
            $hash = base64_encode((string)openssl_encrypt(base64_decode($p['signerKey']), 'aes-256-ctr', $key, OPENSSL_RAW_DATA, str_repeat("\0", 16)));
            $e->db->exec("UPDATE auth_secrets SET algo = 'firebase_scrypt', hash = ?, legacy_salt = ? WHERE user_id = ?", [$hash, base64_encode($salt), $u['id']]);
            [$st] = pgLogin($e, $u['login_id'], 'yanlis-sifre', '10.8.4.1');
            same(401, $st);
            [$st] = pgLogin($e, $u['login_id'], 'Eski-Sifre-1', '10.8.4.2');
            same(200, $st);
            $row = $e->db->one('SELECT algo, legacy_salt FROM auth_secrets WHERE user_id = ?', [$u['id']]);
            ok($row['algo'] !== 'firebase_scrypt' && $row['legacy_salt'] === null, 'yükseltildi');
            [$st] = pgLogin($e, $u['login_id'], 'Eski-Sifre-1', '10.8.4.3');
            same(200, $st);
        } finally {
            @unlink($dir . '/firebase_scrypt.json');
            @rmdir($dir);
        }
    });

    test('P8 hesap silme: hatim grupları/üyeliği, acente mesajı adı ve duyuru göndereni', function () use ($call, $login) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $super = $login($e, 'super_admin', null);
        $aa = $login($e, 'acente_admin', $ag);
        $diger = $login($e, 'misafir', $ag);
        $adi = (string)$e->db->value('SELECT user_name FROM users WHERE id = ?', [$aa['id']]);

        [$st] = $call($e, 'POST', '/v1/notifications', ['agency_id' => $ag, 'title' => 't', 'message' => 'm'], $aa['tok']);
        same(201, $st);
        [, $b] = $call($e, 'GET', "/v1/notifications?agency_id=$ag", null, $aa['tok']);
        same($adi, $b['items'][0]['created_by_ad']);
        [, $b] = $call($e, 'GET', "/v1/notifications?agency_id=$ag", null, $diger['tok']);
        ok(!array_key_exists('created_by_ad', $b['items'][0]), 'misafir göreni almaz');

        $kendi = uniq('hg');
        $baska = uniq('hg');
        foreach ([[$kendi, $aa['id']], [$baska, $diger['id']]] as [$g, $sahip]) {
            $e->db->exec("INSERT INTO hatim_groups (id, name, unit, total, owner_uid, member_count) VALUES (?, 'Grup', 'cuz', 30, ?, 2)", [$g, $sahip]);
        }
        $e->db->exec('INSERT INTO hatim_members (group_id, user_id) VALUES (?, ?), (?, ?), (?, ?)',
            [$kendi, $aa['id'], $baska, $diger['id'], $baska, $aa['id']]);
        $e->db->exec("INSERT INTO hatim_parts (group_id, round, n, uid, name, status, taken_at, done_at) VALUES
            (?, 1, 1, ?, 'Ad', 'done', now() - interval '1 hour', now()), (?, 1, 2, ?, 'Ad', 'taken', now(), NULL)",
            [$baska, $aa['id'], $baska, $aa['id']]);
        $e->db->exec('UPDATE hatim_groups SET last_event = ?::jsonb WHERE id = ?', [['type' => 'done', 'uid' => $aa['id'], 'name' => 'Ad'], $baska]);
        $msg = uniq('am');
        $e->db->exec("INSERT INTO agency_messages (id, agency_id, from_uid, from_name, from_side, body) VALUES (?, ?, ?, 'Ad Soyad', 'agency', 'm')", [$msg, $ag, $aa['id']]);

        [$st] = $call($e, 'DELETE', "/v1/users/{$aa['id']}", null, $super['tok']);
        same(200, $st);
        same(0, (int)$e->db->value('SELECT count(*) FROM hatim_groups WHERE id = ?', [$kendi]), 'sahip olunan grup silindi');
        same(1, (int)$e->db->value('SELECT member_count FROM hatim_groups WHERE id = ?', [$baska]));
        same(0, (int)$e->db->value('SELECT count(*) FROM hatim_members WHERE user_id = ?', [$aa['id']]));
        $p = $e->db->all('SELECT n, uid, name FROM hatim_parts WHERE group_id = ?', [$baska]);
        same(1, count($p), 'alınmış parça boşa çıktı');
        same([null, 'Silinmiş kullanıcı'], [$p[0]['uid'], $p[0]['name']]);
        same('Silinmiş kullanıcı', $e->db->value("SELECT last_event->>'name' FROM hatim_groups WHERE id = ?", [$baska]));
        same('Silinmiş kullanıcı', $e->db->value('SELECT from_name FROM agency_messages WHERE id = ?', [$msg]));
    });

    test('P8 firebase_scrypt: yerel türetme PHP ile aynı; python yoksa null', function () {
        $s = \UmreApi\Migration\FirebaseScrypt::class;
        $native = $s::scryptNative('parola ğüş', "tuz\x00\x07", 1024, 8, 32);
        ok($native !== null, 'bu makinede python çalışmalı');
        same(bin2hex($s::scryptPhp('parola ğüş', "tuz\x00\x07", 1024, 8, 32)), bin2hex((string)$native));
        same(null, $s::scryptNative('p', 's', 16, 1, 32, 'boyle-bir-program-yok'));
    });

    test('P8 firebase_scrypt: hesap başına dakikada 5 deneme', function () {
        $dir = sys_get_temp_dir() . '/umre_scrypt_' . bin2hex(random_bytes(4));
        mkdir($dir);
        $p = ['signerKey' => base64_encode(random_bytes(64)), 'saltSeparator' => base64_encode("\x07"), 'rounds' => 2, 'memoryCost' => 4];
        file_put_contents($dir . '/firebase_scrypt.json', json_encode($p));
        try {
            $e = pgEnv(['private_dir' => $dir]);
            $u = pgUser($e, 'super_admin', null);
            $salt = random_bytes(12);
            $key = \UmreApi\Migration\FirebaseScrypt::scrypt('Eski-Sifre-1', $salt . "\x07", 16, 2, 32);
            $hash = base64_encode((string)openssl_encrypt(base64_decode($p['signerKey']), 'aes-256-ctr', $key, OPENSSL_RAW_DATA, str_repeat("\0", 16)));
            $e->db->exec("UPDATE auth_secrets SET algo = 'firebase_scrypt', hash = ?, legacy_salt = ? WHERE user_id = ?", [$hash, base64_encode($salt), $u['id']]);
            for ($i = 1; $i <= 5; $i++) {
                [$st] = pgLogin($e, $u['login_id'], 'yanlis', '10.8.5.' . $i);
                same(401, $st);
            }
            // 6. deneme doğru şifreyle bile reddedilir (yeni ağdan).
            [$st] = pgLogin($e, $u['login_id'], 'Eski-Sifre-1', '10.8.5.9');
            same(401, $st);
            same('firebase_scrypt', $e->db->value('SELECT algo FROM auth_secrets WHERE user_id = ?', [$u['id']]));
            $e->clock->advance(61);
            [$st] = pgLogin($e, $u['login_id'], 'Eski-Sifre-1', '10.8.5.9');
            same(200, $st);
        } finally {
            @unlink($dir . '/firebase_scrypt.json');
            @rmdir($dir);
        }
    });
};

