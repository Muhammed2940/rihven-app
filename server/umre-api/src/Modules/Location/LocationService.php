<?php
declare(strict_types=1);

namespace UmreApi\Modules\Location;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Db;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/**
 * P5 konum: RTDB `locations/{agencyId}/{uid}` ve `personal_locations/{uid}` yerine user_locations (son konum)
 * + location_history (geçmiş, location_history_days gün). Yetki kaynağı database.rules.json:
 *  - yazma: yalnız kendisi; acentesi varsa acente konumu, yoksa yalnız sosyal (bireysel) oturum kişisel konum;
 *  - okuma: kendisi; acente admini/genel yönetici acentenin hepsi; acentedeki herkes acente PERSONELİNİN
 *    (acente_admin, yonetici, rehber) konumu; rehber atandığı hacıları (kişi bazlı rehber_uid /
 *    guide_assignments ya da atandığı sefer: Firebase dönemindeki guide_assignments aynasının kapsamı).
 */
final class LocationService
{
    public const MAX_POINTS = 20;
    /** Personel sayılan roller (RTDB okuma kuralı: roles/$uid/role). */
    public const STAFF = ['acente_admin', 'yonetici', 'rehber'];
    /** Konum değişikliği gerçek zaman olayı en sık bu kadar sn'de bir (acente başına). */
    private const RT_GAP = 10;
    private const FUTURE_MS = 300_000;

    public function __construct(private Services $s)
    {
    }

    /** ms → 'Y-m-d H:i:s.vvv+00'. */
    public static function tsMs(int $ms): string
    {
        return gmdate('Y-m-d H:i:s', intdiv($ms, 1000)) . sprintf('.%03d', $ms % 1000) . '+00';
    }

    /** timestamptz → ms. */
    public static function ms(mixed $v): ?int
    {
        if ($v === null) {
            return null;
        }
        $d = new \DateTimeImmutable((string)$v);
        return (int)$d->format('U') * 1000 + (int)$d->format('v');
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    /**
     * Noktaları doğrular. Gövde tek nokta {latitude, longitude, accuracy?, timestamp} ya da {points: [...]}.
     * @param array<string,mixed> $b
     * @return list<array{lat:float,lng:float,acc:?float,t:int}> zamana göre artan
     */
    public static function points(array $b, int $now): array
    {
        $raw = array_key_exists('points', $b) ? $b['points'] : [$b];
        if (!is_array($raw) || !array_is_list($raw) || $raw === [] || count($raw) > self::MAX_POINTS) {
            throw In::bad('points 1-' . self::MAX_POINTS . ' noktalık liste olmalı.');
        }
        $out = [];
        foreach ($raw as $i => $p) {
            if (!is_array($p)) {
                throw In::bad("points[$i] nesne olmalı.");
            }
            $lat = In::optFloat($p, 'latitude', -90, 90);
            $lng = In::optFloat($p, 'longitude', -180, 180);
            $t = $p['timestamp'] ?? null;
            if (is_float($t) && floor($t) === $t) {
                $t = (int)$t;
            }
            if ($lat === null || $lng === null || !is_int($t) || $t <= 0 || $t > $now * 1000 + self::FUTURE_MS) {
                throw In::bad("points[$i]: latitude, longitude ve timestamp (ms, en çok 5 dk ileri) gerekli.");
            }
            $out[] = ['lat' => $lat, 'lng' => $lng, 'acc' => In::optFloat($p, 'accuracy', 0, 1e7), 't' => $t];
        }
        usort($out, static fn(array $a, array $b): int => $a['t'] <=> $b['t']);
        return $out;
    }

    /**
     * PUT /v1/locations/me: son konum UPSERT (yalnız daha yeniyse) + geçmiş (tekrar gönderim güvenli).
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function put(Ctx $c, array $b): array
    {
        $agency = $c->agency;
        if ($agency === null && !$c->isSocial()) {
            throw new ApiException(403, 'forbidden', 'Konum paylaşımı için bir acenteye bağlı olmalısınız.');
        }
        $now = $this->now();
        $pts = self::points($b, $now);
        $days = max(0, (int)($this->s->cfg['location_history_days'] ?? 7));
        $gap = max(0, (int)($this->s->cfg['location_min_interval'] ?? 10));
        $last = $pts[count($pts) - 1];
        $staff = in_array($c->role, self::STAFF, true);

        return $this->s->db()->tx(function (Db $d) use ($c, $agency, $now, $pts, $days, $gap, $last, $staff): array {
            $cur = $d->one('SELECT received_at, recorded_at FROM user_locations WHERE user_id = ? FOR UPDATE', [$c->uid]);
            if ($cur !== null && $gap > 0) {
                $since = $now - (int)Db::epoch($cur['received_at']);
                if ($since >= 0 && $since < $gap) {
                    throw new ApiException(429, 'rate_limited', 'Konum çok sık gönderildi.', ['retry_after' => $gap - $since]);
                }
            }
            $newer = $cur === null || $last['t'] > (int)self::ms($cur['recorded_at']);
            if ($newer) {
                $d->exec(
                    'INSERT INTO user_locations (user_id, agency_id, user_name, latitude, longitude, accuracy, recorded_at, received_at)
                     VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                     ON CONFLICT (user_id) DO UPDATE SET agency_id = EXCLUDED.agency_id, user_name = EXCLUDED.user_name,
                        latitude = EXCLUDED.latitude, longitude = EXCLUDED.longitude, accuracy = EXCLUDED.accuracy,
                        recorded_at = EXCLUDED.recorded_at, received_at = EXCLUDED.received_at',
                    [$c->uid, $agency, mb_substr($c->name(), 0, 100), $last['lat'], $last['lng'], $last['acc'], self::tsMs($last['t']), Db::ts($now)]
                );
            } else {
                $d->exec('UPDATE user_locations SET received_at = ? WHERE user_id = ?', [Db::ts($now), $c->uid]);
            }
            $saved = 0;
            if ($days > 0) {
                $cutMs = ($now - $days * 86400) * 1000;
                $rows = [];
                $p = [];
                foreach ($pts as $pt) {
                    if ($pt['t'] < $cutMs) {
                        continue;
                    }
                    $rows[] = '(?, ?, ?, ?, ?, ?)';
                    array_push($p, $c->uid, $agency, $pt['lat'], $pt['lng'], $pt['acc'], self::tsMs($pt['t']));
                }
                if ($rows !== []) {
                    $saved = $d->exec('INSERT INTO location_history (user_id, agency_id, latitude, longitude, accuracy, recorded_at) VALUES '
                        . implode(', ', $rows) . ' ON CONFLICT DO NOTHING', $p);
                }
                // Saklama süresi istek sırasında da uygulanır (cron zorunlu değil): kişinin eski noktaları.
                $d->exec('DELETE FROM location_history WHERE user_id = ? AND recorded_at < ?', [$c->uid, Db::ts($now - $days * 86400)]);
            } else {
                $d->exec('DELETE FROM location_history WHERE user_id = ?', [$c->uid]);
            }
            if ($agency !== null && $newer) {
                $this->signal($d, $agency, $staff, $now);
            }
            return ['ok' => true, 'updated' => $newer, 'history_saved' => $saved, 'server_time' => $now * 1000];
        });
    }

    /** Acente başına seyreltilmiş "konumlar değişti" olayı: konum:<acente>; personel konumu ayrıca agency:<acente>. */
    private function signal(Db $d, string $agency, bool $staff, int $now): void
    {
        $chans = ['konum:' . $agency];
        if ($staff) {
            $chans[] = 'agency:' . $agency;
        }
        foreach ($chans as $k) {
            // system_kv anahtarı ^[a-z0-9_.-]{1,80}$: kanal adı (":" ve büyük harfli acente id) özetlenir.
            $won = $d->value(
                "INSERT INTO system_kv (key, value) VALUES (?, ?::jsonb)
                 ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value
                 WHERE COALESCE((system_kv.value->>'t')::bigint, 0) <= ?
                 RETURNING 1",
                ['rt.loc.' . sha1($k), json_encode(['t' => $now]), $now - self::RT_GAP]
            );
            if ($won !== null) {
                RtEvents::publish($d, $k, str_starts_with($k, 'agency:') ? 'staff_location.changed' : 'location.changed', $agency);
            }
        }
    }

    /** DELETE /v1/locations/me[?history=1]: paylaşımı durdurur (son konum silinir). */
    public function deleteMine(Ctx $c, bool $history): array
    {
        return $this->s->db()->tx(function (Db $d) use ($c, $history): array {
            $row = $d->one('DELETE FROM user_locations WHERE user_id = ? RETURNING agency_id', [$c->uid]);
            $h = $history ? $d->exec('DELETE FROM location_history WHERE user_id = ?', [$c->uid]) : 0;
            if (is_string($row['agency_id'] ?? null)) {
                RtEvents::publish($d, 'konum:' . $row['agency_id'], 'location.changed', $row['agency_id']);
            }
            return ['ok' => true, 'deleted' => $row !== null, 'history_deleted' => $h];
        });
    }

    /**
     * Görünürlük koşulu (users u ve konum satırı l üzerinde). $agency: sorgulanan acente (null: kişisel).
     * @param list<mixed> $p
     */
    private function visibleSql(Ctx $c, ?string $agency, array &$p, bool $includeStaffForGuests = true): string
    {
        // Tam yetkide "?" yok: uid yalnız $self kullanılınca eklenir (yoksa parametre sayısı tutmaz).
        if ($agency !== null && ($c->isGlobal() || ($c->isAgencyAdmin() && $c->agency === $agency))) {
            return 'TRUE';
        }
        $p[] = $c->uid;
        $self = 'l.user_id = ?';
        if ($agency === null || $c->agency !== $agency) {
            return $self;
        }
        $or = [$self];
        if ($includeStaffForGuests) {
            $or[] = "u.user_type IN ('acente_admin', 'yonetici', 'rehber')";
        }
        if ($c->role === 'rehber') {
            $or[] = 'u.rehber_uid = ?';
            $or[] = 'EXISTS (SELECT 1 FROM guide_assignments g WHERE g.rehber_id = ? AND g.haci_id = u.id)';
            $or[] = 'EXISTS (SELECT 1 FROM trip_managers tm WHERE tm.user_id = ? AND tm.agency_id = ? AND tm.trip_id IN (u.mekke_seferi_id, u.medine_seferi_id))';
            array_push($p, $c->uid, $c->uid, $c->uid, $agency);
        }
        return '(' . implode(' OR ', $or) . ')';
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    private static function dto(array $r): array
    {
        return [
            'uid' => $r['user_id'],
            'agency_id' => $r['agency_id'],
            'user_name' => $r['user_name'],
            'user_type' => $r['user_type'] ?? null,
            'latitude' => (float)$r['latitude'],
            'longitude' => (float)$r['longitude'],
            'accuracy' => $r['accuracy'] === null ? null : (float)$r['accuracy'],
            'timestamp' => self::ms($r['recorded_at']),
            'received_at' => self::ms($r['received_at']),
        ];
    }

    /**
     * GET /v1/locations?agency_id=&trip_id=&since=<ms>: görünen son konumlar.
     * @param array<string,mixed> $q
     * @return array<string,mixed>
     */
    public function list(Ctx $c, array $q): array
    {
        $agency = In::qId($q, 'agency_id') ?? $c->agency;
        $trip = In::qId($q, 'trip_id');
        $since = $q['since'] ?? null;
        if ($since !== null && $since !== '' && (!is_string($since) || preg_match('/^\d{1,15}$/D', $since) !== 1)) {
            throw In::bad('since ms cinsinden tamsayı olmalı.');
        }
        $now = $this->now();
        $p = [];
        $where = [];
        if ($agency === null) {
            if ($c->isGlobal()) {
                throw In::bad('agency_id gerekli.');
            }
            $where[] = 'l.agency_id IS NULL';
        } else {
            $where[] = 'l.agency_id = ? AND u.agency_id = l.agency_id';
            $p[] = $agency;
        }
        $where[] = 'u.deleted_at IS NULL';
        $where[] = $this->visibleSql($c, $agency, $p);
        if ($trip !== null) {
            $where[] = '(u.mekke_seferi_id = ? OR u.medine_seferi_id = ? OR EXISTS (SELECT 1 FROM trip_managers t2 WHERE t2.trip_id = ? AND t2.user_id = u.id))';
            array_push($p, $trip, $trip, $trip);
        }
        if ($since !== null && $since !== '') {
            $where[] = 'l.received_at > ?';
            $p[] = self::tsMs((int)$since);
        }
        $rows = $this->s->db()->all(
            'SELECT l.*, u.user_type FROM user_locations l JOIN users u ON u.id = l.user_id WHERE '
            . implode(' AND ', $where) . ' ORDER BY l.received_at DESC LIMIT 5000',
            $p
        );
        return ['items' => array_map(self::dto(...), $rows), 'server_time' => $now * 1000];
    }

    /** @return array<string,mixed>|null görünen kişi satırı (konum + kullanıcı) */
    private function visibleRow(Ctx $c, string $uid, bool $guestSeesStaff): ?array
    {
        $row = $this->s->db()->one('SELECT l.*, u.user_type FROM user_locations l JOIN users u ON u.id = l.user_id WHERE l.user_id = ?', [$uid]);
        if ($uid === $c->uid) {
            return $row ?? [];
        }
        $ag = $row['agency_id'] ?? $this->s->db()->value('SELECT agency_id FROM users WHERE id = ?', [$uid]);
        $p = [$uid];
        $agencyCond = $ag === null ? 'TRUE' : '(u.agency_id = ?)';
        if ($ag !== null) {
            $p[] = $ag;
        }
        $cond = $this->visibleSql($c, is_string($ag) ? $ag : null, $p, $guestSeesStaff);
        $ok = $this->s->db()->value(
            "SELECT 1 FROM users u CROSS JOIN (SELECT ?::text AS user_id) l WHERE u.id = l.user_id AND u.deleted_at IS NULL AND $agencyCond AND $cond",
            $p
        );
        if ($ok === null) {
            return null;
        }
        return $row ?? [];
    }

    /** GET /v1/locations/{uid} @return array<string,mixed> */
    public function get(Ctx $c, string $uid): array
    {
        $row = $this->visibleRow($c, $uid, true);
        if ($row === null || $row === []) {
            throw In::notFound('Konum');
        }
        return ['location' => self::dto($row)];
    }

    /**
     * GET /v1/locations/{uid}/history?since=<ms>&limit=: geçmiş. Misafir personelin geçmişini göremez.
     * @param array<string,mixed> $q
     * @return array<string,mixed>
     */
    public function history(Ctx $c, string $uid, array $q): array
    {
        if ($this->visibleRow($c, $uid, false) === null) {
            throw In::notFound('Konum');
        }
        $since = $q['since'] ?? null;
        if ($since !== null && $since !== '' && (!is_string($since) || preg_match('/^\d{1,15}$/D', $since) !== 1)) {
            throw In::bad('since ms cinsinden tamsayı olmalı.');
        }
        $limit = isset($q['limit']) && is_string($q['limit']) && ctype_digit($q['limit']) ? max(1, min(5000, (int)$q['limit'])) : 1000;
        $p = [$uid];
        $w = '';
        if ($since !== null && $since !== '') {
            $w = ' AND recorded_at > ?';
            $p[] = self::tsMs((int)$since);
        }
        $rows = $this->s->db()->all(
            "SELECT latitude, longitude, accuracy, recorded_at FROM location_history WHERE user_id = ?$w ORDER BY recorded_at DESC LIMIT $limit",
            $p
        );
        return ['items' => array_map(static fn(array $r): array => [
            'latitude' => (float)$r['latitude'],
            'longitude' => (float)$r['longitude'],
            'accuracy' => $r['accuracy'] === null ? null : (float)$r['accuracy'],
            'timestamp' => self::ms($r['recorded_at']),
        ], $rows)];
    }

    /** konum:<acente> kanalı: acentenin personeli ve genel yönetici. */
    public static function canWatch(Ctx $c, string $agency): bool
    {
        return $c->isGlobal() || ($c->agency === $agency && in_array($c->role, self::STAFF, true));
    }
}
