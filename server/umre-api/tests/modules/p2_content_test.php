<?php
declare(strict_types=1);

// P2: içerik uçları (ezan, content, paketler, rehber_*, site_icerik, cami, ayarlar, dosyalar).
// Açık okuma uçlarında ETag/304; firestore.rules'taki her kural için rol × işlem.

namespace UmreApi\Tests;

use UmreApi\Request;

return static function (): void {
    /** @return array{0:int,1:array<string,mixed>,2:array<string,string>,3:\UmreApi\Response} */
    $call = static function (PgEnv $e, string $method, string $url, ?array $body = null, ?string $tok = null, array $headers = []): array {
        $u = parse_url($url);
        parse_str($u['query'] ?? '', $qs);
        $h = $headers + (in_array($method, ['POST', 'PATCH', 'PUT'], true) ? ['content-type' => 'application/json'] : []);
        if ($tok !== null) {
            $h['authorization'] = 'Bearer ' . $tok;
        }
        $r = $e->api->handle(new Request($method, (string)$u['path'], $h, $body === null ? '' : (string)json_encode($body), '9.9.9.9', true, [], [], $qs));
        return [$r->status, $r->body, $r->headers, $r];
    };

    /** Her rol için oturum. @return array<string,mixed> */
    $world = static function (array $cfg = []): array {
        $e = pgEnv($cfg);
        $ag = pgAgency($e);
        $ip = 0;
        $login = static function (string $type, ?string $agency) use ($e, &$ip): array {
            $u = pgUser($e, $type, $agency);
            $ip++;
            [$st, $b] = pgLogin($e, $u['login_id'], $u['secret'], '10.3.0.' . $ip);
            same(200, $st, "giriş $type");
            return ['id' => $u['id'], 'tok' => $b['access_token']];
        };
        return ['e' => $e, 'ag' => $ag, 'super' => $login('super_admin', null), 'yon' => $login('yonetici', null),
            'aa' => $login('acente_admin', $ag), 'reh' => $login('rehber', $ag), 'mis' => $login('misafir', $ag),
            'des' => $login('destek', null), 'muh' => $login('muhasebe', null)];
    };

    // ================================================================ ezan vakitleri + ETag
    test('P2 prayer-times: süper admin yazar, herkes okur; ETag/304; kısmi düzeltme', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $day = '2031-0' . random_int(1, 9) . '-1' . random_int(0, 9);
        $items = ['items' => [['city' => 'mekke', 'day' => $day, 'gun' => 'Cuma', 'imsak' => '05:01', 'ogle' => '12:20', 'yatsi' => '']]];
        foreach (['yon', 'aa', 'mis', 'muh'] as $who) {
            same(403, $call($e, 'PUT', '/v1/admin/prayer-times', $items, $w[$who]['tok'])[0], "yazma: $who");
        }
        same(401, $call($e, 'PUT', '/v1/admin/prayer-times', $items)[0], 'girişsiz');
        same(200, $call($e, 'PUT', '/v1/admin/prayer-times', $items, $w['super']['tok'])[0], 'süper');
        same(400, $call($e, 'PUT', '/v1/admin/prayer-times', ['items' => [['city' => 'mekke', 'day' => $day, 'ogle' => '25:00']]], $w['super']['tok'])[0], 'saat');
        same(400, $call($e, 'PUT', '/v1/admin/prayer-times', ['items' => [['city' => 'kudus', 'day' => $day]]], $w['super']['tok'])[0], 'şehir');
        same(400, $call($e, 'PUT', '/v1/admin/prayer-times', ['items' => [['city' => 'mekke', 'day' => $day, 'manual' => true]]], $w['super']['tok'])[0], 'bilinmeyen alan');

        [$st, $b, $h] = $call($e, 'GET', "/v1/public/prayer-times?city=mekke&day=$day");
        same(200, $st, 'girişsiz okuma');
        same(1, count($b['items']));
        same('05:01', $b['items'][0]['imsak']);
        same(null, $b['items'][0]['gunes'], 'girilmeyen vakit null (cihaz hesaplar)');
        same(null, $b['items'][0]['yatsi'], "'' => null");
        same(true, $b['items'][0]['manual']);
        ok(isset($h['ETag']) && str_starts_with($h['Cache-Control'], 'public'), 'ETag + Cache-Control');
        [$st, $b2, , $res] = $call($e, 'GET', "/v1/public/prayer-times?city=mekke&day=$day", null, null, ['if-none-match' => $h['ETag']]);
        same(304, $st, 'aynı ETag => 304');
        same('', $res->raw, '304 gövdesiz');
        same(304, $call($e, 'GET', "/v1/public/prayer-times?city=mekke&day=$day", null, null, ['if-none-match' => 'W/' . $h['ETag'] . ', "x"'])[0], 'zayıf/liste');
        // Güncelleme ETag'i değiştirir.
        $call($e, 'PUT', '/v1/admin/prayer-times', ['items' => [['city' => 'mekke', 'day' => $day, 'imsak' => '05:02']]], $w['super']['tok']);
        same(200, $call($e, 'GET', "/v1/public/prayer-times?city=mekke&day=$day", null, null, ['if-none-match' => $h['ETag']])[0], 'değişince 200');
        same(400, $call($e, 'GET', '/v1/public/prayer-times?from=2031-01-01&to=2033-01-01')[0], '400 günden uzun');
        same(400, $call($e, 'GET', '/v1/public/prayer-times?day=2031-02-30')[0], 'geçersiz gün');
        // Bootstrap aynı tabloyu okur (kısmi kayıt bozmaz).
        same(403, $call($e, 'DELETE', "/v1/admin/prayer-times/mekke/$day", null, $w['yon']['tok'])[0]);
        same(200, $call($e, 'DELETE', "/v1/admin/prayer-times/mekke/$day", null, $w['super']['tok'])[0]);
        same([], $call($e, 'GET', "/v1/public/prayer-times?city=mekke&day=$day")[1]['items']);
        ok((int)$e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'content_update' AND target_type = 'prayer_times' AND target_id = ?", ["mekke/$day"]) >= 2, 'denetim');
    });

    // ================================================================ content/{path}
    test('P2 content: oturumlu okur, süper yazar; merge; rt olayı', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $path = 'cuma';
        same(401, $call($e, 'GET', "/v1/content/$path")[0], 'girişsiz okuyamaz (signedIn)');
        foreach (['yon', 'aa', 'mis'] as $who) {
            same(403, $call($e, 'PUT', "/v1/content/$path", ['data' => ['mekke' => ['imam' => 'x']]], $w[$who]['tok'])[0], "yazma: $who");
        }
        $seq = (int)$e->db->value('SELECT COALESCE(max(seq), 0) FROM rt_events');
        same(200, $call($e, 'PUT', "/v1/content/$path", ['data' => ['mekke' => ['imam' => 'Sudais']]], $w['super']['tok'])[0]);
        [$st, $b] = $call($e, 'PUT', "/v1/content/$path", ['data' => ['medine' => ['imam' => 'Huzeyfi']], 'merge' => true], $w['super']['tok']);
        same(200, $st);
        same(['mekke' => ['imam' => 'Sudais'], 'medine' => ['imam' => 'Huzeyfi']], $b['data'], 'merge');
        same('content_updated', $e->db->value("SELECT tur FROM rt_events WHERE seq > ? AND kanal = 'content:cuma' LIMIT 1", [$seq]));
        [$st, $b, $h] = $call($e, 'GET', "/v1/content/$path", null, $w['mis']['tok']);
        same(200, $st);
        same('Huzeyfi', $b['data']['medine']['imam']);
        ok(str_starts_with($h['Cache-Control'], 'private'), 'oturumlu içerik private');
        same(304, $call($e, 'GET', "/v1/content/$path", null, $w['mis']['tok'], ['if-none-match' => $h['ETag']])[0]);
        [$st, $b] = $call($e, 'GET', '/v1/content/yok_' . random_int(1, 99999), null, $w['mis']['tok']);
        same(200, $st);
        same(null, $b['data'], 'olmayan belge');
        same(404, $call($e, 'GET', '/v1/content/BÜYÜK', null, $w['mis']['tok'])[0], 'geçersiz yol');
        same(400, $call($e, 'PUT', "/v1/content/$path", ['data' => [1, 2]], $w['super']['tok'])[0], 'liste değil nesne');
        // rt kanalı: content:cuma oturumlu herkese açık.
        [, $p] = $call($e, 'GET', '/v1/rt/poll?k=content:cuma&since=' . $seq, null, $w['mis']['tok']);
        ok(count($p['events']) >= 2, 'content kanalında olaylar');
    });

    // ================================================================ paketler
    test('P2 paketler: herkes okur, süper yazar; doğrulama', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $doc = ['sira' => 2, 'aktif' => true, 'ad' => ['tr' => 'Umre', 'en' => 'Umrah'], 'fiyat' => 349.99, 'para' => 'TRY',
            'maddeler' => [['tr' => 'Telsiz'], 'Hatim'], 'sure_gun' => 30, 'magaza_urun' => ['android' => 'umre_30']];
        same(403, $call($e, 'PUT', '/v1/admin/paketler/umre', $doc, $w['yon']['tok'])[0], 'yönetici yazamaz');
        same(403, $call($e, 'PUT', '/v1/admin/paketler/umre', $doc, $w['mis']['tok'])[0]);
        [$st, $b] = $call($e, 'PUT', '/v1/admin/paketler/umre', $doc, $w['super']['tok']);
        same(200, $st);
        same(349.99, $b['paket']['fiyat']);
        same(404, $call($e, 'PUT', '/v1/admin/paketler/vip', $doc, $w['super']['tok'])[0], 'bilinmeyen paket');
        same(400, $call($e, 'PUT', '/v1/admin/paketler/aile', ['para' => 'EUR'] + $doc, $w['super']['tok'])[0], 'para');
        same(400, $call($e, 'PUT', '/v1/admin/paketler/aile', ['maddeler' => []] + $doc, $w['super']['tok'])[0], 'madde sayısı');
        same(400, $call($e, 'PUT', '/v1/admin/paketler/aile', ['ad' => ['de' => 'x']] + $doc, $w['super']['tok'])[0], 'dil');
        same(400, $call($e, 'PUT', '/v1/admin/paketler/aile', ['demo_seed' => true] + $doc, $w['super']['tok'])[0], 'bilinmeyen alan');
        $eksik = $doc;
        unset($eksik['fiyat']);
        same(400, $call($e, 'PUT', '/v1/admin/paketler/aile', $eksik, $w['super']['tok'])[0], 'zorunlu alan');
        [$st, $b, $h] = $call($e, 'GET', '/v1/public/paketler');
        same(200, $st);
        $umre = array_values(array_filter($b['items'], static fn($x) => $x['id'] === 'umre'))[0];
        same('Umrah', $umre['ad']['en']);
        same(304, $call($e, 'GET', '/v1/public/paketler', null, null, ['if-none-match' => $h['ETag']])[0]);
        same(403, $call($e, 'DELETE', '/v1/admin/paketler/umre', null, $w['yon']['tok'])[0]);
        same(200, $call($e, 'DELETE', '/v1/admin/paketler/umre', null, $w['super']['tok'])[0]);
    });

    // ================================================================ rehber_* ve site_icerik
    test('P2 rehber-mekanlar/notlar/ai + site-icerik: genel admin yazar', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $id = 'mekan_' . bin2hex(random_bytes(3)) . 'x';
        same(403, $call($e, 'PUT', "/v1/admin/rehber-mekanlar/$id", ['durum' => 'aktif'], $w['aa']['tok'])[0], 'acente admini');
        same(403, $call($e, 'PUT', "/v1/admin/rehber-mekanlar/$id", ['durum' => 'aktif'], $w['des']['tok'])[0], 'destek');
        [$st, $b] = $call($e, 'PUT', "/v1/admin/rehber-mekanlar/$id", ['veri' => ['ad' => ['tr' => 'Uhud']], 'sira' => 3, 'yeni' => true], $w['yon']['tok']);
        same(200, $st, 'yönetici');
        same(3, $b['mekan']['sira']);
        [$st, $b] = $call($e, 'PUT', "/v1/admin/rehber-mekanlar/$id", ['durum' => 'gizli'], $w['yon']['tok']);
        same('gizli', $b['mekan']['durum'], 'kısmi güncelleme');
        same(3, $b['mekan']['sira'], 'diğer alan korunur');
        same('Uhud', $b['mekan']['veri']['ad']['tr']);
        same(400, $call($e, 'PUT', "/v1/admin/rehber-mekanlar/$id", ['sira' => 0], $w['yon']['tok'])[0], 'sira');
        same(400, $call($e, 'PUT', "/v1/admin/rehber-mekanlar/$id", ['updated_at' => 'x'], $w['yon']['tok'])[0], 'imza alanları sunucuda');
        same(404, $call($e, 'PUT', '/v1/admin/rehber-mekanlar/Kotu-Id', ['sira' => 1], $w['yon']['tok'])[0], 'kimlik');
        [$st, $b, $h] = $call($e, 'GET', '/v1/public/rehber-mekanlar');
        same(200, $st);
        ok(in_array($id, array_column($b['items'], 'id'), true));
        same(304, $call($e, 'GET', '/v1/public/rehber-mekanlar', null, null, ['if-none-match' => $h['ETag']])[0]);

        // notlar (yalnız genel admin; okuma da)
        same(403, $call($e, 'GET', '/v1/admin/rehber-notlari', null, $w['aa']['tok'])[0]);
        same(200, $call($e, 'PUT', "/v1/admin/rehber-notlari/$id", ['not' => 'Sabah erken'], $w['super']['tok'])[0]);
        same('Sabah erken', array_column($call($e, 'GET', '/v1/admin/rehber-notlari', null, $w['yon']['tok'])[1]['items'], 'not', 'id')[$id]);
        // yapay zekâ istekleri
        same(403, $call($e, 'POST', '/v1/admin/rehber-ai-istekleri', ['ad' => 'Kuba'], $w['mis']['tok'])[0]);
        [$st, $b] = $call($e, 'POST', '/v1/admin/rehber-ai-istekleri', ['ad' => 'Kuba', 'ipucu' => 'Medine'], $w['yon']['tok']);
        same(201, $st);
        same('bekliyor', $b['istek']['durum']);
        same(400, $call($e, 'POST', '/v1/admin/rehber-ai-istekleri', ['ad' => 'K', 'durum' => 'tamam'], $w['yon']['tok'])[0], 'durum istemciden yazılamaz');
        same(200, $call($e, 'DELETE', '/v1/admin/rehber-ai-istekleri/' . $b['istek']['id'], null, $w['yon']['tok'])[0]);

        // site_icerik
        $sayfa = 'sss_' . random_int(1, 999999);
        same(403, $call($e, 'PUT', "/v1/admin/site-icerik/$sayfa", ['tr' => ['baslik' => 'x']], $w['aa']['tok'])[0]);
        [$st, $b] = $call($e, 'PUT', "/v1/admin/site-icerik/$sayfa", ['tr' => ['baslik' => 'SSS'], 'istendi' => true, 'not' => 'yayınla'], $w['yon']['tok']);
        same(200, $st);
        ok($b['sayfa']['istendi_at'] !== null, 'yayın isteği zamanı sunucuda');
        same('SSS', $call($e, 'GET', "/v1/public/site-icerik/$sayfa")[1]['sayfa']['tr']['baslik']);
        same(404, $call($e, 'GET', '/v1/public/site-icerik/yok_' . random_int(1, 99999))[0]);
        same(403, $call($e, 'DELETE', "/v1/admin/site-icerik/$sayfa", null, $w['yon']['tok'])[0], 'silme yalnız süper');
        same(200, $call($e, 'DELETE', "/v1/admin/site-icerik/$sayfa", null, $w['super']['tok'])[0]);
        same(200, $call($e, 'DELETE', "/v1/admin/rehber-mekanlar/$id", null, $w['yon']['tok'])[0]);
    });

    // ================================================================ cami
    test('P2 cami: herkes okur, genel admin yazar; öneri akışı (oluştur, listele, uygula)', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $cid = 'node_' . random_int(1, 999999999);
        $bilgi = ['cami_adi' => 'Mescid', 'lat' => 41.0, 'lng' => 29.0, 'vakif_adi' => 'Vakıf', 'vakif_iban' => 'TR000000000000000000000000', 'ozellikler' => ['otopark' => true]];
        [$st, $b] = $call($e, 'GET', "/v1/cami/$cid");
        same(200, $st, 'girişsiz okuma');
        same(null, $b['bilgi']);
        foreach (['aa', 'mis', 'des'] as $who) {
            same(403, $call($e, 'PUT', "/v1/cami/$cid", $bilgi, $w[$who]['tok'])[0], "yazma: $who");
        }
        same(200, $call($e, 'PUT', "/v1/cami/$cid", $bilgi, $w['yon']['tok'])[0]);
        same(400, $call($e, 'PUT', "/v1/cami/$cid", ['vakif_iban' => str_repeat('1', 35)] + $bilgi, $w['yon']['tok'])[0], 'IBAN uzunluğu');
        same(400, $call($e, 'PUT', "/v1/cami/$cid", ['lat' => 'x'] + $bilgi, $w['yon']['tok'])[0], 'koordinat');
        same(400, $call($e, 'PUT', "/v1/cami/$cid", ['updated_by' => 'x'] + $bilgi, $w['yon']['tok'])[0], 'updated_by sunucuda');
        $oz = [];
        for ($i = 0; $i < 11; $i++) {
            $oz["o$i"] = true;
        }
        same(400, $call($e, 'PUT', "/v1/cami/$cid", ['ozellikler' => $oz] + $bilgi, $w['yon']['tok'])[0], 'en çok 10 özellik');
        [$st, $b, $h] = $call($e, 'GET', "/v1/cami/$cid");
        same('Vakıf', $b['bilgi']['vakif_adi']);
        same(true, $b['bilgi']['ozellikler']['otopark']);
        same(304, $call($e, 'GET', "/v1/cami/$cid", null, null, ['if-none-match' => $h['ETag']])[0]);

        // Öneri
        same(401, $call($e, 'POST', "/v1/cami/$cid/oneriler", $bilgi)[0], 'girişsiz öneremez');
        [$st, $b] = $call($e, 'POST', "/v1/cami/$cid/oneriler", ['vakif_adi' => 'Yeni Vakıf'] + $bilgi, $w['mis']['tok']);
        same(201, $st, 'misafir önerir');
        $oid = $b['oneri']['id'];
        same($w['mis']['id'], $b['oneri']['uid']);
        same(403, $call($e, 'GET', "/v1/cami/$cid/oneriler", null, $w['mis']['tok'])[0], 'misafir öneri listesini göremez');
        [$st, $b] = $call($e, 'GET', "/v1/cami/$cid/oneriler", null, $w['yon']['tok']);
        same([$oid], array_column($b['items'], 'id'));
        same(403, $call($e, 'POST', "/v1/cami-oneriler/$oid/apply", null, $w['mis']['tok'])[0]);
        [$st, $b] = $call($e, 'POST', "/v1/cami-oneriler/$oid/apply", null, $w['super']['tok']);
        same(200, $st, 'uygula');
        same('Yeni Vakıf', $b['bilgi']['vakif_adi']);
        same(null, $e->db->value('SELECT 1 FROM cami_bilgi_onerileri WHERE id = ?', [$oid]), 'öneri silindi');
        same(404, $call($e, 'POST', "/v1/cami-oneriler/$oid/apply", null, $w['super']['tok'])[0], 'ikinci kez');
        $oid2 = $call($e, 'POST', "/v1/cami/$cid/oneriler", $bilgi, $w['reh']['tok'])[1]['oneri']['id'];
        same(403, $call($e, 'DELETE', "/v1/cami-oneriler/$oid2", null, $w['aa']['tok'])[0]);
        same(200, $call($e, 'DELETE', "/v1/cami-oneriler/$oid2", null, $w['yon']['tok'])[0]);
        same(403, $call($e, 'DELETE', "/v1/cami/$cid", null, $w['aa']['tok'])[0]);
        same(200, $call($e, 'DELETE', "/v1/cami/$cid", null, $w['yon']['tok'])[0]);
        same(null, $call($e, 'GET', "/v1/cami/$cid")[1]['bilgi']);
    });

    // ================================================================ platform_settings
    test('P2 settings: app herkese açık; eposta HQ; diğerleri süper+muhasebe; yazma süper', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        same(200, $call($e, 'PUT', '/v1/admin/settings/app', ['data' => ['maintenance_mode' => false, 'min_build' => 5]], $w['super']['tok'])[0]);
        same(200, $call($e, 'PUT', '/v1/admin/settings/finance', ['data' => ['komisyon' => 5]], $w['super']['tok'])[0]);
        same(200, $call($e, 'PUT', '/v1/admin/settings/eposta', ['data' => ['servis' => 'x']], $w['super']['tok'])[0]);
        foreach (['yon', 'muh', 'aa', 'des'] as $who) {
            same(403, $call($e, 'PUT', '/v1/admin/settings/app', ['data' => []], $w[$who]['tok'])[0], "yazma: $who");
        }
        [$st, $b, $h] = $call($e, 'GET', '/v1/public/settings/app');
        same(200, $st);
        same(5, $b['data']['min_build']);
        same(304, $call($e, 'GET', '/v1/public/settings/app', null, null, ['if-none-match' => $h['ETag']])[0]);
        $matris = [
            'finance' => ['super' => 200, 'muh' => 200, 'yon' => 403, 'des' => 403, 'mis' => 403],
            'eposta' => ['super' => 200, 'muh' => 200, 'yon' => 200, 'des' => 200, 'aa' => 403, 'mis' => 403],
            'app' => ['mis' => 200, 'aa' => 200],
        ];
        foreach ($matris as $id => $roles) {
            foreach ($roles as $who => $exp) {
                same($exp, $call($e, 'GET', "/v1/settings/$id", null, $w[$who]['tok'])[0], "okuma $id: $who");
            }
        }
        [, $b] = $call($e, 'PUT', '/v1/admin/settings/app', ['data' => ['support_phone' => '0850'], 'merge' => true], $w['super']['tok']);
        $got = $b['data'];
        ksort($got);
        same(['maintenance_mode' => false, 'min_build' => 5, 'support_phone' => '0850'], $got, 'merge');
        // Bootstrap aynı belgeyi verir.
        same('0850', $call($e, 'GET', '/v1/me/bootstrap', null, $w['mis']['tok'])[1]['settings_app']['support_phone']);
        // Hassas yazma: eski oturum yeniden giriş ister.
        $e->clock->advance(1000);
        same(401, $call($e, 'PUT', '/v1/admin/settings/app', ['data' => []], $w['super']['tok'])[0], 'reauth');
    });

    // ================================================================ dosyalar
    test('P2 files: yükleme yetkisi, tür denetimi, açık/özel okuma, ETag, silme', function () use ($call, $world) {
        $dir = sys_get_temp_dir() . '/umre_p2_files_' . bin2hex(random_bytes(4));
        $GLOBALS['TMPDIRS'][] = $dir;
        $w = $world(['files_dir' => $dir]);
        $e = $w['e'];
        // 1x1 PNG
        $png = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
        $up = function (string $tok, string $kind, string $bytes) use ($e, $dir): array {
            $tmp = tempnam(sys_get_temp_dir(), 'p2f');
            file_put_contents($tmp, $bytes);
            $r = $e->api->handle(new Request('POST', '/v1/files', ['authorization' => 'Bearer ' . $tok, 'content-type' => 'multipart/form-data; boundary=x'],
                '', '9.9.9.9', true, ['kind' => $kind], ['file' => ['name' => 'a', 'type' => 'image/png', 'tmp_name' => $tmp, 'error' => UPLOAD_ERR_OK, 'size' => strlen($bytes)]]));
            @unlink($tmp);
            return [$r->status, $r->body];
        };
        same(403, $up($w['aa']['tok'], 'rehber_gorsel', $png)[0], 'acente admini rehber görseli yükleyemez');
        same(403, $up($w['mis']['tok'], 'diger', $png)[0], 'misafir');
        same(400, $up($w['yon']['tok'], 'avatar', $png)[0], 'tür');
        same(415, $up($w['yon']['tok'], 'rehber_gorsel', '<?php echo 1;')[0], 'görsel değil');
        same(415, $up($w['yon']['tok'], 'rehber_gorsel', "%PDF-1.4\n")[0], 'görselde PDF yok');
        [$st, $b] = $up($w['yon']['tok'], 'rehber_gorsel', $png);
        same(201, $st, 'yönetici rehber görseli');
        same('image/png', $b['file']['mime']);
        same(1, $b['file']['width']);
        $fid = $b['file']['id'];
        [$st, $b] = $up($w['des']['tok'], 'lead_belge', "%PDF-1.4\n%%EOF");
        same(201, $st, 'destek belge');
        $pdf = $b['file']['id'];

        [$st, , $h, $res] = $call($e, 'GET', "/v1/files/$fid");
        same(200, $st, 'açık dosya girişsiz');
        same($png, $res->raw);
        same('image/png', $h['Content-Type']);
        same(304, $call($e, 'GET', "/v1/files/$fid", null, null, ['if-none-match' => $h['ETag']])[0]);
        same(401, $call($e, 'GET', "/v1/files/$pdf")[0], 'özel dosya girişsiz');
        same(404, $call($e, 'GET', "/v1/files/$pdf", null, $w['mis']['tok'])[0], 'başkası göremez');
        same(200, $call($e, 'GET', "/v1/files/$pdf", null, $w['yon']['tok'])[0], 'HQ görür');

        // Rehber görseli kaydı + kullanımda silme engeli.
        $mekan = 'mk_' . bin2hex(random_bytes(3)) . 'z';
        $call($e, 'PUT', "/v1/admin/rehber-mekanlar/$mekan", ['sira' => 1], $w['yon']['tok']);
        $gid = 'g' . bin2hex(random_bytes(6));
        same(400, $call($e, 'POST', '/v1/admin/rehber-gorseller', ['id' => $gid, 'mekan_id' => $mekan, 'file_id' => $pdf, 'en' => 1, 'boy' => 1], $w['yon']['tok'])[0], 'PDF görsel olamaz');
        same(201, $call($e, 'POST', '/v1/admin/rehber-gorseller', ['id' => $gid, 'mekan_id' => $mekan, 'file_id' => $fid, 'en' => 1, 'boy' => 1], $w['yon']['tok'])[0]);
        same(409, $call($e, 'POST', '/v1/admin/rehber-gorseller', ['id' => $gid, 'mekan_id' => $mekan, 'file_id' => $fid, 'en' => 1, 'boy' => 1], $w['yon']['tok'])[0], 'aynı kimlik');
        [, $b] = $call($e, 'GET', "/v1/public/rehber-gorseller?mekan_id=$mekan");
        same(['/v1/files/' . $fid], array_column($b['items'], 'url'));
        same(409, $call($e, 'DELETE', "/v1/files/$fid", null, $w['yon']['tok'])[0], 'kullanımdaki dosya');
        same(200, $call($e, 'DELETE', "/v1/admin/rehber-gorseller/$gid", null, $w['yon']['tok'])[0]);
        same(404, $call($e, 'DELETE', "/v1/files/$fid", null, $w['aa']['tok'])[0], 'sahibi değil');
        same(200, $call($e, 'DELETE', "/v1/files/$fid", null, $w['yon']['tok'])[0]);
        same(404, $call($e, 'GET', "/v1/files/$fid")[0]);
    });
};
