<?php
declare(strict_types=1);

// P5 konum + SOS: database.rules.json (locations, personal_locations, sos_relay, sos_pubs) ve firestore.rules
// (sos_alerts, agency_secrets) için rol × işlem matrisi, toplu gönderim, saklama, gerçek zaman kanalları, yarış.

namespace UmreApi\Tests;

use UmreApi\Db;
use UmreApi\Maintenance;
use UmreApi\Modules\Location\LocationService;
use UmreApi\Request;

/** P5 senaryosu: iki acente, her rolden kişi. Jeton her çağrıda saat neyse onunla üretilir. */
final class P5World
{
    public PgEnv $e;
    public string $A;
    public string $B;
    /** @var array<string,string> */
    public array $u = [];
    /** @var array<string,string> ad => amr */
    public array $amr = [];
    public string $tripA;
    public string $tripA2;
    public string $tripB;

    public function tok(string $who): string
    {
        $s = $this->e->api->services();
        $uid = $this->u[$who] ?? $who;
        return $s->tokens()->issue($uid, $this->amr[$who] ?? 'password', $s->authState()->gen($uid), 'sid-' . $uid, $this->e->clock->now());
    }

    /** @return array{0:int,1:array<string,mixed>,2:array<string,string>} */
    public function call(?string $who, string $method, string $path, ?array $body = null, array $query = [], array $headers = []): array
    {
        $h = $headers + (in_array($method, ['POST', 'PATCH', 'PUT'], true) ? ['content-type' => 'application/json'] : []);
        if ($who !== null) {
            $h['authorization'] = 'Bearer ' . $this->tok($who);
        }
        $r = $this->e->api->handle(new Request($method, $path, $h, $body === null ? '' : (string)json_encode($body), '9.9.9.9', true, [], [], $query));
        return [$r->status, $r->body, $r->headers];
    }

    public function now(): int
    {
        return $this->e->clock->now();
    }

    public function tick(int $sec): void
    {
        $this->e->clock->set($this->e->clock->now() + $sec);
    }
}

function p5World(array $cfg = []): P5World
{
    $w = new P5World();
    $e = $w->e = pgEnv($cfg + ['root_uid' => 'p5_root_' . bin2hex(random_bytes(3))]);
    $w->A = pgAgency($e);
    $w->B = pgAgency($e);
    $db = $e->db;
    $w->tripA = (string)$db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Mekke A', 'mekke') RETURNING id", [$w->A]);
    $w->tripA2 = (string)$db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Medine A', 'medine') RETURNING id", [$w->A]);
    $w->tripB = (string)$db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Mekke B', 'mekke') RETURNING id", [$w->B]);
    $mk = function (string $name, string $type, ?string $ag, array $extra = [], string $amr = 'password') use ($w, $e): void {
        $w->u[$name] = pgUser($e, $type, $ag, $extra + ['user_tc' => newTc()])['id'];
        $w->amr[$name] = $amr;
    };
    $mk('super', 'super_admin', null);
    $mk('yon', 'yonetici', null);
    $mk('aaA', 'acente_admin', $w->A);
    $mk('aaB', 'acente_admin', $w->B);
    $mk('rehA', 'rehber', $w->A);
    $mk('rehA2', 'rehber', $w->A);
    $mk('rehB', 'rehber', $w->B);
    $mk('misA', 'misafir', $w->A, ['mekke_seferi_id' => $w->tripA, 'user_tel' => '+905551112233'], 'pin');
    $mk('misA2', 'misafir', $w->A, [], 'pin');
    $mk('misA3', 'misafir', $w->A, [], 'pin');
    $mk('misB', 'misafir', $w->B, [], 'pin');
    $soc = ['account_kind' => 'bireysel', 'auth_provider' => 'google', 'login_id' => null];
    $mk('bir', 'misafir', null, $soc, 'google');
    $mk('birPaid', 'misafir', null, $soc, 'google');
    $mk('birA', 'misafir', $w->A, $soc, 'google');
    // Acentenin açtığı hacı Google oturumuyla: rol misafir, acente YOK.
    $w->u['misA_g'] = $w->u['misA'];
    $w->amr['misA_g'] = 'google';
    $db->exec('UPDATE users SET rehber_uid = ? WHERE id = ?', [$w->u['rehA2'], $w->u['misA2']]);
    $db->exec('INSERT INTO trip_managers (id, trip_id, user_id, agency_id) VALUES (?, ?, ?, ?)', [$w->tripA . '_' . $w->u['rehA'], $w->tripA, $w->u['rehA'], $w->A]);
    $db->exec("INSERT INTO entitlements (user_id, paket, status, paid_until, source) VALUES (?, 'aile', 'active', ?, 'admin')",
        [$w->u['birPaid'], Db::ts(PG_T0 + 20 * 86400)]);
    return $w;
}

/** @return array<string,mixed> tek nokta */
function p5pt(P5World $w, float $lat = 21.4225, float $lng = 39.8262, ?int $tMs = null, float $acc = 12.0): array
{
    return ['latitude' => $lat, 'longitude' => $lng, 'accuracy' => $acc, 'timestamp' => $tMs ?? $w->now() * 1000];
}

/** @param list<array<string,mixed>> $items @return list<string> */
function p5uids(P5World $w, array $items, string $key = 'uid'): array
{
    $flip = array_flip($w->u);
    unset($flip[$w->u['misA']]);
    $flip[$w->u['misA']] = 'misA';
    $out = array_map(static fn(array $i): string => $flip[$i[$key]] ?? $i[$key], $items);
    sort($out);
    return $out;
}

return static function (): void {
    test('P5 konum: yazma yetkisi, toplu gönderim, doğrulama, sıklık sınırı, saklama', function () {
        $w = p5World();
        // Yazma: acentesi olan herkes (acente konumu), acentesiz sosyal oturum (kişisel); acentesiz personel yazamaz.
        foreach (['misA', 'misA2', 'misA3', 'aaA', 'rehA', 'rehA2', 'misB', 'bir'] as $who) {
            [$st, $b] = $w->call($who, 'PUT', '/v1/locations/me', p5pt($w));
            same(200, $st, "yazma: $who " . json_encode($b));
            same(true, $b['updated'], "ilk nokta: $who");
        }
        same(403, $w->call('yon', 'PUT', '/v1/locations/me', p5pt($w))[0], 'acentesiz yönetici konum yazamaz');
        same(401, $w->call(null, 'PUT', '/v1/locations/me', p5pt($w))[0]);
        same(null, $w->e->db->value('SELECT agency_id FROM user_locations WHERE user_id = ?', [$w->u['bir']]), 'bireysel: kişisel konum');
        same($w->A, $w->e->db->value('SELECT agency_id FROM user_locations WHERE user_id = ?', [$w->u['misA']]));
        same('Ad ' . $w->u['misA'], $w->e->db->value('SELECT user_name FROM user_locations WHERE user_id = ?', [$w->u['misA']]), 'ad sunucudan');

        // Sıklık: 10 sn içinde ikinci gönderim 429.
        [$st, $b, $h] = $w->call('misA3', 'PUT', '/v1/locations/me', p5pt($w));
        same(429, $st);
        same('10', $h['Retry-After'] ?? null);
        $w->tick(11);
        // Toplu gönderim: sıra karışık gelir, en yenisi son konum olur; tekrar gönderimde çift nokta yok.
        $t = $w->now() * 1000;
        $pts = [p5pt($w, 21.41, 39.81, $t - 5000), p5pt($w, 21.43, 39.83, $t), p5pt($w, 21.42, 39.82, $t - 2000)];
        [$st, $b] = $w->call('misA3', 'PUT', '/v1/locations/me', ['points' => $pts]);
        same(200, $st, json_encode($b));
        same(3, $b['history_saved']);
        same(21.43, (float)$w->e->db->value('SELECT latitude FROM user_locations WHERE user_id = ?', [$w->u['misA3']]), 'en yeni nokta');
        $w->tick(11);
        [$st, $b] = $w->call('misA3', 'PUT', '/v1/locations/me', ['points' => $pts]);
        same([200, false, 0], [$st, $b['updated'], $b['history_saved']], 'aynı paket yinelendi: değişiklik yok');
        same(4, (int)$w->e->db->value('SELECT count(*) FROM location_history WHERE user_id = ?', [$w->u['misA3']]), '3 + ilk nokta');

        // Doğrulama.
        $w->tick(11);
        $bad = [
            'boş liste' => ['points' => []],
            '21 nokta' => ['points' => array_fill(0, 21, p5pt($w))],
            'enlem' => p5pt($w, 91.0),
            'boylam' => p5pt($w, 21.0, 181.0),
            'gelecek' => p5pt($w, 21.0, 39.0, ($w->now() + 301) * 1000),
            'zaman yok' => ['latitude' => 1.0, 'longitude' => 1.0],
            'metin' => ['latitude' => '21', 'longitude' => 39.0, 'timestamp' => $w->now() * 1000],
            'eksi doğruluk' => p5pt($w, 21.0, 39.0, null, -1.0),
        ];
        foreach ($bad as $n => $body) {
            same(400, $w->call('misA2', 'PUT', '/v1/locations/me', $body)[0], "geçersiz: $n");
        }
        // Saklama: 7 günden eski nokta geçmişe yazılmaz; kişinin eski geçmişi istek sırasında silinir (cron gerekmez).
        $w->e->db->exec('INSERT INTO location_history (user_id, agency_id, latitude, longitude, recorded_at) VALUES (?, ?, 1, 1, ?)',
            [$w->u['misA2'], $w->A, Db::ts($w->now() - 8 * 86400)]);
        [$st, $b] = $w->call('misA2', 'PUT', '/v1/locations/me', ['points' => [p5pt($w, 1.0, 1.0, ($w->now() - 8 * 86400) * 1000), p5pt($w)]]);
        same([200, 1], [$st, $b['history_saved']], 'eski nokta geçmişe yazılmadı');
        same(0, (int)$w->e->db->value('SELECT count(*) FROM location_history WHERE user_id = ? AND recorded_at < ?', [$w->u['misA2'], Db::ts($w->now() - 7 * 86400)]), 'eski geçmiş silindi');

        // location_history_days = 0: geçmiş tutulmaz.
        $w0 = p5World(['location_history_days' => 0, 'location_min_interval' => 0]);
        [$st, $b] = $w0->call('misA', 'PUT', '/v1/locations/me', ['points' => [p5pt($w0), p5pt($w0, 21.0, 39.0, $w0->now() * 1000 - 1000)]]);
        same([200, 0], [$st, $b['history_saved']]);
        same(0, (int)$w0->e->db->value('SELECT count(*) FROM location_history WHERE user_id = ?', [$w0->u['misA']]));
        same(200, $w0->call('misA', 'PUT', '/v1/locations/me', p5pt($w0))[0], 'location_min_interval = 0: sınır yok');

        // Paylaşımı durdurma.
        [$st, $b] = $w->call('misA3', 'DELETE', '/v1/locations/me', null, ['history' => '1']);
        same([200, true, 4], [$st, $b['deleted'], $b['history_deleted']]);
        same(404, $w->call('misA3', 'GET', '/v1/locations/' . $w->u['misA3'])[0], 'silindi');
        same([200, false], [$w->call('misA3', 'DELETE', '/v1/locations/me')[0], $w->call('misA3', 'DELETE', '/v1/locations/me')[1]['deleted']]);
    });

    test('P5 konum: okuma matrisi (acente geneli, personel, rehber ataması, kişisel), since ve geçmiş', function () {
        $w = p5World(['location_min_interval' => 0]);
        foreach (['misA', 'misA2', 'misA3', 'aaA', 'rehA', 'rehA2', 'misB', 'bir', 'birA'] as $who) {
            same(200, $w->call($who, 'PUT', '/v1/locations/me', p5pt($w))[0], $who);
        }
        $allA = ['aaA', 'birA', 'misA', 'misA2', 'misA3', 'rehA', 'rehA2'];
        $staffA = ['aaA', 'rehA', 'rehA2'];
        $cases = [
            ['aaA', [], $allA],
            ['aaA', ['agency_id' => 'B'], []],
            ['yon', ['agency_id' => 'A'], $allA],
            ['super', ['agency_id' => 'A'], $allA],
            ['rehA', [], [...$staffA, 'misA']],                 // atandığı sefer (tripA)
            ['rehA2', [], [...$staffA, 'misA2']],               // kişi bazlı rehber_uid
            ['misA', [], [...$staffA, 'misA']],                 // misafir: personel + kendisi
            ['birA', [], [...$staffA, 'birA']],                 // acenteye katılmış bireysel
            ['misB', [], ['misB']],
            ['bir', [], ['bir']],                               // kişisel: yalnız kendisi
            ['bir', ['agency_id' => 'A'], []],
            ['misA_g', [], ['misA']],                           // Google oturumu acentesiz: yalnız kendi kişisel kaydı yok
            ['aaA', ['trip_id' => 'TRIP'], ['misA', 'rehA']],  // sefer süzgeci: seferdekiler + sefer yöneticisi
        ];
        foreach ($cases as [$who, $q, $exp]) {
            if (($q['agency_id'] ?? null) !== null) {
                $q['agency_id'] = $q['agency_id'] === 'A' ? $w->A : $w->B;
            }
            if (isset($q['trip_id'])) {
                $q['trip_id'] = $w->tripA;
            }
            [$st, $b] = $w->call($who, 'GET', '/v1/locations', null, $q);
            same(200, $st, "$who " . json_encode($b));
            if ($who === 'misA_g') {
                same([], $b['items'], 'misA Google: acente konumu görünmez (kişisel kayıt yok)');
                continue;
            }
            sort($exp);
            same($exp, p5uids($w, $b['items']), "$who " . json_encode($q));
        }
        same(400, $w->call('yon', 'GET', '/v1/locations')[0], 'genel yönetici agency_id vermeli');
        same(400, $w->call('aaA', 'GET', '/v1/locations', null, ['since' => 'dün'])[0]);
        // Konum DTO'su.
        [, $b] = $w->call('aaA', 'GET', '/v1/locations/' . $w->u['misA']);
        same([21.4225, 39.8262, 12.0, $w->now() * 1000, 'misafir'], [$b['location']['latitude'], $b['location']['longitude'], $b['location']['accuracy'], $b['location']['timestamp'], $b['location']['user_type']]);

        // since: yalnız sonradan gelenler.
        [, $b] = $w->call('aaA', 'GET', '/v1/locations');
        $since = (string)$b['server_time'];
        same([], $w->call('aaA', 'GET', '/v1/locations', null, ['since' => $since])[1]['items']);
        $w->tick(15);
        $w->call('misA2', 'PUT', '/v1/locations/me', p5pt($w, 21.5, 39.9));
        same(['misA2'], p5uids($w, $w->call('aaA', 'GET', '/v1/locations', null, ['since' => $since])[1]['items']));

        // Tek kişi.
        $one = [
            ['misA', 'misA2', 404], ['misA', 'rehA', 200], ['misA', 'misA', 200], ['rehA', 'misA2', 404], ['rehA2', 'misA2', 200],
            ['rehA', 'misA', 200], ['aaB', 'misA', 404], ['rehB', 'aaA', 404], ['yon', 'misB', 200], ['misA', 'bir', 404], ['bir', 'bir', 200],
        ];
        foreach ($one as [$who, $target, $exp]) {
            same($exp, $w->call($who, 'GET', '/v1/locations/' . $w->u[$target])[0], "$who → $target");
        }
        // Ayrılan kişinin eski acente konumu görünmez.
        $w->e->db->exec('UPDATE users SET agency_id = NULL, user_type = ?, account_kind = ? WHERE id = ?', ['misafir', 'bireysel', $w->u['birA']]);
        ok(!in_array('birA', p5uids($w, $w->call('aaA', 'GET', '/v1/locations')[1]['items']), true), 'acenteden ayrılan görünmez');

        // Geçmiş: misafir personelin geçmişini göremez; rehber atandığını, acente admini acentesini görür.
        foreach ([['misA', 'rehA', 404], ['misA', 'misA', 200], ['rehA', 'misA', 200], ['rehA', 'misA2', 404], ['aaA', 'misA2', 200], ['aaB', 'misA2', 404]] as [$who, $target, $exp]) {
            same($exp, $w->call($who, 'GET', '/v1/locations/' . $w->u[$target] . '/history')[0], "geçmiş $who → $target");
        }
        [, $b] = $w->call('aaA', 'GET', '/v1/locations/' . $w->u['misA2'] . '/history', null, ['limit' => '1']);
        same(1, count($b['items']));
        same(21.5, $b['items'][0]['latitude'], 'en yeni önce');
        same(1, count($w->call('aaA', 'GET', '/v1/locations/' . $w->u['misA2'] . '/history', null, ['since' => $since])[1]['items']));
    });

    test('P5 konum ve SOS: gerçek zaman kanalları (konum:, sos:, sos_relay:) ve seyreltilmiş olay', function () {
        $w = p5World(['location_min_interval' => 0]);
        $s = $w->e->api->services();
        $ctx = fn(string $who) => $s->auth()->authenticate(new Request('GET', '/v1/me', ['authorization' => 'Bearer ' . $w->tok($who)], '', '9.9.9.9'));
        $m = [
            ['konum:A', ['aaA' => true, 'rehA' => true, 'yon' => true, 'super' => true, 'misA' => false, 'aaB' => false, 'rehB' => false, 'bir' => false]],
            ['sos:A', ['aaA' => true, 'rehA' => true, 'rehA2' => true, 'yon' => true, 'misA' => false, 'aaB' => false, 'rehB' => false, 'birA' => false]],
            ['sos_relay:0123456789abcdef', ['misA' => true, 'bir' => true, 'aaB' => true]],
            ['sos_relay:XYZ', ['misA' => false]],
        ];
        foreach ($m as [$k, $who]) {
            $k = str_replace(':A', ':' . $w->A, $k);
            foreach ($who as $n => $exp) {
                same($exp, $s->rtCan($ctx($n), $k), "$k $n");
            }
        }
        $cnt = fn(string $k, string $tur) => (int)$w->e->db->value('SELECT count(*) FROM rt_events WHERE kanal = ? AND tur = ?', [$k, $tur]);
        $w->call('misA', 'PUT', '/v1/locations/me', p5pt($w));
        $w->call('misA2', 'PUT', '/v1/locations/me', p5pt($w));
        same(1, $cnt('konum:' . $w->A, 'location.changed'), '10 sn içinde acente başına tek olay');
        same(0, $cnt('agency:' . $w->A, 'staff_location.changed'), 'misafir konumu agency: kanalına gitmez');
        $w->call('rehA', 'PUT', '/v1/locations/me', p5pt($w));
        same(1, $cnt('agency:' . $w->A, 'staff_location.changed'), 'personel konumu agency: kanalında (misafir personeli görür)');
        $w->tick(10);
        $w->call('misA3', 'PUT', '/v1/locations/me', p5pt($w));
        same(2, $cnt('konum:' . $w->A, 'location.changed'));
        $w->call('bir', 'PUT', '/v1/locations/me', p5pt($w));
        same(0, (int)$w->e->db->value("SELECT count(*) FROM rt_events WHERE kanal LIKE 'konum:%' AND ref_id IS NULL"), 'kişisel konum olay üretmez');
        // rt/poll üzerinden.
        [$st, $b] = $w->call('aaA', 'GET', '/v1/rt/poll', null, ['k' => 'konum:' . $w->A, 'since' => '1']);
        same(200, $st);
        ok(count($b['events']) >= 2, 'acente admini konum olaylarını alır');
        [, $b] = $w->call('misA', 'GET', '/v1/rt/poll', null, ['k' => 'konum:' . $w->A, 'since' => '1']);
        same([], $b['events'], 'misafir konum: kanalını dinleyemez');
    });

    test('P5 SOS: açma (yalnız acente misafiri), tek aktif uyarı, push kuyruğu, okuma matrisi', function () {
        $w = p5World();
        foreach (['aaA', 'rehA', 'yon', 'bir', 'misA_g'] as $who) {
            same(403, $w->call($who, 'POST', '/v1/sos', ['sos_type' => 'lost'])[0], "açamaz: $who");
        }
        $body = ['trip_id' => $w->tripA, 'trip_name' => 'Mekke A', 'hotel_name' => 'Otel', 'latitude' => 21.42, 'longitude' => 39.82,
            'accuracy' => 9.5, 'location_at' => '2027-01-15T08:00:00Z', 'sos_type' => 'lost', 'battery' => 40];
        [$st, $b] = $w->call('misA', 'POST', '/v1/sos', $body);
        same(201, $st, json_encode($b));
        $a = $b['alert'];
        same([true, 'active', $w->u['misA'], $w->A, 'Ad ' . $w->u['misA'], '+905551112233', 40, 21.42, null], [$b['created'], $a['status'], $a['uid'], $a['agency_id'], $a['user_name'], $a['user_tel'], $a['battery'], $a['latitude'], $a['mesh_id']]);
        // Push: acente admini + uyarıyı görebilen rehber (sefer); diğer rehber ve başka acente almaz.
        $push = $w->e->db->all("SELECT target_kind, target, title, body, priority, data->>'ref_id' AS ref FROM push_outbox WHERE data->>'ref_id' = ? ORDER BY target", [$a['id']]);
        $targets = array_column($push, 'target');
        sort($targets);
        $exp = [$w->u['aaA'], $w->u['rehA']];
        sort($exp);
        same($exp, $targets, 'push hedefleri');
        same(['user', 'high', 'ACİL SOS: Ad ' . $w->u['misA'] . ' kayboldu'], [$push[0]['target_kind'], $push[0]['priority'], $push[0]['title']]);
        ok(str_contains($push[0]['body'], 'Mekke A · https://maps.google.com/?q=21.420000,39.820000'), $push[0]['body']);
        same(1, (int)$w->e->db->value('SELECT count(*) FROM rt_events WHERE kanal = ? AND ref_id = ?', ['sos:' . $w->A, $a['id']]), 'sos: olayı');
        // İkinci açma: aynı aktif uyarı, yeni push yok.
        [$st, $b] = $w->call('misA', 'POST', '/v1/sos', ['sos_type' => 'health']);
        same([200, false, $a['id'], 'lost'], [$st, $b['created'], $b['alert']['id'], $b['alert']['sos_type']]);
        same(2, (int)$w->e->db->value("SELECT count(*) FROM push_outbox WHERE data->>'ref_id' = ?", [$a['id']]));
        // Doğrulama.
        $w->tick(1);
        foreach ([['battery' => 101], ['sos_type' => 'x'], ['latitude' => 1.0], ['mesh_id' => 'ABC'], ['status' => 'resolved'], ['location_at' => 'dün']] as $bad) {
            same(400, $w->call('misA2', 'POST', '/v1/sos', $bad)[0], json_encode($bad));
        }
        // Başka acentenin seferi saklanmaz; rehber_uid bağlı rehber push alır.
        [$st, $b] = $w->call('misA2', 'POST', '/v1/sos', ['trip_id' => $w->tripB]);
        same([201, null], [$st, $b['alert']['trip_id']]);
        $a2 = $b['alert'];
        $t2 = array_column($w->e->db->all("SELECT target FROM push_outbox WHERE data->>'ref_id' = ? ORDER BY target", [$a2['id']]), 'target');
        $exp = [$w->u['aaA'], $w->u['rehA2']];
        sort($exp);
        same($exp, $t2, 'kişi bazlı rehber push alır');

        // Okuma.
        foreach ([['misA', 200], ['aaA', 200], ['yon', 200], ['super', 200], ['rehA', 200], ['rehA2', 404], ['rehB', 404], ['aaB', 404], ['misA2', 404], ['bir', 404]] as [$who, $exp]) {
            same($exp, $w->call($who, 'GET', '/v1/sos/' . $a['id'])[0], "okuma $who");
        }
        $ids = static fn(array $r): array => array_column($r[1]['items'], 'id');
        same([$a2['id'], $a['id']], $ids($w->call('aaA', 'GET', '/v1/sos', null, ['status' => 'active'])), 'acente admini: yeniden eskiye');
        same([$a['id']], $ids($w->call('misA', 'GET', '/v1/sos')), 'misafir yalnız kendi');
        same([$a['id']], $ids($w->call('rehA', 'GET', '/v1/sos')), 'rehber: atandığı sefer');
        same([$a2['id']], $ids($w->call('rehA2', 'GET', '/v1/sos')), 'rehber: kişi bazlı');
        same([], $ids($w->call('aaB', 'GET', '/v1/sos', null, ['agency_id' => $w->A])));
        same(2, count($ids($w->call('yon', 'GET', '/v1/sos', null, ['agency_id' => $w->A]))));
        same([$a['id']], $ids($w->call('aaA', 'GET', '/v1/sos', null, ['trip_id' => $w->tripA])));
        same(400, $w->call('aaA', 'GET', '/v1/sos', null, ['status' => 'x'])[0]);
    });

    test('P5 SOS: sahibi günceller/kapatır, personel gördüm/çözüldü, silme süper', function () {
        $w = p5World();
        [, $b] = $w->call('misA', 'POST', '/v1/sos', ['trip_id' => $w->tripA]);
        $id = $b['alert']['id'];
        [$st, $b] = $w->call('misA', 'PATCH', '/v1/sos/' . $id, ['latitude' => 21.5, 'longitude' => 39.5, 'battery' => 30, 'location_at' => '2027-01-15T08:00:05Z']);
        same([200, 21.5, 30], [$st, $b['alert']['latitude'], $b['alert']['battery']], json_encode($b));
        same(400, $w->call('misA', 'PATCH', '/v1/sos/' . $id, ['acked_by' => 'x'])[0], 'izinsiz alan');
        same(400, $w->call('misA', 'PATCH', '/v1/sos/' . $id, ['status' => 'resolved', 'resolution' => 'resolved'])[0], 'sahibi resolved diyemez');
        same(400, $w->call('misA', 'PATCH', '/v1/sos/' . $id, ['resolution' => 'found'])[0]);
        same(403, $w->call('rehA', 'PATCH', '/v1/sos/' . $id, ['battery' => 1])[0], 'personel sahibin ucunu kullanamaz');
        same(404, $w->call('misA2', 'PATCH', '/v1/sos/' . $id, ['battery' => 1])[0]);

        // Gördüm: sameAgency ya da sosRehberOk.
        same(403, $w->call('misA', 'POST', '/v1/sos/' . $id . '/ack')[0], 'sahibi gördüm diyemez');
        same(404, $w->call('rehA2', 'POST', '/v1/sos/' . $id . '/ack')[0], 'göremeyen rehber');
        same(404, $w->call('aaB', 'POST', '/v1/sos/' . $id . '/ack')[0]);
        [$st, $b] = $w->call('rehA', 'POST', '/v1/sos/' . $id . '/ack');
        same([200, $w->u['rehA'], 'active'], [$st, $b['alert']['acked_by'], $b['alert']['status']]);
        same(1, (int)$w->e->db->value("SELECT count(*) FROM rt_events WHERE kanal = ? AND tur = 'sos.acked'", ['user:' . $w->u['misA']]), 'sahibine olay');
        // Çözüldü: acentenin personeli (aynı acentenin her rehberi, sosAgencyStaff).
        same(400, $w->call('rehA2', 'POST', '/v1/sos/' . $id . '/resolve', ['resolution' => 'found'])[0]);
        same(404, $w->call('rehB', 'POST', '/v1/sos/' . $id . '/resolve')[0]);
        same(403, $w->call('misA', 'POST', '/v1/sos/' . $id . '/resolve')[0]);
        [$st, $b] = $w->call('rehA2', 'POST', '/v1/sos/' . $id . '/resolve');
        same([200, 'resolved', 'resolved', $w->u['rehA2']], [$st, $b['alert']['status'], $b['alert']['resolution'], $b['alert']['resolved_by']]);
        same(409, $w->call('misA', 'PATCH', '/v1/sos/' . $id, ['battery' => 5])[0], 'kapanmış uyarı');
        same(409, $w->call('aaA', 'POST', '/v1/sos/' . $id . '/ack')[0]);
        // Kapanınca yeni uyarı açılabilir; sahibi kendi kapatır.
        [$st, $b] = $w->call('misA', 'POST', '/v1/sos', []);
        same([201, true], [$st, $b['created']]);
        $id2 = $b['alert']['id'];
        ok($id2 !== $id);
        [$st, $b] = $w->call('misA', 'PATCH', '/v1/sos/' . $id2, ['status' => 'resolved', 'resolution' => 'found']);
        same([200, 'found', $w->u['misA']], [$st, $b['alert']['resolution'], $b['alert']['resolved_by']]);
        // Silme: süper; denetim kaydı.
        same(403, $w->call('aaA', 'DELETE', '/v1/sos/' . $id)[0]);
        same(403, $w->call('yon', 'DELETE', '/v1/sos/' . $id)[0]);
        same(200, $w->call('super', 'DELETE', '/v1/sos/' . $id)[0]);
        same(404, $w->call('super', 'DELETE', '/v1/sos/' . $id)[0]);
        same(1, (int)$w->e->db->value("SELECT count(*) FROM audit_logs WHERE action = 'sos_delete' AND target_id = ?", [$id]));
    });

    test('P5 SOS: aracı personel (mesh) açar/tazeler; mesh kimliği tekil; 8 paralel açmada tek aktif uyarı', function () {
        $w = p5World();
        $mesh = '0123456789abcdef';
        $rb = ['uid' => $w->u['misA3'], 'mesh_id' => $mesh, 'latitude' => 21.4, 'longitude' => 39.8, 'battery' => 12, 'sos_type' => 'separated'];
        foreach (['misA', 'yon', 'rehB', 'bir'] as $who) {
            same(403, $w->call($who, 'POST', '/v1/sos/relay', $rb)[0], "aracı olamaz: $who");
        }
        same(403, $w->call('rehA', 'POST', '/v1/sos/relay', ['uid' => $w->u['misB']] + $rb)[0], 'başka acentenin kişisi');
        same(400, $w->call('rehA', 'POST', '/v1/sos/relay', ['uid' => $w->u['rehA']] + $rb)[0], 'kendi adına aktarım yok');
        same(400, $w->call('rehA', 'POST', '/v1/sos/relay', array_diff_key($rb, ['mesh_id' => 1]))[0], 'mesh_id zorunlu');
        [$st, $b] = $w->call('rehA', 'POST', '/v1/sos/relay', $rb);
        same(201, $st, json_encode($b));
        $a = $b['alert'];
        same(['sos_' . $mesh, $w->u['misA3'], $w->u['rehA'], 'Ad ' . $w->u['rehA'], 12], [$a['id'], $a['uid'], $a['relayed_by'], $a['relayed_by_name'], $a['battery']]);
        // Tekrar gelen paket: aktif uyarıda konum tazelenir (PATCH de aynı uç); aynı acentenin başka rehberi de taşıyabilir.
        $w->tick(30);
        [$st, $b] = $w->call('rehA2', 'PATCH', '/v1/sos/relay', ['latitude' => 21.41] + $rb);
        same([200, false, 21.41, $w->u['rehA2']], [$st, $b['created'], $b['alert']['latitude'], $b['alert']['relayed_by']]);
        same(200, $w->call('rehA2', 'GET', '/v1/sos/' . $a['id'])[0], 'aracı okur');
        same(200, $w->call('misA3', 'GET', '/v1/sos/' . $a['id'])[0], 'sahibi okur');
        same(409, $w->call('rehA', 'POST', '/v1/sos/relay', ['uid' => $w->u['misA']] + $rb)[0], 'mesh kimliği başka kişiye ait');
        // Sahibi internete dönünce aynı mesh ile açarsa aynı uyarı.
        [$st, $b] = $w->call('misA3', 'POST', '/v1/sos', ['mesh_id' => $mesh]);
        same([200, false, $a['id']], [$st, $b['created'], $b['alert']['id']]);
        [$st, $b] = $w->call('misA3', 'POST', '/v1/sos', []);
        same([200, false, $a['id']], [$st, $b['created'], $b['alert']['id']], 'aktif uyarı varken yeni açılmaz');
        // Kapalı mesh uyarısı yeniden aktarılırsa değişmez.
        $w->call('aaA', 'POST', '/v1/sos/' . $a['id'] . '/resolve');
        [$st, $b] = $w->call('rehA', 'POST', '/v1/sos/relay', $rb);
        same([200, false, 'resolved'], [$st, $b['created'], $b['alert']['status']]);

        // Yarış: aynı kişi 8 paralel açma.
        $cfg = pgCfg(['root_uid' => $w->e->api->services()->cfg['root_uid']]);
        $tok = $w->tok('misA2');
        $res = parallel(8, fn(int $i) => ['method' => 'POST', 'path' => '/v1/sos', 'body' => ['battery' => $i], 'token' => $tok], $cfg, $w->now());
        $st = array_map(static fn($r) => $r['status'], $res);
        sort($st);
        same([200, 200, 200, 200, 200, 200, 200, 201], $st, json_encode($res));
        same(1, count(array_unique(array_map(static fn($r) => $r['body']['alert']['id'] ?? null, $res))), 'hepsi aynı uyarı');
        same(1, (int)$w->e->db->value("SELECT count(*) FROM sos_alerts WHERE uid = ? AND status = 'active'", [$w->u['misA2']]));
        same(2, (int)$w->e->db->value("SELECT count(*) FROM push_outbox WHERE data->>'ref_id' = ?", [$res[0]['body']['alert']['id']]), 'push bir kez (aaA + rehA2)');
    });

    test('P5 SOS: acente anahtarı (ilk açan kazanır), aktarma kutusu, açık anahtarlar, bakım', function () {
        $w = p5World();
        $k1 = base64_encode(random_bytes(32));
        $k2 = base64_encode(random_bytes(32));
        $p = '/v1/agency-secrets/' . $w->A;
        same(404, $w->call('misA', 'GET', $p)[0]);
        same(400, $w->call('misA', 'POST', $p, ['sos_key' => 'kısa'])[0]);
        same(400, $w->call('misA', 'POST', $p, ['sos_key' => str_repeat('A', 44)])[0], '= ile bitmeli (32 bayt)');
        same(403, $w->call('misB', 'POST', $p, ['sos_key' => $k1])[0]);
        same(403, $w->call('yon', 'POST', $p, ['sos_key' => $k1])[0], 'genel yönetici acentesiz');
        [$st, $b] = $w->call('misA', 'POST', $p, ['sos_key' => $k1]);
        same([201, true, $k1, $w->u['misA']], [$st, $b['created'], $b['sos_key'], $b['created_by']]);
        [$st, $b] = $w->call('rehA', 'POST', $p, ['sos_key' => $k2]);
        same([200, false, $k1], [$st, $b['created'], $b['sos_key']], 'ikinci açan ilk anahtarı alır');
        foreach ([['misA2', 200], ['aaA', 200], ['super', 200], ['misB', 403], ['yon', 403], ['bir', 403]] as [$who, $exp]) {
            same($exp, $w->call($who, 'GET', $p)[0], "anahtar okuma $who");
        }
        $cfg = pgCfg(['root_uid' => $w->e->api->services()->cfg['root_uid']]);
        $agB = '/v1/agency-secrets/' . $w->B;
        $tok = $w->tok('misB');
        $res = parallel(6, fn(int $i) => ['method' => 'POST', 'path' => $agB, 'body' => ['sos_key' => base64_encode(str_repeat(chr(65 + $i), 32))], 'token' => $tok], $cfg, $w->now());
        same(1, count(array_filter($res, static fn($r) => $r['status'] === 201)), 'yarışta tek kazanan');
        same(1, count(array_unique(array_map(static fn($r) => $r['body']['sos_key'] ?? null, $res))), 'herkes aynı anahtarı alır');

        // Aktarma kutusu (posta kutusu).
        $tag = 'a1b2c3d4e5f60718';
        $pid = str_repeat('ab', 12);
        $pk = str_repeat('x', 80);
        [$st, $b] = $w->call('misA', 'PUT', "/v1/sos-relay/$tag/$pid", ['p' => $pk]);
        same([201, true], [$st, $b['created']]);
        [$st, $b] = $w->call('misA', 'PUT', "/v1/sos-relay/$tag/$pid", ['p' => $pk]);
        same([200, false], [$st, $b['created']], 'yineleme güvenli');
        same(409, $w->call('misA', 'PUT', "/v1/sos-relay/$tag/$pid", ['p' => str_repeat('y', 80)])[0], 'üzerine yazılmaz');
        same(409, $w->call('misB', 'PUT', "/v1/sos-relay/$tag/$pid", ['p' => $pk])[0], 'başkası yazamaz');
        same(400, $w->call('misA', 'PUT', "/v1/sos-relay/$tag/" . str_repeat('cd', 12), ['p' => 'kısa'])[0]);
        same(404, $w->call('misA', 'PUT', '/v1/sos-relay/XYZ/' . $pid, ['p' => $pk])[0], 'geçersiz etiket');
        same(404, $w->call('misA', 'GET', '/v1/sos-relay/abc')[0]);
        [$st, $b] = $w->call('bir', 'GET', "/v1/sos-relay/$tag");
        same([200, 1, $pk, $w->u['misA']], [$st, count($b['items']), $b['items'][0]['p'], $b['items'][0]['by']], 'oturumu olan herkes okur');
        same(0, count($w->call('bir', 'GET', "/v1/sos-relay/$tag", null, ['since' => (string)$b['server_time']])[1]['items']));
        same(401, $w->call(null, 'GET', "/v1/sos-relay/$tag")[0]);
        same(403, $w->call('misB', 'DELETE', "/v1/sos-relay/$tag/$pid")[0], 'yalnız yazan siler');
        same(200, $w->call('misA', 'DELETE', "/v1/sos-relay/$tag/$pid")[0]);
        same(404, $w->call('misA', 'DELETE', "/v1/sos-relay/$tag/$pid")[0]);
        $w->e->db->exec('INSERT INTO sos_relay (tag, pid, p, at, by_uid) VALUES (?, ?, ?, ?, ?)', [$tag, str_repeat('ef', 12), $pk, Db::ts($w->now() - 25 * 3600), $w->u['misA']]);
        same(200, $w->call('misB', 'DELETE', "/v1/sos-relay/$tag/" . str_repeat('ef', 12))[0], '24 saatten eskiyi herkes siler');

        // Açık anahtarlar.
        $pub = rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
        same(400, $w->call('misA', 'PUT', '/v1/me/sos-pub', ['pub' => 'kısa'])[0]);
        same(200, $w->call('misA', 'PUT', '/v1/me/sos-pub', ['pub' => $pub])[0]);
        [$st, $b] = $w->call('bir', 'GET', '/v1/sos-pubs/' . $w->u['misA']);
        same([200, $pub], [$st, $b['pub']]);
        same(404, $w->call('bir', 'GET', '/v1/sos-pubs/' . $w->u['misB'])[0]);
        same(200, $w->call('misA', 'DELETE', '/v1/me/sos-pub')[0]);
        same(404, $w->call('bir', 'GET', '/v1/sos-pubs/' . $w->u['misA'])[0]);

        // Bakım: 24 saatten eski aktarma paketleri ve saklama süresini aşan konum geçmişi.
        $w->e->db->exec('INSERT INTO sos_relay (tag, pid, p, at, by_uid) VALUES (?, ?, ?, ?, ?)', [$tag, str_repeat('11', 12), $pk, Db::ts($w->now() - 25 * 3600), $w->u['misA']]);
        $w->e->db->exec('INSERT INTO sos_relay (tag, pid, p, at, by_uid) VALUES (?, ?, ?, ?, ?)', [$tag, str_repeat('22', 12), $pk, Db::ts($w->now() - 3600), $w->u['misA']]);
        $w->e->db->exec('INSERT INTO location_history (user_id, agency_id, latitude, longitude, recorded_at) VALUES (?, ?, 1, 1, ?), (?, ?, 1, 1, ?)',
            [$w->u['misB'], $w->B, Db::ts($w->now() - 8 * 86400), $w->u['misB'], $w->B, Db::ts($w->now() - 86400)]);
        $r = Maintenance::run($w->e->db, $w->e->clock, 0, ['location_history_days' => 7]);
        ok(($r['sos_relay'] ?? 0) >= 1 && ($r['location_history'] ?? 0) >= 1, json_encode($r));
        same(1, (int)$w->e->db->value('SELECT count(*) FROM sos_relay WHERE tag = ?', [$tag]));
        same(1, (int)$w->e->db->value('SELECT count(*) FROM location_history WHERE user_id = ?', [$w->u['misB']]));
        same(gmdate('Y-m-d H:i:s', 1_800_000_000) . '.123+00', LocationService::tsMs(1_800_000_000_123), 'ms biçimi');
        same(1_800_000_000_123, LocationService::ms(LocationService::tsMs(1_800_000_000_123)));
    });
};
