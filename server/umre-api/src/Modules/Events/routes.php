<?php
declare(strict_types=1);

// P2: etkinlik takvimi (events). Yetki: firestore.rules genel /{col}/{id} kuralı + rehberReads(events)
// ve rehberTripDoc (rehber atandığı seferin etkinliğini oluşturur/düzenler/siler).

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Content\P2Http;
use UmreApi\Modules\Notifications\AgencyScope;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }

    $cols = 'id, agency_id, trip_id, title, description, date, time, duration, created_by, created_at, updated_at';
    $dto = static fn(array $e): array => [
        'id' => $e['id'],
        'agency_id' => $e['agency_id'],
        'trip_id' => $e['trip_id'],
        'title' => $e['title'],
        'description' => $e['description'],
        'date' => Db::iso($e['date']),
        'time' => $e['time'],
        'duration' => is_string($e['duration']) && preg_match('/^[0-9]{1,9}$/D', $e['duration']) === 1 ? (int)$e['duration'] : $e['duration'],
        'created_by' => $e['created_by'],
        'created_at' => Db::iso($e['created_at']),
        'updated_at' => Db::iso($e['updated_at']),
    ];

    /** Gövdedeki düzenlenebilir alanlar -> sütun değerleri. @param array<string,mixed> $b @return array<string,mixed> */
    $fields = static function (array $b, bool $create): array {
        $o = [];
        if ($create || array_key_exists('title', $b)) {
            $o['title'] = P2Http::str($b, 'title', 200);
        }
        if (array_key_exists('description', $b)) {
            $o['description'] = P2Http::optStr($b, 'description', 4000);
        }
        if ($create || array_key_exists('date', $b)) {
            $o['date'] = Db::ts(P2Http::time($b['date'] ?? null, 'date'));
        }
        if (array_key_exists('time', $b)) {
            $t = P2Http::optStr($b, 'time', 5);
            if ($t !== null && preg_match('/^([01][0-9]|2[0-3]):[0-5][0-9]$/D', $t) !== 1) {
                throw P2Http::bad('time HH:MM olmalı.');
            }
            $o['time'] = $t;
        }
        if (array_key_exists('duration', $b)) {
            $v = $b['duration'];
            if ($v === null || $v === '') {
                $o['duration'] = null;
            } elseif (is_int($v) && $v >= 0 && $v <= 100000) {
                $o['duration'] = (string)$v;
            } elseif (is_string($v) && preg_match('/^[0-9]{1,6}$/D', $v) === 1) {
                $o['duration'] = $v;
            } else {
                throw P2Http::bad('duration dakika (0-100000) olmalı.');
            }
        }
        if (array_key_exists('trip_id', $b)) {
            $o['trip_id'] = P2Http::optId($b, 'trip_id');
        }
        return $o;
    };

    $publish = static function (Db $d, array $row, string $tur, ?string $oldTrip = null): void {
        RtEvents::publish($d, 'agency:' . $row['agency_id'], $tur, $row['id']);
        foreach (array_unique(array_filter([$row['trip_id'], $oldTrip], 'is_string')) as $t) {
            RtEvents::publish($d, 'trip:' . $t, $tur, $row['id']);
        }
    };

    /** Rehber/admin yazma yetkisi (sameAgency ya da rehberTripDoc). @param array<string,mixed> $doc */
    $canWrite = static fn(Ctx $c, array $doc): bool => AgencyScope::canAdminWrite($c, $doc['agency_id'] ?? null)
        || $s->policy()->rehberTripDoc($c, $doc);

    // GET /v1/events?agency_id=&trip_id=a,b&from=&to=
    $r->get('/v1/events', static function (Request $q) use ($s, $dto, $cols) {
        $c = $s->auth()->authenticate($q);
        $ag = AgencyScope::readAgency($c, P2Http::qId($q, 'agency_id'));
        $trips = P2Http::qIds($q, 'trip_id');
        $where = [];
        $params = [];
        if ($ag !== null) {
            $where[] = 'agency_id = ?';
            $params[] = $ag;
        }
        if ($trips !== []) {
            $where[] = 'trip_id = ANY(?::text[])';
            $params[] = AgencyScope::arr($trips);
        }
        if ($c->role === 'rehber') {
            // rehberReads(events): atandığı seferler + acente geneli (trip_id yok).
            $where[] = '(trip_id IS NULL OR trip_id = ANY(?::text[]))';
            $params[] = AgencyScope::arr($s->policy()->managedTrips($c));
        }
        if (isset($q->query['from']) && $q->query['from'] !== '') {
            $where[] = 'date >= ?::timestamptz';
            $params[] = Db::ts(P2Http::time($q->query['from'], 'from'));
        }
        if (isset($q->query['to']) && $q->query['to'] !== '') {
            $where[] = 'date < ?::timestamptz';
            $params[] = Db::ts(P2Http::time($q->query['to'], 'to'));
        }
        $limit = P2Http::qLimit($q, 500, 1000);
        $rows = $s->db()->all(
            "SELECT $cols FROM events" . ($where === [] ? '' : ' WHERE ' . implode(' AND ', $where))
            . ' ORDER BY date, time NULLS FIRST, id LIMIT ' . $limit,
            $params
        );
        return Json::ok(['items' => array_map($dto, $rows)]);
    });

    $r->post('/v1/events', static function (Request $q) use ($s, $dto, $cols, $fields, $publish, $canWrite) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['agency_id', 'trip_id', 'title', 'description', 'date', 'time', 'duration']);
        $ag = P2Http::optId($b, 'agency_id');
        if ($ag === null) {
            throw P2Http::bad('agency_id gerekli.');
        }
        $f = $fields($b, true) + ['trip_id' => null];
        Policy::require($canWrite($c, ['agency_id' => $ag, 'trip_id' => $f['trip_id']]));
        $s->throttle('p2event:' . $c->uid, 60, 60);
        $db = $s->db();
        AgencyScope::requireAgency($db, $ag);
        AgencyScope::requireTripInAgency($db, $f['trip_id'], $ag);
        $row = $db->tx(static function (Db $d) use ($f, $ag, $c, $cols, $publish) {
            $f += ['agency_id' => $ag, 'created_by' => $c->uid];
            $k = array_keys($f);
            $row = $d->one(
                'INSERT INTO events (' . implode(', ', $k) . ') VALUES (' . implode(', ', array_fill(0, count($k), '?')) . ") RETURNING $cols",
                array_values($f)
            );
            $publish($d, $row, 'event_created');
            return $row;
        });
        return Json::ok(['event' => $dto($row), 'id' => $row['id']], 201);
    });

    $load = static function (Ctx $c, string $id) use ($s, $cols): array {
        $row = P2Http::isId($id) ? $s->db()->one("SELECT $cols FROM events WHERE id = ?", [$id]) : null;
        if ($row === null || (!$c->isGlobal() && $row['agency_id'] !== $c->agency)) {
            throw P2Http::notFound();
        }
        return $row;
    };

    $r->patch('/v1/events/{id}', static function (Request $q, array $p) use ($s, $dto, $cols, $fields, $publish, $canWrite, $load) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['trip_id', 'title', 'description', 'date', 'time', 'duration']);
        $old = $load($c, $p['id']);
        $f = $fields($b, false);
        $new = $f + $old;
        Policy::require($canWrite($c, $old) && $canWrite($c, $new));
        if ($f === []) {
            return Json::ok(['event' => $dto($old)]);
        }
        AgencyScope::requireTripInAgency($s->db(), $new['trip_id'], $old['agency_id']);
        $row = $s->db()->tx(static function (Db $d) use ($f, $old, $cols, $publish) {
            $set = implode(', ', array_map(static fn(string $k): string => "$k = ?", array_keys($f)));
            $row = $d->one("UPDATE events SET $set, updated_at = now() WHERE id = ? RETURNING $cols", [...array_values($f), $old['id']]);
            $publish($d, $row, 'event_updated', $old['trip_id']);
            return $row;
        });
        return Json::ok(['event' => $dto($row)]);
    });

    $r->delete('/v1/events/{id}', static function (Request $q, array $p) use ($s, $publish, $canWrite, $load) {
        $c = $s->auth()->authenticate($q);
        $old = $load($c, $p['id']);
        Policy::require($canWrite($c, $old));
        $s->db()->tx(static function (Db $d) use ($old, $publish) {
            $d->exec('DELETE FROM events WHERE id = ?', [$old['id']]);
            $publish($d, $old, 'event_deleted');
        });
        return Json::ok(['ok' => true]);
    });
};
