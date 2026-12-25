<?php
declare(strict_types=1);

// P4 Toplu Hatim: firestore.rules "TOPLU HATİM" + tool/rules-test/hatim_rules.test.mjs davranışları.

namespace UmreApi\Tests;

use UmreApi\Request;

return static function (): void {
    /** Doğrudan erişim jetonu (giriş hız sınırına takılmadan). */
    $tok = static fn(PgEnv $e, array $u): string => $e->api->services()->tokens()->issue($u['id'], 'pin', 1, 'p4-' . $u['id'], $e->clock->now());
    $get = static function (PgEnv $e, string $path, array $query, string $t): array {
        $r = $e->api->handle(new Request('GET', $path, ['authorization' => 'Bearer ' . $t], '', '9.9.9.9', true, [], [], $query));
        return [$r->status, $r->body];
    };
    $mk = static function (PgEnv $e, string $t, array $over = []) {
        [$st, $b] = pgCall($e, 'POST', '/v1/hatim', $over + ['name' => 'Hatim ' . uniq('g'), 'niyet' => 'Şifa', 'unit' => 'cuz', 'is_public' => false], $t);
        same(201, $st, 'grup oluştu: ' . json_encode($b));
        $e->clock->advance(61); // oluşturma hız sınırı
        return $b['group'];
    };
    $post = static fn(PgEnv $e, string $path, string $t, ?array $body = null) => pgCall($e, 'POST', $path, $body, $t);

    test('P4 hatim: oluşturma doğrulama, esnaf yasak, 60 sn sınırı, alan beyaz listesi', function () use ($tok) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $m = pgUser($e, 'misafir', $ag);
        $t = $tok($e, $m);
        same(400, pgCall($e, 'POST', '/v1/hatim', ['name' => 'ab', 'unit' => 'cuz'], $t)[0], 'kısa ad');
        same(400, pgCall($e, 'POST', '/v1/hatim', ['name' => 'Grup adı', 'unit' => 'ayet'], $t)[0], 'birim');
        same(400, pgCall($e, 'POST', '/v1/hatim', ['name' => 'Grup adı', 'unit' => 'cuz', 'members' => ['x']], $t)[0], 'bilinmeyen alan');
        same(400, pgCall($e, 'POST', '/v1/hatim', ['name' => 'Grup adı', 'unit' => 'cuz', 'niyet' => str_repeat('a', 301)], $t)[0], 'uzun niyet');
        [$st, $b] = pgCall($e, 'POST', '/v1/hatim', ['name' => '  Aile hatmi  ', 'unit' => 'sayfa', 'is_public' => true, 'deadline' => '2027-02-01T00:00:00Z'], $t);
        same(201, $st);
        $g = $b['group'];
        same('Aile hatmi', $g['name']);
        same(604, $g['total']);
        same([$m['id']], $g['members']);
        same(1, $g['member_count']);
        same($ag, $g['agency_id']);
        same('create', $g['last_event']['type']);
        same('2027-02-01T00:00:00Z', $g['deadline']);
        same(429, pgCall($e, 'POST', '/v1/hatim', ['name' => 'İkinci grup', 'unit' => 'cuz'], $t)[0], '60 sn dolmadan ikinci grup');
        $e->clock->advance(61);
        same(201, pgCall($e, 'POST', '/v1/hatim', ['name' => 'İkinci grup', 'unit' => 'cuz'], $t)[0]);
        $shop = uniq('shop');
        $e->db->exec('INSERT INTO shops (id, name) VALUES (?, ?)', [$shop, 'Dükkan']);
        $es = pgUser($e, 'esnaf', null, ['shop_id' => $shop]);
        same(403, pgCall($e, 'POST', '/v1/hatim', ['name' => 'Esnaf grubu', 'unit' => 'cuz'], $tok($e, $es))[0], 'esnaf grup açamaz');
    });

    test('P4 hatim: okuma yetkisi (açık, aynı acente, üye, global, destek) ve listeler', function () use ($tok, $get, $mk) {
        $e = pgEnv();
        $agA = pgAgency($e);
        $agB = pgAgency($e);
        $o = pgUser($e, 'misafir', $agA);
        $a2 = pgUser($e, 'misafir', $agA);
        $b1 = pgUser($e, 'misafir', $agB);
        $aaB = pgUser($e, 'acente_admin', $agB);
        $glob = pgUser($e, 'yonetici');
        $des = pgUser($e, 'destek');
        $mu = pgUser($e, 'muhasebe');
        $priv = $mk($e, $tok($e, $o));
        $pub = $mk($e, $tok($e, $o), ['is_public' => true]);
        same(200, $get($e, '/v1/hatim/' . $priv['id'], [], $tok($e, $a2))[0], 'aynı acente');
        same(404, $get($e, '/v1/hatim/' . $priv['id'], [], $tok($e, $b1))[0], 'başka acente özel grup: 404');
        same(404, $get($e, '/v1/hatim/' . $priv['id'], [], $tok($e, $aaB))[0], 'başka acentenin admini de okuyamaz');
        same(404, $get($e, '/v1/hatim/' . $priv['id'], [], $tok($e, $mu))[0], 'muhasebe okuyamaz');
        same(200, $get($e, '/v1/hatim/' . $priv['id'], [], $tok($e, $glob))[0], 'genel yönetici');
        same(200, $get($e, '/v1/hatim/' . $priv['id'], [], $tok($e, $des))[0], 'destek');
        same(200, $get($e, '/v1/hatim/' . $pub['id'], [], $tok($e, $b1))[0], 'açık grup herkese');
        same(404, $get($e, '/v1/hatim/' . $priv['id'] . '/parts', [], $tok($e, $b1))[0], 'parçalar da gizli');
        same(401, pgCall($e, 'GET', '/v1/hatim/' . $pub['id'])[0]);
        $ids = static fn(array $r): array => array_column($r[1]['items'], 'id');
        $mine = $ids($get($e, '/v1/hatim', ['scope' => 'mine'], $tok($e, $o)));
        ok(in_array($priv['id'], $mine, true) && in_array($pub['id'], $mine, true), 'mine');
        ok(in_array($pub['id'], $ids($get($e, '/v1/hatim', ['scope' => 'public'], $tok($e, $b1))), true), 'public');
        ok(!in_array($priv['id'], $ids($get($e, '/v1/hatim', ['scope' => 'public'], $tok($e, $b1))), true), 'özel grup public listede yok');
        ok(in_array($priv['id'], $ids($get($e, '/v1/hatim', ['scope' => 'agency'], $tok($e, $a2))), true), 'agency');
        same([], $ids($get($e, '/v1/hatim', ['scope' => 'mine'], $tok($e, $b1))));
        ok(!in_array($priv['id'], $ids($get($e, '/v1/hatim', ['scope' => 'agency'], $tok($e, $b1))), true), 'başka acentenin listesi');
        $sup = pgUser($e, 'super_admin');
        ok(in_array($priv['id'], $ids($get($e, '/v1/hatim', ['scope' => 'all'], $tok($e, $sup))), true), 'süper admin tüm gruplar');
        same(403, $get($e, '/v1/hatim', ['scope' => 'all'], $tok($e, $glob))[0], 'scope=all yalnız süper admin');
        same(400, $get($e, '/v1/hatim', ['scope' => 'hepsi'], $tok($e, $o))[0]);
    });

    test('P4 hatim: katıl/ayrıl, 30 sn yeniden katılma, sahip ayrılamaz, dolu grup', function () use ($tok, $mk, $post) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $agB = pgAgency($e);
        $o = pgUser($e, 'misafir', $ag);
        $m = pgUser($e, 'misafir', $ag);
        $b = pgUser($e, 'misafir', $agB);
        $g = $mk($e, $tok($e, $o));
        same(404, $post($e, "/v1/hatim/{$g['id']}/join", $tok($e, $b))[0], 'başka acente özel gruba katılamaz');
        [$st, $r] = $post($e, "/v1/hatim/{$g['id']}/join", $tok($e, $m));
        same(200, $st);
        same(2, $r['group']['member_count']);
        same('join', $r['group']['last_event']['type']);
        same(200, $post($e, "/v1/hatim/{$g['id']}/join", $tok($e, $m))[0], 'tekrar katıl: güvenli');
        same(2, $e->db->value('SELECT member_count FROM hatim_groups WHERE id = ?', [$g['id']]), 'sayaç iki kez artmaz');
        same(403, $post($e, "/v1/hatim/{$g['id']}/leave", $tok($e, $o))[0], 'sahip ayrılamaz');
        same(200, $post($e, "/v1/hatim/{$g['id']}/leave", $tok($e, $m))[0]);
        same(409, $post($e, "/v1/hatim/{$g['id']}/join", $tok($e, $m))[0], '30 sn dolmadan yeniden katılamaz');
        $e->clock->advance(31);
        same(200, $post($e, "/v1/hatim/{$g['id']}/join", $tok($e, $m))[0]);
        $e->db->exec('UPDATE hatim_groups SET member_count = 200 WHERE id = ?', [$g['id']]);
        $pub = $mk($e, $tok($e, $o), ['is_public' => true]);
        same(200, $post($e, "/v1/hatim/{$pub['id']}/join", $tok($e, $b))[0], 'açık gruba başka acenteden katılım');
        $e->db->exec('UPDATE hatim_groups SET member_count = 200 WHERE id = ?', [$pub['id']]);
        $c = pgUser($e, 'misafir', $agB);
        same(409, $post($e, "/v1/hatim/{$pub['id']}/join", $tok($e, $c))[0], 'dolu grup');
    });

    test('P4 hatim: parça al/bırak/bitir kuralları (kota, 60 sn, sahiplik, bitmiş parça)', function () use ($tok, $mk, $post, $get) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $o = pgUser($e, 'misafir', $ag);
        $m = pgUser($e, 'misafir', $ag);
        $x = pgUser($e, 'misafir', $ag);
        $g = $mk($e, $tok($e, $o));
        $gid = $g['id'];
        same(403, $post($e, "/v1/hatim/$gid/parts/1/take", $tok($e, $m))[0], 'üye olmayan alamaz');
        $post($e, "/v1/hatim/$gid/join", $tok($e, $m));
        $post($e, "/v1/hatim/$gid/join", $tok($e, $x));
        same(400, $post($e, "/v1/hatim/$gid/parts/0/take", $tok($e, $m))[0]);
        same(400, $post($e, "/v1/hatim/$gid/parts/31/take", $tok($e, $m))[0], 'cüzde 30 parça');
        [$st, $r] = $post($e, "/v1/hatim/$gid/parts/1/take", $tok($e, $m));
        same(200, $st);
        same(['id' => '1_1', 'n' => 1, 'round' => 1, 'uid' => $m['id'], 'name' => 'Ad ' . $m['id'], 'status' => 'taken'], array_intersect_key($r['part'], array_flip(['id', 'n', 'round', 'uid', 'name', 'status'])));
        same(409, $post($e, "/v1/hatim/$gid/parts/1/take", $tok($e, $x))[0], 'alınmış parça');
        same(200, $post($e, "/v1/hatim/$gid/parts/2/take", $tok($e, $m))[0]);
        same(200, $post($e, "/v1/hatim/$gid/parts/3/take", $tok($e, $m))[0]);
        [$st, $r] = $post($e, "/v1/hatim/$gid/parts/4/take", $tok($e, $m));
        same([409, 'quota_exceeded'], [$st, $r['error']], 'cüz kotası 3');
        [, $gr] = $get($e, "/v1/hatim/$gid", [], $tok($e, $m));
        same([$m['id'] => 3], $gr['group']['holds']);
        same('take', $gr['group']['last_event']['type']);
        same(3, $gr['group']['last_event']['unit']);
        [$st, $r] = $post($e, "/v1/hatim/$gid/parts/1/done", $tok($e, $m));
        same([409, 'too_soon'], [$st, $r['error']], '60 sn dolmadan bitirilemez');
        same(403, $post($e, "/v1/hatim/$gid/parts/1/done", $tok($e, $x))[0], 'başkasının parçası');
        same(403, $post($e, "/v1/hatim/$gid/parts/9/done", $tok($e, $m))[0], 'alınmamış parça');
        same(403, $post($e, "/v1/hatim/$gid/parts/2/release", $tok($e, $x))[0], 'üye başkasının parçasını bırakamaz');
        $e->clock->advance(60);
        [$st, $r] = $post($e, "/v1/hatim/$gid/parts/1/done", $tok($e, $m));
        same(200, $st);
        same('done', $r['part']['status']);
        same(409, $post($e, "/v1/hatim/$gid/parts/1/done", $tok($e, $m))[0], 'bitmiş parça ikinci kez sayılmaz');
        same(409, $post($e, "/v1/hatim/$gid/parts/1/release", $tok($e, $o))[0], 'bitmiş parça bırakılamaz');
        same(409, $post($e, "/v1/hatim/$gid/parts/1/take", $tok($e, $x))[0], 'bitmiş parça yeniden alınamaz');
        same(200, $post($e, "/v1/hatim/$gid/parts/2/release", $tok($e, $o))[0], 'grup sahibi bırakır');
        same(200, $post($e, "/v1/hatim/$gid/parts/2/release", $tok($e, $o))[0], 'boş parçayı bırakmak güvenli');
        [, $gr] = $get($e, "/v1/hatim/$gid", [], $tok($e, $m));
        same(1, $gr['group']['done_count']);
        same([$m['id'] => 1], $gr['group']['holds'], 'bitir ve bırak kotayı düşürür');
        same(200, $post($e, "/v1/hatim/$gid/parts/4/take", $tok($e, $m))[0], 'kota boşaldı');
        [, $parts] = $get($e, "/v1/hatim/$gid/parts", [], $tok($e, $x));
        same([1, 3, 4], array_column($parts['items'], 'n'));
        // Ayrılan üye kotasını korur; ayrıyken bitiremez.
        same(200, $post($e, "/v1/hatim/$gid/leave", $tok($e, $m))[0]);
        $e->clock->advance(61);
        same(403, $post($e, "/v1/hatim/$gid/parts/3/done", $tok($e, $m))[0], 'ayrılan üye bitiremez');
        same(3 - 1, (int)$e->db->value('SELECT holds FROM hatim_members WHERE group_id = ? AND user_id = ?', [$gid, $m['id']]));
    });

    test('P4 hatim: tamamlanma, yeni tur, üye çıkarma, silme yetkisi', function () use ($tok, $mk, $post, $get) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $o = pgUser($e, 'misafir', $ag);
        $m = pgUser($e, 'misafir', $ag);
        $aa = pgUser($e, 'acente_admin', $ag);
        $aaB = pgUser($e, 'acente_admin', pgAgency($e));
        $g = $mk($e, $tok($e, $o));
        $gid = $g['id'];
        $post($e, "/v1/hatim/$gid/join", $tok($e, $m));
        $e->db->exec('UPDATE hatim_groups SET done_count = 29 WHERE id = ?', [$gid]);
        same(200, $post($e, "/v1/hatim/$gid/parts/30/take", $tok($e, $m))[0]);
        same(409, $post($e, "/v1/hatim/$gid/new-round", $tok($e, $o))[0], 'tamamlanmadan yeni tur yok');
        $e->clock->advance(61);
        same(200, $post($e, "/v1/hatim/$gid/parts/30/done", $tok($e, $m))[0]);
        [, $gr] = $get($e, "/v1/hatim/$gid", [], $tok($e, $m));
        same(['completed', 30, 'completed'], [$gr['group']['status'], $gr['group']['done_count'], $gr['group']['last_event']['type']]);
        ok($gr['group']['completed_at'] !== null);
        same(409, $post($e, "/v1/hatim/$gid/parts/5/take", $tok($e, $m))[0], 'tamamlanmış turda parça alınmaz');
        same(403, $post($e, "/v1/hatim/$gid/new-round", $tok($e, $m))[0], 'üye yeni tur başlatamaz');
        [$st, $r] = $post($e, "/v1/hatim/$gid/new-round", $tok($e, $o));
        same(200, $st);
        same([2, 0, 'active', null, 'new_round', 2], [$r['group']['round'], $r['group']['done_count'], $r['group']['status'], $r['group']['completed_at'], $r['group']['last_event']['type'], $r['group']['last_event']['round']]);
        same(200, $post($e, "/v1/hatim/$gid/parts/30/take", $tok($e, $m))[0], 'yeni turda aynı parça yeniden alınır');
        same(200, $post($e, "/v1/hatim/$gid/parts/7/take", $tok($e, $m))[0]);
        same(403, $post($e, "/v1/hatim/$gid/kick/{$o['id']}", $tok($e, $m))[0], 'üye çıkaramaz');
        same(403, $post($e, "/v1/hatim/$gid/kick/{$o['id']}", $tok($e, $o))[0], 'sahip çıkarılamaz');
        same(403, $post($e, "/v1/hatim/$gid/kick/{$m['id']}", $tok($e, $aa))[0], 'acente admini çıkaramaz (yalnız sahip/global)');
        [$st, $r] = $post($e, "/v1/hatim/$gid/kick/{$m['id']}", $tok($e, $o));
        same(200, $st);
        same([$o['id']], $r['group']['members']);
        same([], (array)$r['group']['holds']);
        same(0, (int)$e->db->value("SELECT count(*) FROM hatim_parts WHERE group_id = ? AND round = 2 AND status = 'taken'", [$gid]), 'çıkarılanın parçaları boşaldı');
        same(30, (int)$e->db->value('SELECT count(*) FROM hatim_parts WHERE group_id = ? AND round = 1', [$gid]) + 29, 'önceki turun bitmiş parçası korunur');
        same(404, pgCall($e, 'DELETE', "/v1/hatim/$gid", null, $tok($e, $aaB))[0], 'başka acentenin admini göremez bile');
        same(403, pgCall($e, 'DELETE', "/v1/hatim/$gid", null, $tok($e, $m))[0], 'üye olmayan aynı acenteden misafir silemez');
        same(200, pgCall($e, 'DELETE', "/v1/hatim/$gid", null, $tok($e, $aa))[0], 'kendi acentesinin admini siler');
        same(0, (int)$e->db->value('SELECT count(*) FROM hatim_parts WHERE group_id = ?', [$gid]));
        same(404, $get($e, "/v1/hatim/$gid", [], $tok($e, $o))[0]);
    });

    test('P4 hatim: düzenleme yalnız sahip; şikâyet', function () use ($tok, $mk) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $o = pgUser($e, 'misafir', $ag);
        $m = pgUser($e, 'misafir', $ag);
        $g = $mk($e, $tok($e, $o), ['deadline' => '2027-03-01T00:00:00Z']);
        same(403, pgCall($e, 'PATCH', "/v1/hatim/{$g['id']}", ['name' => 'Yeni ad'], $tok($e, $m))[0]);
        same(400, pgCall($e, 'PATCH', "/v1/hatim/{$g['id']}", ['round' => 5], $tok($e, $o))[0], 'sayaç alanı düzenlenemez');
        [$st, $r] = pgCall($e, 'PATCH', "/v1/hatim/{$g['id']}", ['name' => 'Yeni ad', 'is_public' => true, 'deadline' => null], $tok($e, $o));
        same(200, $st);
        same(['Yeni ad', true, null], [$r['group']['name'], $r['group']['is_public'], $r['group']['deadline']]);
        $rep = ['type' => 'hatim_group', 'target_id' => $g['id'], 'target_name' => 'Yeni ad', 'target_owner_uid' => $o['id'], 'reason' => 'uygunsuz', 'note' => ' kötü '];
        same(201, pgCall($e, 'POST', '/v1/reports', $rep, $tok($e, $m))[0]);
        same('kötü', $e->db->value('SELECT note FROM reports WHERE target_id = ? AND reporter_uid = ?', [$g['id'], $m['id']]));
        same(400, pgCall($e, 'POST', '/v1/reports', ['reason' => 'kufur'] + $rep, $tok($e, $m))[0]);
        same(400, pgCall($e, 'POST', '/v1/reports', ['type' => 'user'] + $rep, $tok($e, $m))[0]);
        same(400, pgCall($e, 'POST', '/v1/reports', $rep + ['reporter_uid' => $o['id']], $tok($e, $m))[0], 'başkası adına şikâyet alanı yok');
        same(401, pgCall($e, 'POST', '/v1/reports', $rep)[0]);
    });

    test('P4 hatim yarışı: 10 kişi aynı parçayı aynı anda alır -> tek kişi; kota kayıpsız', function () use ($tok, $mk, $post) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $o = pgUser($e, 'misafir', $ag);
        $g = $mk($e, $tok($e, $o));
        $users = [];
        for ($i = 0; $i < 10; $i++) {
            $u = pgUser($e, 'misafir', $ag);
            $post($e, "/v1/hatim/{$g['id']}/join", $tok($e, $u));
            $users[] = $tok($e, $u);
        }
        $res = parallel(10, fn(int $i) => ['method' => 'POST', 'path' => "/v1/hatim/{$g['id']}/parts/5/take", 'body' => null, 'token' => $users[$i]], pgCfg(), $e->clock->now());
        $codes = array_count_values(array_column($res, 'status'));
        same([200 => 1, 409 => 9], [200 => $codes[200] ?? 0, 409 => $codes[409] ?? 0], 'tek başarı: ' . json_encode($codes));
        same(1, (int)$e->db->value('SELECT count(*) FROM hatim_parts WHERE group_id = ?', [$g['id']]));
        same(1, (int)$e->db->value('SELECT sum(holds) FROM hatim_members WHERE group_id = ?', [$g['id']]), 'kota yalnız kazanan için arttı');
    });

    test('P4 hatim yarışı: aynı parçaya 8 paralel "bitirdim" -> bir kez sayılır; farklı parçalar kayıpsız', function () use ($tok, $mk, $post) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $o = pgUser($e, 'misafir', $ag);
        $g = $mk($e, $tok($e, $o), ['unit' => 'sayfa']);
        $to = $tok($e, $o);
        foreach ([1, 2, 3, 4, 5, 6] as $n) {
            same(200, $post($e, "/v1/hatim/{$g['id']}/parts/$n/take", $to)[0]);
        }
        $e->clock->advance(61);
        $to = $tok($e, $o);
        $res = parallel(8, fn(int $i) => ['method' => 'POST', 'path' => "/v1/hatim/{$g['id']}/parts/1/done", 'body' => null, 'token' => $to], pgCfg(), $e->clock->now());
        same(1, count(array_filter($res, static fn($r) => $r['status'] === 200)), 'tek sayım: ' . json_encode(array_column($res, 'status')));
        same(1, (int)$e->db->value('SELECT done_count FROM hatim_groups WHERE id = ?', [$g['id']]));
        $res = parallel(5, fn(int $i) => ['method' => 'POST', 'path' => "/v1/hatim/{$g['id']}/parts/" . ($i + 2) . '/done', 'body' => null, 'token' => $to], pgCfg(), $e->clock->now());
        same([200, 200, 200, 200, 200], array_column($res, 'status'));
        same(6, (int)$e->db->value('SELECT done_count FROM hatim_groups WHERE id = ?', [$g['id']]), 'paralel farklı parçalar kayıpsız sayılır');
        same(0, (int)$e->db->value('SELECT holds FROM hatim_members WHERE group_id = ? AND user_id = ?', [$g['id'], $o['id']]));
    });

    test('P4 hatim gerçek zaman: hatim:<id> üyeye/okuyabilene açık, başkasına kapalı; liste kanalı', function () use ($tok, $mk, $post, $get) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $o = pgUser($e, 'misafir', $ag);
        $m = pgUser($e, 'misafir', $ag);
        $b = pgUser($e, 'misafir', pgAgency($e));
        $g = $mk($e, $tok($e, $o));
        $k = "hatim:{$g['id']},user:{$m['id']}";
        $cur = $get($e, '/v1/rt/poll', ['k' => $k, 'since' => '0'], $tok($e, $m))[1]['next'];
        $post($e, "/v1/hatim/{$g['id']}/join", $tok($e, $m));
        $post($e, "/v1/hatim/{$g['id']}/parts/3/take", $tok($e, $m));
        [, $r] = $get($e, '/v1/rt/poll', ['k' => $k, 'since' => (string)$cur], $tok($e, $m));
        $mNext = $r['next'];
        $turs = array_column($r['events'], 'tur');
        ok(in_array('hatim_updated', $turs, true) && in_array('hatim_part', $turs, true) && in_array('hatim_list', $turs, true), json_encode($turs));
        [, $r] = $get($e, '/v1/rt/poll', ['k' => "hatim:{$g['id']}", 'since' => (string)$cur], $tok($e, $b));
        same([], $r['events'], 'başka acente özel grubun kanalını dinleyemez');
        // Silinince üyeler kişisel kanaldan haber alır.
        $cur = $mNext;
        pgCall($e, 'DELETE', "/v1/hatim/{$g['id']}", null, $tok($e, $o));
        [, $r] = $get($e, '/v1/rt/poll', ['k' => $k, 'since' => (string)$cur], $tok($e, $m));
        same(['hatim_list'], array_column($r['events'], 'tur'));
    });
};
