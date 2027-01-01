<?php
declare(strict_types=1);

// P2: duyurular (notifications). Yetki: firestore.rules genel /{col}/{id} kuralı (AgencyScope).
// POST kaydı, push kuyruğunu (push_outbox; gönderim P6) ve rt_events olayını TEK işlemde yazar.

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

    $dto = static fn(array $n): array => [
        'id' => $n['id'],
        'agency_id' => $n['agency_id'],
        'trip_id' => $n['trip_id'],
        'target_user_id' => $n['target_user_id'],
        'title' => $n['title'],
        'message' => $n['message'],
        'created_at' => Db::iso($n['created_at']),
    ];

    // GET /v1/notifications?agency_id=&trip_id=a,b&limit=&cursor=
    $r->get('/v1/notifications', static function (Request $q) use ($s, $dto) {
        $c = $s->auth()->authenticate($q);
        $ag = AgencyScope::readAgency($c, P2Http::qId($q, 'agency_id'));
        $trips = P2Http::qIds($q, 'trip_id');
        $limit = P2Http::qLimit($q, 20, 100);
        $cur = P2Http::cursorDecode($q);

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
        if (!$c->isAdmin()) {
            // Kişiye yönelik duyuruyu yalnız hedefi görür.
            $where[] = '(target_user_id IS NULL OR target_user_id = ?)';
            $params[] = $c->uid;
            if ($c->role !== 'rehber') {
                // Misafir: acente geneli + kendi seferleri (bootstrap ile aynı).
                $where[] = '(trip_id IS NULL OR trip_id = ANY(?::text[]))';
                $params[] = AgencyScope::arr(AgencyScope::guestTrips($c));
            }
        }
        if ($cur !== null) {
            $where[] = '(created_at, id) < (?::timestamptz, ?)';
            $params[] = $cur[0];
            $params[] = $cur[1];
        }
        $sql = 'SELECT id, agency_id, trip_id, target_user_id, title, message, created_at FROM notifications'
            . ($where === [] ? '' : ' WHERE ' . implode(' AND ', $where))
            . ' ORDER BY created_at DESC, id DESC LIMIT ' . ($limit + 1);
        $rows = $s->db()->all($sql, $params);
        $more = count($rows) > $limit;
        $rows = array_slice($rows, 0, $limit);
        $last = end($rows);
        $items = array_map($dto, $rows);
        // Gönderen adı yalnız yöneticilere (panel "gönderen" sütunu).
        if ($c->isAdmin() && $rows !== []) {
            $adlar = array_column($s->db()->all(
                'SELECT n.id, u.user_name FROM notifications n JOIN users u ON u.id = n.created_by WHERE n.id = ANY(?::text[])',
                [AgencyScope::arr(array_column($rows, 'id'))]
            ), 'user_name', 'id');
            foreach ($items as &$it) {
                $it['created_by_ad'] = $adlar[$it['id']] ?? null;
            }
            unset($it);
        }
        return Json::ok([
            'items' => $items,
            // Ham zaman (mikrosaniye) imlece girer; aynı saniyedeki kayıtlar atlanmasın.
            'next_cursor' => $more && $last !== false ? P2Http::cursorEncode((string)$last['created_at'], (string)$last['id']) : null,
        ]);
    });

    // POST /v1/notifications {agency_id, title, message, trip_id?, target_user_ids?}
    $r->post('/v1/notifications', static function (Request $q) use ($s, $dto) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['agency_id', 'title', 'message', 'trip_id', 'target_user_ids']);
        $ag = P2Http::optId($b, 'agency_id');
        if ($ag === null) {
            throw P2Http::bad('agency_id gerekli.');
        }
        $title = P2Http::str($b, 'title', 200);
        $message = P2Http::str($b, 'message', 4000);
        $trip = P2Http::optId($b, 'trip_id');
        $targets = $b['target_user_ids'] ?? [];
        if (!is_array($targets) || !array_is_list($targets) || count($targets) > 200) {
            throw P2Http::bad('target_user_ids en çok 200 kimlik listesi olmalı.');
        }
        foreach ($targets as $t) {
            if (!P2Http::isId($t)) {
                throw P2Http::bad('target_user_ids geçersiz.');
            }
        }
        $targets = array_values(array_unique($targets));

        $admin = AgencyScope::canAdminWrite($c, $ag);
        // Rehber: yalnız atandığı sefere, kişi hedefi olmadan (rehberTripDoc).
        $rehber = !$admin && $targets === [] && $s->policy()->rehberTripDoc($c, ['agency_id' => $ag, 'trip_id' => $trip]);
        Policy::require($admin || $rehber);
        $s->throttle('p2notif:' . $c->uid, 30, 60);

        $db = $s->db();
        AgencyScope::requireAgency($db, $ag);
        AgencyScope::requireTripInAgency($db, $trip, $ag);
        if ($targets !== []) {
            $n = (int)$db->value(
                'SELECT count(*) FROM users WHERE id = ANY(?::text[]) AND agency_id = ? AND deleted_at IS NULL',
                [AgencyScope::arr($targets), $ag]
            );
            if ($n !== count($targets)) {
                throw P2Http::bad('target_user_ids bu acentenin kullanıcıları olmalı.');
            }
        }

        $rows = $db->tx(static function (Db $d) use ($c, $ag, $trip, $title, $message, $targets) {
            $out = [];
            foreach ($targets === [] ? [null] : $targets as $t) {
                $row = $d->one(
                    'INSERT INTO notifications (agency_id, trip_id, target_user_id, title, message, created_by)
                     VALUES (?, ?, ?, ?, ?, ?) RETURNING id, agency_id, trip_id, target_user_id, title, message, created_at',
                    [$ag, $trip, $t, $title, $message, $c->uid]
                );
                // kind + notification_id: uygulamanın Worker push'unda beklediği alanlar (tekilleştirme).
                $data = ['tur' => 'notification', 'ref_id' => $row['id'], 'agency_id' => $ag, 'trip_id' => $trip,
                    'kind' => 'duyuru', 'notification_id' => $row['id']];
                // Hedefleme NotificationTopicService.topicsFor ile aynı: agency_<id>, trip_<seferId>.
                [$kind, $target] = $t !== null ? ['user', $t] : ($trip !== null ? ['topic', 'trip_' . $trip] : ['topic', 'agency_' . $ag]);
                $d->exec(
                    'INSERT INTO push_outbox (target_kind, target, title, body, data, priority, created_by)
                     VALUES (?, ?, ?, ?, ?::jsonb, ?, ?)',
                    [$kind, $target, mb_substr($title, 0, 200), $message, $data, 'high', $c->uid]
                );
                RtEvents::publish($d, $t !== null ? 'user:' . $t : ($trip !== null ? 'trip:' . $trip : 'agency:' . $ag), 'notification_created', $row['id']);
                $out[] = $row;
            }
            // Acente admin ekranları kanaldan yenilensin (sefer/kişi hedefli duyuruda da).
            if ($targets !== [] || $trip !== null) {
                RtEvents::publish($d, 'agency:' . $ag, 'notification_created', $out[0]['id']);
            }
            return $out;
        });
        $items = array_map($dto, $rows);
        return Json::ok(['id' => $items[0]['id'], 'items' => $items], 201);
    });

    // DELETE /v1/notifications/{id}
    $r->delete('/v1/notifications/{id}', static function (Request $q, array $p) use ($s) {
        $c = $s->auth()->authenticate($q);
        if (!P2Http::isId($p['id'])) {
            throw P2Http::notFound();
        }
        $db = $s->db();
        $row = $db->one('SELECT id, agency_id, trip_id FROM notifications WHERE id = ?', [$p['id']]);
        if ($row === null || (!$c->isGlobal() && $row['agency_id'] !== $c->agency)) {
            throw P2Http::notFound();
        }
        Policy::require(AgencyScope::canAdminWrite($c, $row['agency_id']));
        $db->tx(static function (Db $d) use ($row) {
            $d->exec('DELETE FROM notifications WHERE id = ?', [$row['id']]);
            RtEvents::publish($d, 'agency:' . $row['agency_id'], 'notification_deleted', $row['id']);
            if ($row['trip_id'] !== null) {
                RtEvents::publish($d, 'trip:' . $row['trip_id'], 'notification_deleted', $row['id']);
            }
        });
        return Json::ok(['ok' => true]);
    });
};
