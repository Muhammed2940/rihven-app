<?php
declare(strict_types=1);

namespace UmreApi\Push;

use UmreApi\Clock;
use UmreApi\Db;

/**
 * `push_outbox` kuyruğunu boşaltır (bin/push_gonder.php). Satırı yazan modüller: duyuru (topic/user),
 * SOS (user, high).
 *
 * - Alıcılar sunucuda, SQL ile seçilir (NotificationTopicService.topicsFor ile aynı kural):
 *   `agency_<a>` acentenin bireysel olmayan herkesi; `trip_<t>` o sefere kayıtlı misafir/esnaf ve
 *   sefere atanmış rehber; diğer konular `push_topic_subscriptions`. Yalnız `provider='fcm'`, açık cihazlar.
 * - Geçiş dönemi ([topicFallback]): topic/condition satırı FCM konusuna da gider (eski sürümler konuya
 *   abone). Yeni sürüm API kipinde konuya abone olmaz, çift bildirim almaz.
 * - Satır `gonderiliyor` yapılıp `not_before` 10 dk ileri alınarak sahiplenilir (SKIP LOCKED); süreç
 *   çökerse 10 dk sonra yeniden alınır. Hiçbiri gitmediyse ve hata geçiciyse üstel bekleme ile en çok
 *   [MAX_ATTEMPTS] kez denenir. Kısmi başarıda satır gönderildi sayılır (tekrar göndermek çift bildirim olur).
 * - FCM "geçersiz jeton" derse cihaz `disabled_at` ile kapatılır.
 */
final class PushQueue
{
    public const MAX_ATTEMPTS = 5;
    private const CLAIM_FOR = 600;
    public const CHANNEL_DEFAULT = 'high_importance_channel';
    public const CHANNEL_SOS = 'sos_alert_channel';

    public function __construct(
        private Db $db,
        private PushTransport $transport,
        private Clock $clock,
        private bool $topicFallback = true
    ) {
    }

    /** @return array{rows:int,sent:int,invalid:int,failed:int} */
    public function run(int $limit = 200): array
    {
        $now = $this->clock->now();
        $rows = $this->db->tx(fn(Db $d): array => $d->all(
            "UPDATE push_outbox SET status = 'gonderiliyor', attempts = attempts + 1, not_before = ?
             WHERE id IN (
               SELECT id FROM push_outbox
               WHERE status IN ('bekliyor', 'hata', 'gonderiliyor') AND not_before <= ? AND attempts < ?
               ORDER BY (priority = 'high') DESC, id LIMIT ? FOR UPDATE SKIP LOCKED)
             RETURNING id, target_kind, target, title, body, data::text AS data, priority, attempts",
            [Db::ts($now + self::CLAIM_FOR), Db::ts($now), self::MAX_ATTEMPTS, $limit]
        ));
        usort($rows, static fn(array $a, array $b): int => [$b['priority'] === 'high', (int)$a['id']] <=> [$a['priority'] === 'high', (int)$b['id']]);
        $tot = ['rows' => count($rows), 'sent' => 0, 'invalid' => 0, 'failed' => 0];
        foreach ($rows as $r) {
            $r = $this->process($r);
            foreach (['sent', 'invalid', 'failed'] as $k) {
                $tot[$k] += $r[$k];
            }
        }
        return $tot;
    }

    /**
     * @param array<string,mixed> $row
     * @return array{sent:int,invalid:int,failed:int}
     */
    private function process(array $row): array
    {
        $data = json_decode((string)$row['data'], true);
        $data = is_array($data) ? $data : [];
        $high = $row['priority'] === 'high';
        // `genel`: girişsiz cihazlar da alsın diye her zaman (ve yalnız) FCM konusu.
        $genel = $row['target_kind'] === 'topic' && $row['target'] === 'genel';
        $devices = $genel ? [] : $this->recipients((string)$row['target_kind'], (string)$row['target']);
        $msgs = [];
        foreach ($devices as $dv) {
            $msgs[] = self::message(['token' => $dv['token']], (string)$row['title'], (string)$row['body'], $data, $high);
        }
        if ($genel || ($this->topicFallback && $row['target_kind'] === 'topic')) {
            $msgs[] = self::message(['topic' => (string)$row['target']], (string)$row['title'], (string)$row['body'], $data, $high);
        } elseif ($this->topicFallback && $row['target_kind'] === 'condition') {
            $msgs[] = self::message(['condition' => (string)$row['target']], (string)$row['title'], (string)$row['body'], $data, $high);
        }

        $res = $msgs === [] ? [] : $this->transport->send($msgs);
        $ok = $retry = 0;
        $invalidIds = [];
        $errors = [];
        foreach ($res as $i => $x) {
            if ($x['ok']) {
                $ok++;
                continue;
            }
            if ($x['invalid'] && isset($devices[$i])) {
                $invalidIds[] = $devices[$i]['id'];
            } elseif ($x['retry']) {
                $retry++;
            }
            if ($x['error'] !== null) {
                $errors[] = $x['error'];
            }
        }
        $now = $this->clock->now();
        if ($invalidIds !== []) {
            $in = implode(', ', array_fill(0, count($invalidIds), '?'));
            $this->db->exec("UPDATE push_devices SET disabled_at = ?, fail_count = fail_count + 1 WHERE id IN ($in)", [Db::ts($now), ...$invalidIds]);
        }
        $err = $errors === [] ? null : mb_substr(implode(' | ', array_unique($errors)), 0, 1000);
        $attempts = (int)$row['attempts'];
        if ($ok === 0 && $retry > 0) {
            // Hiçbiri gitmedi, geçici hata: üstel bekleme (1, 2, 4, 8 dk).
            $this->db->exec("UPDATE push_outbox SET status = 'hata', last_error = ?, not_before = ? WHERE id = ?",
                [$err, Db::ts($now + 60 * (2 ** max(0, $attempts - 1))), $row['id']]);
        } else {
            $this->db->exec("UPDATE push_outbox SET status = 'gonderildi', sent_at = ?, last_error = ? WHERE id = ?",
                [Db::ts($now), $err, $row['id']]);
        }
        return ['sent' => $ok, 'invalid' => count($invalidIds), 'failed' => count($res) - $ok - count($invalidIds)];
    }

    /** @return list<array{id:string,token:string}> */
    public function recipients(string $kind, string $target): array
    {
        $base = "SELECT DISTINCT d.id, d.token FROM push_devices d JOIN users u ON u.id = d.user_id
                 WHERE d.provider = 'fcm' AND d.disabled_at IS NULL AND u.deleted_at IS NULL AND ";
        switch ($kind) {
            case 'user':
                return $this->db->all($base . 'd.user_id = ? ORDER BY d.id', [$target]);
            case 'device':
                return $this->db->all($base . 'd.id = ? ORDER BY d.id', [$target]);
            case 'topic':
                if (preg_match('/^agency_(.+)$/D', $target, $m) === 1) {
                    $own = $this->db->all($base . "u.agency_id = ? AND u.account_kind <> 'bireysel' ORDER BY d.id", [$m[1]]);
                } elseif (preg_match('/^trip_(.+)$/D', $target, $m) === 1) {
                    $own = $this->db->all($base . "u.account_kind <> 'bireysel' AND (
                        (u.user_type IN ('misafir', 'esnaf') AND (u.mekke_seferi_id = ? OR u.medine_seferi_id = ?))
                        OR (u.user_type = 'rehber' AND EXISTS (SELECT 1 FROM trip_managers tm WHERE tm.trip_id = ? AND tm.user_id = u.id)))
                        ORDER BY d.id", [$m[1], $m[1], $m[1]]);
                } else {
                    $own = [];
                }
                $sub = $this->db->all($base . 'd.id IN (SELECT device_id FROM push_topic_subscriptions WHERE topic = ?) ORDER BY d.id', [$target]);
                $all = [];
                foreach ([...$own, ...$sub] as $dv) {
                    $all[$dv['id']] = $dv;
                }
                return array_values($all);
            default: // condition: yalnız FCM koşulu (cihaz çözümü yok)
                return [];
        }
    }

    /**
     * FCM v1 `message`. data değerleri metin olmalı.
     * @param array<string,string> $to
     * @param array<string,mixed> $data
     * @return array<string,mixed>
     */
    public static function message(array $to, string $title, string $body, array $data, bool $high): array
    {
        $d = [];
        foreach ($data as $k => $v) {
            if ($v !== null) {
                $d[(string)$k] = is_scalar($v) ? (is_bool($v) ? ($v ? 'true' : 'false') : (string)$v) : (string)json_encode($v, JSON_UNESCAPED_UNICODE);
            }
        }
        $m = $to + [
            'notification' => ['title' => $title, 'body' => $body],
            'android' => [
                'priority' => $high ? 'HIGH' : 'NORMAL',
                'notification' => ['channel_id' => ($d['tur'] ?? '') === 'sos' ? self::CHANNEL_SOS : self::CHANNEL_DEFAULT],
            ],
            'apns' => ['headers' => ['apns-priority' => $high ? '10' : '5'], 'payload' => ['aps' => ['sound' => 'default']]],
        ];
        if ($d !== []) {
            $m['data'] = $d;
        }
        return $m;
    }
}
