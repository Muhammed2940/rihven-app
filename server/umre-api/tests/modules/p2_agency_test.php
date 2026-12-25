<?php
declare(strict_types=1);

// P2: duyurular, etkinlikler, döviz. firestore.rules genel /{col}/{id} kuralı için rol × işlem.

namespace UmreApi\Tests;

return static function (): void {
    /** pgCall + sorgu dizesi (PgKit::call yolu olduğu gibi eşler). @return array{0:int,1:array<string,mixed>,2:array<string,string>} */
    $call = static function (PgEnv $e, string $method, string $url, ?array $body = null, ?string $tok = null, array $headers = []): array {
        $u = parse_url($url);
        parse_str($u['query'] ?? '', $qs);
        $h = $headers + (in_array($method, ['POST', 'PATCH', 'PUT'], true) ? ['content-type' => 'application/json'] : []);
        if ($tok !== null) {
            $h['authorization'] = 'Bearer ' . $tok;
        }
        $r = $e->api->handle(new \UmreApi\Request($method, (string)$u['path'], $h, $body === null ? '' : (string)json_encode($body), '9.9.9.9', true, [], [], $qs));
        return [$r->status, $r->body, $r->headers];
    };

    /**
     * Ortak dünya: iki acente, iki sefer, her rol için oturum.
     * @return array<string,mixed>
     */
    $world = static function (): array {
        $e = pgEnv();
        $ag = pgAgency($e);
        $ag2 = pgAgency($e);
        $t1 = uniq('tr');
        $t2 = uniq('tr');
        $tx = uniq('tr');
        $e->db->exec("INSERT INTO trips (id, agency_id, name, location) VALUES (?, ?, 'Mekke', 'mekke'), (?, ?, 'Medine', 'medine'), (?, ?, 'Diğer', 'mekke')",
            [$t1, $ag, $t2, $ag, $tx, $ag2]);
        $ip = 0;
        $login = static function (string $type, ?string $agency, array $extra = []) use ($e, &$ip): array {
            $u = pgUser($e, $type, $agency, $extra);
            $ip++;
            [$st, $b] = pgLogin($e, $u['login_id'], $u['secret'], '10.2.0.' . $ip);
            same(200, $st, "giriş $type");
            return ['id' => $u['id'], 'tok' => $b['access_token']];
        };
        $w = [
            'e' => $e, 'ag' => $ag, 'ag2' => $ag2, 't1' => $t1, 't2' => $t2, 'tx' => $tx,
            'super' => $login('super_admin', null),
            'yon' => $login('yonetici', null),
            'aa' => $login('acente_admin', $ag),
            'aa2' => $login('acente_admin', $ag2),
            'reh' => $login('rehber', $ag),
            'mis' => $login('misafir', $ag, ['mekke_seferi_id' => $t1]),
            'mis2' => $login('misafir', $ag, ['mekke_seferi_id' => $t2]),
            'des' => $login('destek', null),
            'muh' => $login('muhasebe', null),
        ];
        $e->db->exec('INSERT INTO trip_managers (id, trip_id, user_id, agency_id) VALUES (?, ?, ?, ?)', [$t1 . '_' . $w['reh']['id'], $t1, $w['reh']['id'], $ag]);
        return $w;
    };

    $ids = static fn(array $b): array => array_map(static fn(array $x) => $x['id'], $b['items'] ?? []);

    // ================================================================ duyurular
    test('P2 notifications: oluşturma yetki matrisi (sameAgency + rehberTripDoc)', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $body = fn(array $o = []) => $o + ['agency_id' => $w['ag'], 'title' => 'Başlık', 'message' => 'Mesaj'];
        foreach (['super' => 201, 'yon' => 201, 'aa' => 201, 'aa2' => 403, 'reh' => 403, 'mis' => 403, 'des' => 403, 'muh' => 403] as $who => $exp) {
            same($exp, pgCall($e, 'POST', '/v1/notifications', $body(), $w[$who]['tok'])[0], "genel duyuru: $who");
        }
        // Rehber: yalnız atandığı sefere.
        same(201, pgCall($e, 'POST', '/v1/notifications', $body(['trip_id' => $w['t1']]), $w['reh']['tok'])[0], 'rehber kendi seferi');
        same(403, pgCall($e, 'POST', '/v1/notifications', $body(['trip_id' => $w['t2']]), $w['reh']['tok'])[0], 'rehber başka sefer');
        same(403, pgCall($e, 'POST', '/v1/notifications', $body(['trip_id' => $w['t1'], 'target_user_ids' => [$w['mis']['id']]]), $w['reh']['tok'])[0], 'rehber kişi hedefi');
        // Başka acentenin seferi / bilinmeyen alan / boş başlık.
        same(400, pgCall($e, 'POST', '/v1/notifications', $body(['trip_id' => $w['tx']]), $w['aa']['tok'])[0], 'başka acentenin seferi');
        same(400, pgCall($e, 'POST', '/v1/notifications', $body(['user_token' => 'x']), $w['aa']['tok'])[0], 'bilinmeyen alan');
        same(400, pgCall($e, 'POST', '/v1/notifications', $body(['title' => '  ']), $w['aa']['tok'])[0], 'boş başlık');
        same(400, pgCall($e, 'POST', '/v1/notifications', $body(['target_user_ids' => [$w['des']['id']]]), $w['aa']['tok'])[0], 'acente dışı hedef');
        same(401, pgCall($e, 'POST', '/v1/notifications', $body())[0], 'girişsiz');
    });

    test('P2 notifications: kayıt + push_outbox + rt_events tek işlemde', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $seq0 = (int)$e->db->value('SELECT COALESCE(max(seq), 0) FROM rt_events');
        [$st, $b] = pgCall($e, 'POST', '/v1/notifications', ['agency_id' => $w['ag'], 'title' => 'Otobüs', 'message' => '08:00', 'trip_id' => $w['t1']], $w['aa']['tok']);
        same(201, $st);
        $id = $b['id'];
        $po = $e->db->one("SELECT target_kind, target, title, data::text AS data FROM push_outbox WHERE data->>'ref_id' = ?", [$id]);
        same('topic', $po['target_kind']);
        same('trip_' . $w['t1'], $po['target']);
        same('Otobüs', $po['title']);
        $kanallar = array_column($e->db->all('SELECT kanal FROM rt_events WHERE seq > ? AND ref_id = ? ORDER BY seq', [$seq0, $id]), 'kanal');
        same(['trip:' . $w['t1'], 'agency:' . $w['ag']], $kanallar, 'trip + agency kanalı');
        // Genel duyuru: agency_<id> konusu.
        [, $b] = pgCall($e, 'POST', '/v1/notifications', ['agency_id' => $w['ag'], 'title' => 'Genel', 'message' => 'm'], $w['aa']['tok']);
        same('agency_' . $w['ag'], $e->db->value("SELECT target FROM push_outbox WHERE data->>'ref_id' = ?", [$b['id']]));
        // Kişi hedefli: kişi başına bir kayıt ve 'user' hedefi.
        [$st, $b] = pgCall($e, 'POST', '/v1/notifications', ['agency_id' => $w['ag'], 'title' => 'Kişisel', 'message' => 'm',
            'target_user_ids' => [$w['mis']['id'], $w['mis2']['id']]], $w['aa']['tok']);
        same(201, $st);
        same(2, count($b['items']));
        same(['user'], array_values(array_unique(array_column($e->db->all("SELECT target_kind FROM push_outbox WHERE title = 'Kişisel' AND created_by = ?", [$w['aa']['id']]), 'target_kind'))));
        // rt/poll: misafir kendi user: kanalında olayı görür.
        $since = (int)$e->db->value('SELECT max(seq) FROM rt_events') - 10;
        [, $p] = $call($e, 'GET', '/v1/rt/poll?k=user:' . $w['mis']['id'] . '&since=' . $since, null, $w['mis']['tok']);
        ok(in_array('notification_created', array_column($p['events'], 'tur'), true), 'rt olayı');
    });

    test('P2 notifications: okuma kapsamı (misafir kendi seferi + kendisi, rehber, başka acente)', function () use ($call, $world, $ids) {
        $w = $world();
        $e = $w['e'];
        $mk = function (array $o) use ($e, $w): string {
            [$st, $b] = pgCall($e, 'POST', '/v1/notifications', $o + ['agency_id' => $w['ag'], 'title' => 'T', 'message' => 'M'], $w['aa']['tok']);
            same(201, $st);
            return $b['id'];
        };
        $gen = $mk([]);
        $n1 = $mk(['trip_id' => $w['t1']]);
        $n2 = $mk(['trip_id' => $w['t2']]);
        $kisi = $mk(['target_user_ids' => [$w['mis2']['id']]]);
        [$st, $b] = $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'], null, $w['mis']['tok']);
        same(200, $st);
        same([$n1, $gen], $ids($b), 'misafir (t1): genel + t1');
        [, $b] = $call($e, 'GET', '/v1/notifications', null, $w['mis2']['tok']);
        same([$kisi, $n2, $gen], $ids($b), 'misafir2 (t2): kişisel + t2 + genel');
        [, $b] = $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'], null, $w['aa']['tok']);
        same(4, count($b['items']), 'acente admini hepsi');
        [, $b] = $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'] . '&trip_id=' . $w['t1'], null, $w['reh']['tok']);
        same([$n1], $ids($b), 'rehber sefer süzgeci');
        [, $b] = $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'], null, $w['reh']['tok']);
        ok(!in_array($kisi, $ids($b), true), 'rehber başkasının kişisel duyurusunu görmez');
        same(403, $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'], null, $w['aa2']['tok'])[0], 'başka acente admini');
        same(403, $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'], null, $w['des']['tok'])[0], 'acentesiz destek');
        same(200, $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'], null, $w['yon']['tok'])[0], 'yönetici');
        [, $b] = $call($e, 'GET', '/v1/notifications?limit=2', null, $w['super']['tok']);
        same(2, count($b['items']), 'süper: tüm acenteler, limit');
        same(400, $call($e, 'GET', '/v1/notifications?limit=0', null, $w['aa']['tok'])[0], 'limit 0');
        same(400, $call($e, 'GET', '/v1/notifications?cursor=@@', null, $w['aa']['tok'])[0], 'bozuk imleç');
    });

    test('P2 notifications: imleçle sayfalama (aynı saniyede kayıtlar atlanmaz)', function () use ($call, $world, $ids) {
        $w = $world();
        $e = $w['e'];
        $want = [];
        for ($i = 0; $i < 5; $i++) {
            $want[] = pgCall($e, 'POST', '/v1/notifications', ['agency_id' => $w['ag'], 'title' => "S$i", 'message' => 'm'], $w['aa']['tok'])[1]['id'];
        }
        $got = [];
        $cur = '';
        for ($page = 0; $page < 5; $page++) {
            [$st, $b] = $call($e, 'GET', '/v1/notifications?agency_id=' . $w['ag'] . '&limit=2' . ($cur === '' ? '' : '&cursor=' . $cur), null, $w['aa']['tok']);
            same(200, $st);
            $got = [...$got, ...$ids($b)];
            if ($b['next_cursor'] === null) {
                break;
            }
            $cur = $b['next_cursor'];
        }
        same(array_reverse($want), $got);
    });

    test('P2 notifications: silme (sameAgency), başka acente 404', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $id = pgCall($e, 'POST', '/v1/notifications', ['agency_id' => $w['ag'], 'title' => 'x', 'message' => 'y', 'trip_id' => $w['t1']], $w['reh']['tok'])[1]['id'];
        same(404, pgCall($e, 'DELETE', '/v1/notifications/' . $id, null, $w['aa2']['tok'])[0], 'başka acente');
        same(403, pgCall($e, 'DELETE', '/v1/notifications/' . $id, null, $w['reh']['tok'])[0], 'rehber silemez');
        same(403, pgCall($e, 'DELETE', '/v1/notifications/' . $id, null, $w['mis']['tok'])[0], 'misafir');
        same(200, pgCall($e, 'DELETE', '/v1/notifications/' . $id, null, $w['aa']['tok'])[0], 'acente admini');
        same(404, pgCall($e, 'DELETE', '/v1/notifications/' . $id, null, $w['yon']['tok'])[0], 'zaten silindi');
        same(null, $e->db->value('SELECT 1 FROM notifications WHERE id = ?', [$id]));
    });

    // ================================================================ etkinlikler
    test('P2 events: oluşturma/düzenleme/silme yetki matrisi', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        $ev = fn(array $o = []) => $o + ['agency_id' => $w['ag'], 'title' => 'Tavaf', 'date' => '2026-12-26T06:00:00Z', 'time' => '09:00', 'duration' => 60];
        foreach (['super' => 201, 'yon' => 201, 'aa' => 201, 'aa2' => 403, 'reh' => 403, 'mis' => 403, 'des' => 403] as $who => $exp) {
            same($exp, pgCall($e, 'POST', '/v1/events', $ev(), $w[$who]['tok'])[0], "acente geneli: $who");
        }
        [$st, $b] = pgCall($e, 'POST', '/v1/events', $ev(['trip_id' => $w['t1']]), $w['reh']['tok']);
        same(201, $st, 'rehber kendi seferi');
        same(60, $b['event']['duration']);
        same('2026-12-26T06:00:00Z', $b['event']['date']);
        $rid = $b['id'];
        same(403, pgCall($e, 'POST', '/v1/events', $ev(['trip_id' => $w['t2']]), $w['reh']['tok'])[0], 'rehber başka sefer');
        same(400, pgCall($e, 'POST', '/v1/events', $ev(['date' => 'yarın']), $w['aa']['tok'])[0], 'tarih');
        same(400, pgCall($e, 'POST', '/v1/events', $ev(['time' => '25:00']), $w['aa']['tok'])[0], 'saat');
        same(400, pgCall($e, 'POST', '/v1/events', $ev(['created_at' => 'x']), $w['aa']['tok'])[0], 'bilinmeyen alan');

        // Rehber kendi seferinin etkinliğini düzenler; başka sefere taşıyamaz.
        same(200, pgCall($e, 'PATCH', '/v1/events/' . $rid, ['title' => 'Say'], $w['reh']['tok'])[0], 'rehber düzenler');
        same(403, pgCall($e, 'PATCH', '/v1/events/' . $rid, ['trip_id' => $w['t2']], $w['reh']['tok'])[0], 'rehber başka sefere taşıyamaz');
        same(403, pgCall($e, 'PATCH', '/v1/events/' . $rid, ['title' => 'x'], $w['mis']['tok'])[0], 'misafir');
        same(404, pgCall($e, 'PATCH', '/v1/events/' . $rid, ['title' => 'x'], $w['aa2']['tok'])[0], 'başka acente');
        [$st, $b] = pgCall($e, 'PATCH', '/v1/events/' . $rid, ['trip_id' => $w['t2'], 'duration' => '90', 'description' => 'Açıklama'], $w['aa']['tok']);
        same(200, $st, 'acente admini taşır');
        same($w['t2'], $b['event']['trip_id']);
        same(90, $b['event']['duration']);
        same(403, pgCall($e, 'DELETE', '/v1/events/' . $rid, null, $w['reh']['tok'])[0], 'rehber artık atanmadığı seferde silemez');
        same(400, pgCall($e, 'PATCH', '/v1/events/' . $rid, ['trip_id' => $w['tx']], $w['super']['tok'])[0], 'başka acentenin seferi');
        same(200, pgCall($e, 'DELETE', '/v1/events/' . $rid, null, $w['aa']['tok'])[0]);
        same(404, pgCall($e, 'DELETE', '/v1/events/' . $rid, null, $w['aa']['tok'])[0]);
    });

    test('P2 events: okuma kapsamı ve tarih süzgeci', function () use ($call, $world, $ids) {
        $w = $world();
        $e = $w['e'];
        $mk = function (array $o) use ($e, $w): string {
            [$st, $b] = pgCall($e, 'POST', '/v1/events', $o + ['agency_id' => $w['ag'], 'title' => 'E'], $w['aa']['tok']);
            same(201, $st);
            return $b['id'];
        };
        $g = $mk(['date' => '2026-12-26T05:00:00Z', 'time' => '08:00']);
        $a = $mk(['date' => '2026-12-26T05:00:00Z', 'time' => '07:00', 'trip_id' => $w['t1']]);
        $b2 = $mk(['date' => '2026-12-27T05:00:00Z', 'trip_id' => $w['t2']]);
        [$st, $b] = $call($e, 'GET', '/v1/events?agency_id=' . $w['ag'], null, $w['mis']['tok']);
        same(200, $st);
        same([$a, $g, $b2], $ids($b), 'misafir acentenin tümü, tarih+saat sıralı');
        [, $b] = $call($e, 'GET', '/v1/events?agency_id=' . $w['ag'], null, $w['reh']['tok']);
        same([$a, $g], $ids($b), 'rehber: atandığı sefer + acente geneli');
        [, $b] = $call($e, 'GET', '/v1/events?agency_id=' . $w['ag'] . '&from=2026-12-27T00:00:00Z&to=2026-12-28T00:00:00Z', null, $w['aa']['tok']);
        same([$b2], $ids($b), 'tarih aralığı');
        [, $b] = $call($e, 'GET', '/v1/events?agency_id=' . $w['ag'] . '&trip_id=' . $w['t1'] . ',' . $w['t2'], null, $w['aa']['tok']);
        same([$a, $b2], $ids($b), 'sefer listesi');
        same(403, $call($e, 'GET', '/v1/events?agency_id=' . $w['ag'], null, $w['aa2']['tok'])[0], 'başka acente');
        same(400, $call($e, 'GET', '/v1/events?from=dun', null, $w['aa']['tok'])[0], 'bozuk tarih');
    });

    // ================================================================ döviz
    test('P2 currencies: rol matrisi, çakışma, okuma', function () use ($call, $world) {
        $w = $world();
        $e = $w['e'];
        foreach (['super' => 201, 'aa' => 201, 'aa2' => 403, 'reh' => 403, 'mis' => 403, 'muh' => 403] as $who => $exp) {
            $name = 'USD' . $who;
            same($exp, pgCall($e, 'POST', '/v1/currencies', ['agency_id' => $w['ag'], 'name' => $name, 'value' => '3,75', 'emoji' => '💵'], $w[$who]['tok'])[0], "oluşturma: $who");
        }
        [$st, $b] = pgCall($e, 'POST', '/v1/currencies', ['agency_id' => $w['ag'], 'name' => 'EUR', 'value' => 4.1], $w['yon']['tok']);
        same(201, $st);
        same(4.1, $b['currency']['value']);
        $cid = $b['id'];
        same(409, pgCall($e, 'POST', '/v1/currencies', ['agency_id' => $w['ag'], 'name' => 'EUR', 'value' => 1], $w['aa']['tok'])[0], 'aynı ad');
        same(400, pgCall($e, 'POST', '/v1/currencies', ['agency_id' => $w['ag'], 'name' => 'X', 'value' => -1], $w['aa']['tok'])[0], 'negatif');
        same(400, pgCall($e, 'POST', '/v1/currencies', ['agency_id' => $w['ag'], 'name' => 'X', 'value' => 'abc'], $w['aa']['tok'])[0], 'metin');
        foreach (['mis' => 200, 'reh' => 200, 'aa' => 200, 'yon' => 200, 'aa2' => 403, 'des' => 403] as $who => $exp) {
            same($exp, $call($e, 'GET', '/v1/currencies?agency_id=' . $w['ag'], null, $w[$who]['tok'])[0], "okuma: $who");
        }
        [, $b] = $call($e, 'GET', '/v1/currencies', null, $w['mis']['tok']);
        same(['EUR', 'USDaa', 'USDsuper'], array_column($b['items'], 'name'), 'ada göre sıralı, kendi acentesi');
        same(3.75, $b['items'][1]['value']);
        [$st, $b] = pgCall($e, 'PATCH', '/v1/currencies/' . $cid, ['value' => '4.2500'], $w['aa']['tok']);
        same(200, $st);
        same(4.25, $b['currency']['value']);
        same(409, pgCall($e, 'PATCH', '/v1/currencies/' . $cid, ['name' => 'USDaa'], $w['aa']['tok'])[0], 'ad çakışması');
        same(404, pgCall($e, 'PATCH', '/v1/currencies/' . $cid, ['value' => 1], $w['aa2']['tok'])[0], 'başka acente');
        same(403, pgCall($e, 'DELETE', '/v1/currencies/' . $cid, null, $w['mis']['tok'])[0], 'misafir silemez');
        $seq = (int)$e->db->value('SELECT max(seq) FROM rt_events');
        same(200, pgCall($e, 'DELETE', '/v1/currencies/' . $cid, null, $w['aa']['tok'])[0]);
        same('currency_deleted', $e->db->value('SELECT tur FROM rt_events WHERE seq > ? AND kanal = ?', [$seq, 'agency:' . $w['ag']]));
    });
};
