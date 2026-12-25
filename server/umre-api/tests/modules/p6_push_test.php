<?php
declare(strict_types=1);

namespace UmreApi\Tests;

use UmreApi\Db;
use UmreApi\Push\FcmTransport;
use UmreApi\Push\PushQueue;
use UmreApi\Push\PushTransport;

/** Sahte FCM: gönderilenleri tutar, jetona göre sonuç döner. */
final class P6FakeFcm implements PushTransport
{
    /** @var list<array<string,mixed>> */
    public array $sent = [];
    /** @var array<string,array{ok:bool,invalid:bool,retry:bool,error:?string}> jeton/konu → sonuç */
    public array $answers = [];
    public ?array $all = null;

    public function send(array $messages): array
    {
        $out = [];
        foreach ($messages as $m) {
            $this->sent[] = $m;
            $key = (string)($m['token'] ?? $m['topic'] ?? $m['condition'] ?? '');
            $out[] = $this->all ?? $this->answers[$key] ?? ['ok' => true, 'invalid' => false, 'retry' => false, 'error' => null];
        }
        return $out;
    }

    /** @return list<string> */
    public function tokens(): array
    {
        $t = array_values(array_filter(array_map(static fn(array $m) => $m['token'] ?? null, $this->sent)));
        sort($t);
        return $t;
    }
}

return static function (): void {
    $dev = static function (PgEnv $e, string $token, array $b): array {
        [$st, $r] = pgCall($e, 'POST', '/v1/push/devices', ['provider' => 'fcm', 'platform' => 'android', 'token' => $token, 'app_version' => '1.0.0', 'locale' => 'tr'], $b['access_token']);
        same(200, $st, json_encode($r));
        return $r['device'];
    };
    $outbox = static function (PgEnv $e, string $kind, string $target, array $data = [], string $prio = 'high'): int {
        $t = Db::ts($e->clock->now());
        return (int)$e->db->value(
            'INSERT INTO push_outbox (target_kind, target, title, body, data, priority, created_at, not_before)
             VALUES (?, ?, ?, ?, ?::jsonb, ?, ?, ?) RETURNING id',
            [$kind, $target, 'Başlık', 'Metin', json_encode($data), $prio, $t, $t]
        );
    };
    $row = static fn(PgEnv $e, int $id): array => (array)$e->db->one('SELECT status, attempts, last_error, sent_at FROM push_outbox WHERE id = ?', [$id]);

    test('P6 cihaz: kayıt, aynı jeton başka kullanıcıya devredilir, sahibi siler', function () use ($dev) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $a = pgUser($e, 'misafir', $ag);
        $b = pgUser($e, 'misafir', $ag);
        [, $la] = pgLogin($e, $a['login_id'], $a['secret']);
        [, $lb] = pgLogin($e, $b['login_id'], $b['secret']);
        $tok = 'tok_' . uniq('d') . str_repeat('x', 20);
        $d1 = $dev($e, $tok, $la);
        same($a['id'], $e->db->value('SELECT user_id FROM push_devices WHERE id = ?', [$d1['id']]));
        $e->db->exec('UPDATE push_devices SET disabled_at = now() WHERE id = ?', [$d1['id']]);
        $d2 = $dev($e, $tok, $lb);
        same($d1['id'], $d2['id'], 'aynı satır');
        $r = $e->db->one('SELECT user_id, disabled_at FROM push_devices WHERE id = ?', [$d1['id']]);
        same($b['id'], $r['user_id']);
        same(null, $r['disabled_at'], 'yeniden açıldı');

        [$st] = pgCall($e, 'DELETE', '/v1/push/devices/' . $d1['id'], null, $la['access_token']);
        same(404, $st, 'eski sahibi silemez');
        [$st] = pgCall($e, 'DELETE', '/v1/push/devices/' . $d1['id'], null, $lb['access_token']);
        same(200, $st);
        same(null, $e->db->value('SELECT id FROM push_devices WHERE id = ?', [$d1['id']]));
    });

    test('P6 cihaz: doğrulama ve kişi başına en çok 10 cihaz', function () use ($dev) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $a = pgUser($e, 'misafir', $ag);
        [, $la] = pgLogin($e, $a['login_id'], $a['secret']);
        [$st] = pgCall($e, 'POST', '/v1/push/devices', ['provider' => 'gcm', 'platform' => 'android', 'token' => str_repeat('a', 20)], $la['access_token']);
        same(400, $st);
        [$st] = pgCall($e, 'POST', '/v1/push/devices', ['provider' => 'fcm', 'platform' => 'android', 'token' => 'kisa'], $la['access_token']);
        same(400, $st);
        [$st] = pgCall($e, 'POST', '/v1/push/devices', ['provider' => 'fcm', 'platform' => 'android', 'token' => str_repeat('a', 20), 'user_id' => 'x'], $la['access_token']);
        same(400, $st);
        [$st] = pgCall($e, 'POST', '/v1/push/devices', ['provider' => 'fcm', 'platform' => 'android', 'token' => str_repeat('a', 20)], null);
        same(401, $st);
        for ($i = 0; $i < 12; $i++) {
            $dev($e, 'tok_' . uniq('m') . "_$i" . str_repeat('y', 10), $la);
            $e->clock->advance(1);
        }
        same(10, (int)$e->db->value('SELECT count(*) FROM push_devices WHERE user_id = ?', [$a['id']]));
    });

    test('P6 kuyruk: agency_/trip_ konusu doğru kişilere + konuya; SOS kanalı; bireysel ve silinmiş hariç', function () use ($dev, $outbox, $row) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $t1 = (string)$e->db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Mekke', 'mekke') RETURNING id", [$ag]);
        $t2 = (string)$e->db->value("INSERT INTO trips (agency_id, name, location) VALUES (?, 'Medine', 'medine') RETURNING id", [$ag]);
        $u = [
            'm1' => pgUser($e, 'misafir', $ag, ['mekke_seferi_id' => $t1]),
            'm2' => pgUser($e, 'misafir', $ag, ['medine_seferi_id' => $t2]),
            'reh' => pgUser($e, 'rehber', $ag),
            'adm' => pgUser($e, 'acente_admin', $ag),
            'sil' => pgUser($e, 'misafir', $ag, ['mekke_seferi_id' => $t1]),
        ];
        $e->db->exec('INSERT INTO trip_managers (id, trip_id, user_id, agency_id) VALUES (?, ?, ?, ?)', [$t1 . '_' . $u['reh']['id'], $t1, $u['reh']['id'], $ag]);
        $tok = [];
        foreach ($u as $k => $x) {
            [, $l] = pgLogin($e, $x['login_id'], $x['secret']);
            $tok[$k] = "tok_{$k}_" . uniq('t') . str_repeat('z', 10);
            $dev($e, $tok[$k], $l);
        }
        $e->db->exec('UPDATE users SET deleted_at = now() WHERE id = ?', [$u['sil']['id']]);

        $fcm = new P6FakeFcm();
        $q = new PushQueue($e->db, $fcm, $e->clock);
        $id1 = $outbox($e, 'topic', 'trip_' . $t1, ['tur' => 'notification', 'ref_id' => 'n1', 'trip_id' => null]);
        $q->run(1000);
        $exp = [$tok['m1'], $tok['reh']];
        sort($exp);
        same($exp, array_values(array_intersect($fcm->tokens(), $tok)), 'trip: misafir + atanmış rehber');
        $topicMsgs = array_values(array_filter($fcm->sent, static fn($m) => ($m['topic'] ?? null) === 'trip_' . $t1));
        same(1, count($topicMsgs), 'geçiş dönemi: konuya da');
        same('gonderildi', $row($e, $id1)['status']);
        $m = array_values(array_filter($fcm->sent, static fn($x) => ($x['data']['ref_id'] ?? null) === 'n1'))[0];
        same(['tur' => 'notification', 'ref_id' => 'n1'], $m['data'], 'null alan atılır, değerler metin');
        same('HIGH', $m['android']['priority']);
        same(PushQueue::CHANNEL_DEFAULT, $m['android']['notification']['channel_id']);

        $fcm->sent = [];
        $outbox($e, 'topic', 'agency_' . $ag);
        $q->run(1000);
        $x = array_values(array_intersect($fcm->tokens(), $tok));
        sort($x);
        $exp = [$tok['m1'], $tok['m2'], $tok['reh'], $tok['adm']];
        sort($exp);
        same($exp, $x, 'acentenin herkesi (silinmiş hariç)');

        $fcm->sent = [];
        $outbox($e, 'user', $u['reh']['id'], ['tur' => 'sos', 'ref_id' => 's1']);
        $q->run(1000);
        same([$tok['reh']], array_values(array_intersect($fcm->tokens(), $tok)));
        $sos = array_values(array_filter($fcm->sent, static fn($x) => ($x['data']['ref_id'] ?? null) === 's1'))[0];
        same(PushQueue::CHANNEL_SOS, $sos['android']['notification']['channel_id']);

        $fcm->sent = [];
        $q2 = new PushQueue($e->db, $fcm, $e->clock, false);
        $outbox($e, 'topic', 'trip_' . $t2);
        $q2->run(1000);
        same([], array_values(array_filter($fcm->sent, static fn($m) => isset($m['topic']))), 'topic_fallback kapalı: konuya gitmez');
        same([$tok['m2']], array_values(array_intersect($fcm->tokens(), $tok)));
    });

    test('P6 kuyruk: geçersiz jeton cihazı kapatır; geçici hatada üstel bekleme; en çok 5 deneme', function () use ($dev, $outbox, $row) {
        $e = pgEnv();
        $ag = pgAgency($e);
        $a = pgUser($e, 'misafir', $ag);
        [, $la] = pgLogin($e, $a['login_id'], $a['secret']);
        $tok = 'tok_bad_' . uniq('b') . str_repeat('q', 10);
        $d = $dev($e, $tok, $la);

        $fcm = new P6FakeFcm();
        $fcm->answers[$tok] = ['ok' => false, 'invalid' => true, 'retry' => false, 'error' => '404 NOT_FOUND UNREGISTERED'];
        $q = new PushQueue($e->db, $fcm, $e->clock);
        $id = $outbox($e, 'user', $a['id']);
        $q->run(1000);
        ok($e->db->value('SELECT disabled_at FROM push_devices WHERE id = ?', [$d['id']]) !== null, 'cihaz kapatıldı');
        same('gonderildi', $row($e, $id)['status']);
        same([], (new PushQueue($e->db, $fcm, $e->clock))->recipients('user', $a['id']), 'kapalı cihaz alıcı değil');

        $tok2 = 'tok_tmp_' . uniq('b') . str_repeat('r', 10);
        $dev($e, $tok2, $la);
        $fcm->all = ['ok' => false, 'invalid' => false, 'retry' => true, 'error' => '503 UNAVAILABLE'];
        $id2 = $outbox($e, 'user', $a['id']);
        $q->run(1000);
        $r = $row($e, $id2);
        same('hata', $r['status']);
        same(1, (int)$r['attempts']);
        ok(str_contains((string)$r['last_error'], 'UNAVAILABLE'));
        $n = count($fcm->sent);
        $q->run(1000);
        same($n, count($fcm->sent), 'bekleme bitmeden yeniden denenmez');
        for ($i = 0; $i < 6; $i++) {
            $e->clock->advance(3600);
            $q->run(1000);
        }
        same(PushQueue::MAX_ATTEMPTS, (int)$row($e, $id2)['attempts'], 'en çok 5 deneme');
        same('hata', $row($e, $id2)['status']);

        $fcm->all = null;
        $id3 = $outbox($e, 'user', $a['id']);
        $e->db->exec("UPDATE push_outbox SET status = 'gonderiliyor', not_before = ? WHERE id = ?", [Db::ts($e->clock->now() - 1), $id3]);
        $q->run(1000);
        same('gonderildi', $row($e, $id3)['status'], 'çöken sürecin sahiplendiği satır süre dolunca yeniden alınır');
    });

    test('P6 FCM yanıt sınıflandırma', function () {
        same(true, FcmTransport::classify(200, '{}')['ok']);
        $unreg = json_encode(['error' => ['code' => 404, 'status' => 'NOT_FOUND', 'message' => 'Requested entity was not found.', 'details' => [['@type' => 'type.googleapis.com/google.firebase.fcm.v1.FcmError', 'errorCode' => 'UNREGISTERED']]]]);
        same(true, FcmTransport::classify(404, $unreg)['invalid']);
        $bad = json_encode(['error' => ['code' => 400, 'status' => 'INVALID_ARGUMENT', 'message' => 'The registration token is not a valid FCM registration token']]);
        same(true, FcmTransport::classify(400, $bad)['invalid']);
        $payload = json_encode(['error' => ['code' => 400, 'status' => 'INVALID_ARGUMENT', 'message' => 'Invalid JSON payload received.']]);
        $p = FcmTransport::classify(400, $payload);
        same([false, false], [$p['invalid'], $p['retry']], 'gövde hatası: ne cihaz kapatılır ne yeniden denenir');
        same(true, FcmTransport::classify(503, '')['retry']);
        same(true, FcmTransport::classify(429, '')['retry']);
        same(true, FcmTransport::classify(0, '', 'timeout')['retry']);
    });
};
