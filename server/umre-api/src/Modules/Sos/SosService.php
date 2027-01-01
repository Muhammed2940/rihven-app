<?php
declare(strict_types=1);

namespace UmreApi\Modules\Sos;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/**
 * P5 SOS: sos_alerts. Yetki kaynağı firestore.rules `match /sos_alerts/{id}`:
 *  - okuma: sahibi, sameAgency (acente admini kendi acentesi, genel yönetici hepsi), sosRehberOk, aracı (relayed_by);
 *  - açma: acente misafiri kendi adına (POST /v1/sos) ya da aracı personel (acente admini/rehber) mesh ile
 *    çevrimdışı hacı adına (POST /v1/sos/relay, id 'sos_' + mesh_id);
 *  - güncelleme: sahibi konum/pil/tür ya da kapatma (found|cancelled); personel "gördüm" (sameAgency|sosRehberOk)
 *    ve "çözüldü" (resolved|cancelled; acentenin personeli); aracı konum/pil/tür;
 *  - silme: süper admin (denetim kaydı).
 * Kişi başına tek aktif uyarı: kısmi UNIQUE (sos_one_active_per_user); ikinci açma mevcut uyarıyı döndürür.
 * Açılınca personele push_outbox'a yüksek öncelikli satır (gönderim P6) ve sos:<acente> olayı aynı işlemde.
 */
final class SosService
{
    public const FIELDS = ['id', 'uid', 'agency_id', 'user_name', 'user_tel', 'trip_id', 'trip_name', 'hotel_name', 'status',
        'sos_type', 'battery', 'mesh_id', 'latitude', 'longitude', 'accuracy', 'location_at', 'relayed_by', 'relayed_by_name',
        'acked_by', 'acked_by_name', 'acked_at', 'resolved_by', 'resolved_by_name', 'resolved_at', 'resolution',
        'created_at', 'updated_at'];
    private const TS = ['location_at', 'acked_at', 'resolved_at', 'created_at', 'updated_at'];
    public const TYPES = ['lost', 'health', 'separated', 'unsafe', 'other'];
    /** Konum/pil/tür: sahibi ve aracı güncelleyebilir. */
    private const LOC_KEYS = ['latitude', 'longitude', 'accuracy', 'location_at', 'sos_type', 'battery'];

    public function __construct(private Services $s)
    {
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r): array
    {
        $o = In::dto($r, self::FIELDS, self::TS);
        foreach (['latitude', 'longitude', 'accuracy'] as $k) {
            $o[$k] = $o[$k] === null ? null : (float)$o[$k];
        }
        $o['battery'] = $o['battery'] === null ? null : (int)$o['battery'];
        return $o;
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    // ---------------------------------------------------------------- yetki

    /** sosRehberOk: atandığı sefer ya da sahibin rehber_uid'i (aynı acente). @param array<string,mixed> $a */
    private function rehberOk(Ctx $c, array $a): bool
    {
        if ($c->role !== 'rehber' || $c->agency === null) {
            return false;
        }
        if ($this->s->policy()->tripOf($c, $a['trip_id'] ?? null)) {
            return true;
        }
        return $a['agency_id'] === $c->agency
            && $this->s->db()->value('SELECT rehber_uid FROM users WHERE id = ?', [$a['uid']]) === $c->uid;
    }

    /** sosAgencyStaff: sameAgency ya da aynı acentenin rehberi. @param array<string,mixed> $a */
    private static function agencyStaff(Ctx $c, array $a): bool
    {
        return Policy::sameAgency($c, $a['agency_id']) || ($c->role === 'rehber' && $c->agency !== null && $c->agency === $a['agency_id']);
    }

    /** @param array<string,mixed> $a */
    public function canRead(Ctx $c, array $a): bool
    {
        return $a['uid'] === $c->uid || Policy::sameAgency($c, $a['agency_id']) || $this->rehberOk($c, $a)
            || ($a['relayed_by'] ?? null) === $c->uid;
    }

    /** sos:<acente> kanalı: acentenin personeli (acente admini, rehber) ve genel yönetici. */
    public static function canWatch(Ctx $c, string $agency): bool
    {
        return Policy::sameAgency($c, $agency) || ($c->role === 'rehber' && $c->agency === $agency);
    }

    // ---------------------------------------------------------------- doğrulama

    /**
     * Konum/pil/tür alanları (yalnız gövdede olanlar). latitude ve longitude birlikte.
     * @param array<string,mixed> $b @return array<string,mixed> sütun => değer
     */
    private static function locFields(array $b): array
    {
        $o = [];
        if (array_key_exists('latitude', $b) || array_key_exists('longitude', $b)) {
            $lat = In::optFloat($b, 'latitude', -90, 90);
            $lng = In::optFloat($b, 'longitude', -180, 180);
            if (($lat === null) !== ($lng === null)) {
                throw In::bad('latitude ve longitude birlikte verilmeli.');
            }
            $o['latitude'] = $lat;
            $o['longitude'] = $lng;
        }
        if (array_key_exists('accuracy', $b)) {
            $o['accuracy'] = In::optFloat($b, 'accuracy', 0, 1e7);
        }
        if (array_key_exists('location_at', $b)) {
            $o['location_at'] = In::optTs($b, 'location_at');
        }
        if (array_key_exists('battery', $b)) {
            $o['battery'] = In::optInt($b, 'battery', 0, 100);
        }
        if (array_key_exists('sos_type', $b)) {
            $t = $b['sos_type'];
            if ($t !== null && !in_array($t, self::TYPES, true)) {
                throw In::bad('sos_type geçersiz.');
            }
            $o['sos_type'] = $t;
        }
        return $o;
    }

    /** @param array<string,mixed> $b */
    private static function meshId(array $b, bool $required): ?string
    {
        $m = $b['mesh_id'] ?? null;
        if ($m === null || $m === '') {
            if ($required) {
                throw In::bad('mesh_id gerekli.');
            }
            return null;
        }
        if (!is_string($m) || preg_match('/^[0-9a-f]{16}$/D', $m) !== 1) {
            throw In::bad('mesh_id 16 küçük onaltılık karakter olmalı.');
        }
        return $m;
    }

    /** @param array<string,mixed> $b @param list<string> $allowed */
    private static function onlyKeys(array $b, array $allowed): void
    {
        $extra = array_diff(array_keys($b), $allowed);
        if ($extra !== []) {
            throw In::bad('İzin verilmeyen alan: ' . implode(', ', $extra) . '.');
        }
    }

    // ---------------------------------------------------------------- açma

    /**
     * POST /v1/sos: acente misafiri kendi adına.
     * @param array<string,mixed> $b
     * @return array{alert:array<string,mixed>,created:bool}
     */
    public function create(Ctx $c, array $b): array
    {
        if ($c->role !== 'misafir' || $c->agency === null) {
            throw Policy::forbidden('SOS uyarısı yalnız acente misafiri tarafından açılır.');
        }
        self::onlyKeys($b, ['user_name', 'user_tel', 'trip_id', 'trip_name', 'hotel_name', ...self::LOC_KEYS, 'mesh_id']);
        $mesh = self::meshId($b, false);
        return $this->open($c, $c->uid, $c->agency, $b, $mesh, null);
    }

    /**
     * POST /v1/sos/relay: aracı personel (acente admini ya da rehber) çevrimdışı hacının mesh SOS'unu taşır.
     * Belge yoksa açar; varsa (aynı mesh_id) aktifken konum/pil/tür ve aracı bilgisini tazeler.
     * @param array<string,mixed> $b
     * @return array{alert:array<string,mixed>,created:bool}
     */
    public function relay(Ctx $c, array $b): array
    {
        if (!($c->isAgencyAdmin() || $c->role === 'rehber') || $c->agency === null) {
            throw Policy::forbidden('SOS aktarımı yalnız acente personeli tarafından yapılır.');
        }
        self::onlyKeys($b, ['uid', 'user_name', 'user_tel', 'trip_id', 'trip_name', 'hotel_name', ...self::LOC_KEYS, 'mesh_id']);
        $uid = In::id($b, 'uid');
        $mesh = (string)self::meshId($b, true);
        if ($uid === $c->uid) {
            throw In::bad('Kendi adınıza aktarım yapılamaz; POST /v1/sos kullanın.');
        }
        $ag = $this->s->db()->value('SELECT agency_id FROM users WHERE id = ? AND deleted_at IS NULL', [$uid]);
        if ($ag !== $c->agency) {
            throw Policy::forbidden('Kişi sizin acentenizde değil.');
        }
        return $this->open($c, $uid, $c->agency, $b, $mesh, $c);
    }

    /**
     * @param array<string,mixed> $b
     * @return array{alert:array<string,mixed>,created:bool}
     */
    private function open(Ctx $c, string $uid, string $agency, array $b, ?string $mesh, ?Ctx $relayer): array
    {
        $loc = self::locFields($b);
        $trip = In::optId($b, 'trip_id');
        $vals = [
            'user_name' => In::optStr($b, 'user_name', 100),
            'user_tel' => In::optStr($b, 'user_tel', 30),
            'trip_name' => In::optStr($b, 'trip_name', 150),
            'hotel_name' => In::optStr($b, 'hotel_name', 150),
        ];
        $now = $this->now();
        $res = $this->s->db()->tx(function (Db $d) use ($c, $uid, $agency, $loc, $trip, $vals, $mesh, $relayer, $now): array {
            if ($mesh !== null) {
                $ex = $d->one('SELECT * FROM sos_alerts WHERE id = ? FOR UPDATE', ['sos_' . $mesh]);
                if ($ex !== null) {
                    if ($ex['uid'] !== $uid) {
                        throw new ApiException(409, 'mesh_conflict', 'Bu mesh kimliği başka bir kişiye ait.');
                    }
                    if ($relayer !== null && $ex['status'] === 'active' && $loc !== []) {
                        $ex = $this->applyRelay($d, $relayer, $ex, $loc, $now);
                    }
                    return [$ex, false];
                }
            }
            $u = $d->one('SELECT user_name, user_tel, mekke_seferi_id, medine_seferi_id FROM users WHERE id = ?', [$uid]) ?? [];
            if ($trip !== null && $d->value('SELECT 1 FROM trips WHERE id = ? AND agency_id = ?', [$trip, $agency]) === null) {
                $trip = null;
            }
            $row = [
                'id' => $mesh !== null ? 'sos_' . $mesh : bin2hex(random_bytes(10)),
                'uid' => $uid,
                'agency_id' => $agency,
                'user_name' => $vals['user_name'] ?? mb_substr((string)($u['user_name'] ?? ''), 0, 100),
                'user_tel' => $vals['user_tel'] ?? ($u['user_tel'] ?? null),
                'trip_id' => $trip,
                'trip_name' => $vals['trip_name'],
                'hotel_name' => $vals['hotel_name'],
                'status' => 'active',
                'mesh_id' => $mesh,
                'relayed_by' => $relayer?->uid,
                'relayed_by_name' => $relayer !== null ? mb_substr($relayer->name(), 0, 100) : null,
                'created_at' => Db::ts($now),
                'updated_at' => Db::ts($now),
            ] + $loc;
            $cols = array_keys($row);
            $ins = $d->one(
                'INSERT INTO sos_alerts (' . implode(', ', $cols) . ') VALUES (' . implode(', ', array_fill(0, count($cols), '?'))
                . ') ON CONFLICT DO NOTHING RETURNING *',
                array_values($row)
            );
            if ($ins === null) {
                // Kişinin zaten aktif uyarısı var (ya da aynı mesh kimliği yarışta yazıldı): onu döndür.
                $ex = $d->one("SELECT * FROM sos_alerts WHERE uid = ? AND status = 'active'", [$uid])
                    ?? ($mesh !== null ? $d->one('SELECT * FROM sos_alerts WHERE id = ?', ['sos_' . $mesh]) : null);
                if ($ex === null) {
                    throw new ApiException(409, 'conflict', 'SOS uyarısı açılamadı, tekrar deneyin.');
                }
                return [$ex, false];
            }
            $this->enqueuePush($d, $ins, $c->uid);
            $this->signal($d, $ins, 'sos.created');
            return [$ins, true];
        });
        return ['alert' => self::dto($res[0]), 'created' => $res[1]];
    }

    /** Personele SOS push'u (P6 gönderir): acente adminleri + uyarıyı görebilen rehberler, kişi başına satır. @param array<string,mixed> $a */
    private function enqueuePush(Db $d, array $a, string $actorUid): void
    {
        $staff = $d->all(
            "SELECT u.id FROM users u
              WHERE u.agency_id = ? AND u.deleted_at IS NULL AND NOT u.disabled AND u.id <> ?
                AND (u.user_type = 'acente_admin'
                     OR (u.user_type = 'rehber' AND (
                            EXISTS (SELECT 1 FROM trip_managers tm WHERE tm.user_id = u.id AND tm.agency_id = u.agency_id AND tm.trip_id = ?)
                         OR EXISTS (SELECT 1 FROM users o WHERE o.id = ? AND o.rehber_uid = u.id))))
              ORDER BY u.id",
            [$a['agency_id'], $a['uid'], $a['trip_id'], $a['uid']]
        );
        if ($staff === []) {
            return;
        }
        $name = (string)($a['user_name'] ?? '');
        $title = mb_substr('ACİL SOS: ' . ($name !== '' ? $name : 'Misafir') . ' kayboldu', 0, 200);
        $maps = $a['latitude'] !== null ? sprintf('https://maps.google.com/?q=%.6F,%.6F', (float)$a['latitude'], (float)$a['longitude']) : null;
        $body = implode(' · ', array_filter([(string)($a['trip_name'] ?? ''), $maps ?? 'Konum bekleniyor', 'Uygulamayı açıp arayın.'], static fn($x) => $x !== ''));
        // kind + sos_id: uygulama bildirime dokununca SOS ekranını bunlarla açar.
        $data = json_encode(['tur' => 'sos', 'ref_id' => $a['id'], 'agency_id' => $a['agency_id'],
            'kind' => 'sos', 'sos_id' => $a['id']], JSON_UNESCAPED_UNICODE);
        $rows = [];
        $p = [];
        foreach ($staff as $s) {
            $rows[] = "('user', ?, ?, ?, ?::jsonb, 'high', ?, ?, ?)";
            array_push($p, $s['id'], $title, $body, $data, $actorUid, Db::ts($this->now()), Db::ts($this->now()));
        }
        $d->exec('INSERT INTO push_outbox (target_kind, target, title, body, data, priority, created_by, created_at, not_before) VALUES '
            . implode(', ', $rows), $p);
    }

    /** sos:<acente> + user:<sahip> (+ aracı) olayları. @param array<string,mixed> $a */
    private function signal(Db $d, array $a, string $tur): void
    {
        RtEvents::publish($d, 'sos:' . $a['agency_id'], $tur, $a['id'], ['status' => $a['status']]);
        RtEvents::publish($d, 'user:' . $a['uid'], $tur, $a['id'], ['status' => $a['status']]);
        if (($a['relayed_by'] ?? null) !== null && $a['relayed_by'] !== $a['uid']) {
            RtEvents::publish($d, 'user:' . $a['relayed_by'], $tur, $a['id'], ['status' => $a['status']]);
        }
    }

    /**
     * @param array<string,mixed> $set sütun => değer
     * @return array<string,mixed> güncel satır
     */
    private function update(Db $d, string $id, array $set, int $now): array
    {
        $set['updated_at'] = Db::ts($now);
        $sql = implode(', ', array_map(static fn(string $k): string => "$k = ?", array_keys($set)));
        $row = $d->one("UPDATE sos_alerts SET $sql WHERE id = ? RETURNING *", [...array_values($set), $id]);
        if ($row === null) {
            throw In::notFound('SOS uyarısı');
        }
        return $row;
    }

    /** @param array<string,mixed> $ex @param array<string,mixed> $loc @return array<string,mixed> */
    private function applyRelay(Db $d, Ctx $c, array $ex, array $loc, int $now): array
    {
        if (!self::agencyStaff($c, $ex)) {
            throw Policy::forbidden();
        }
        $row = $this->update($d, $ex['id'], $loc + ['relayed_by' => $c->uid, 'relayed_by_name' => mb_substr($c->name(), 0, 100)], $now);
        $this->signal($d, $row, 'sos.updated');
        return $row;
    }

    /** @return array<string,mixed> */
    private function lock(Db $d, string $id): array
    {
        $a = $d->one('SELECT * FROM sos_alerts WHERE id = ? FOR UPDATE', [$id]);
        if ($a === null) {
            throw In::notFound('SOS uyarısı');
        }
        return $a;
    }

    private static function closed(): ApiException
    {
        return new ApiException(409, 'sos_closed', 'Bu SOS uyarısı kapanmış.');
    }

    // ---------------------------------------------------------------- güncelleme

    /**
     * PATCH /v1/sos/{id}: sahibi konum/pil/tür günceller ya da kapatır ({status:'resolved', resolution:'found'|'cancelled'}).
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function patchOwn(Ctx $c, string $id, array $b): array
    {
        self::onlyKeys($b, [...self::LOC_KEYS, 'status', 'resolution']);
        $loc = self::locFields($b);
        $status = $b['status'] ?? 'active';
        if (!in_array($status, ['active', 'resolved'], true)) {
            throw In::bad('status active ya da resolved olmalı.');
        }
        $res = $b['resolution'] ?? null;
        if ($status === 'resolved' && !in_array($res, ['found', 'cancelled'], true)) {
            throw In::bad('resolution found ya da cancelled olmalı.');
        }
        if ($status === 'active' && $res !== null) {
            throw In::bad('resolution yalnız kapatırken verilir.');
        }
        $now = $this->now();
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $loc, $status, $res, $now): array {
            $a = $this->lock($d, $id);
            if ($a['uid'] !== $c->uid) {
                if ($this->canRead($c, $a)) {
                    throw Policy::forbidden();
                }
                throw In::notFound('SOS uyarısı');
            }
            if ($a['status'] !== 'active') {
                throw self::closed();
            }
            $set = $loc;
            if ($status === 'resolved') {
                $set += ['status' => 'resolved', 'resolution' => $res, 'resolved_by' => $c->uid,
                    'resolved_by_name' => mb_substr($c->name(), 0, 100), 'resolved_at' => Db::ts($now)];
            }
            if ($set === []) {
                return $a;
            }
            $row = $this->update($d, $id, $set, $now);
            $this->signal($d, $row, $status === 'resolved' ? 'sos.resolved' : 'sos.updated');
            return $row;
        }));
    }

    /** POST /v1/sos/{id}/ack: "gördüm" (sameAgency ya da sosRehberOk). @return array<string,mixed> */
    public function ack(Ctx $c, string $id): array
    {
        $now = $this->now();
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $now): array {
            $a = $this->lock($d, $id);
            if (!(Policy::sameAgency($c, $a['agency_id']) || $this->rehberOk($c, $a))) {
                throw $this->canRead($c, $a) ? Policy::forbidden() : In::notFound('SOS uyarısı');
            }
            if ($a['status'] !== 'active') {
                throw self::closed();
            }
            $row = $this->update($d, $id, ['acked_by' => $c->uid, 'acked_by_name' => mb_substr($c->name(), 0, 100), 'acked_at' => Db::ts($now)], $now);
            $this->signal($d, $row, 'sos.acked');
            return $row;
        }));
    }

    /** POST /v1/sos/{id}/resolve {resolution?: resolved|cancelled}: acentenin personeli. @param array<string,mixed> $b @return array<string,mixed> */
    public function resolve(Ctx $c, string $id, array $b): array
    {
        $res = $b['resolution'] ?? 'resolved';
        if (!in_array($res, ['resolved', 'cancelled'], true)) {
            throw In::bad('resolution resolved ya da cancelled olmalı.');
        }
        $now = $this->now();
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $res, $now): array {
            $a = $this->lock($d, $id);
            if (!self::agencyStaff($c, $a)) {
                throw $this->canRead($c, $a) ? Policy::forbidden() : In::notFound('SOS uyarısı');
            }
            if ($a['status'] !== 'active') {
                throw self::closed();
            }
            $row = $this->update($d, $id, ['status' => 'resolved', 'resolution' => $res, 'resolved_by' => $c->uid,
                'resolved_by_name' => mb_substr($c->name(), 0, 100), 'resolved_at' => Db::ts($now)], $now);
            $this->signal($d, $row, 'sos.resolved');
            return $row;
        }));
    }

    /** DELETE /v1/sos/{id}: yalnız süper admin; denetim kaydı. */
    public function delete(Ctx $c, string $id): void
    {
        Policy::require($c->isSuper());
        $this->s->db()->tx(function (Db $d) use ($c, $id): void {
            $a = $this->lock($d, $id);
            $d->exec('DELETE FROM sos_alerts WHERE id = ?', [$id]);
            $this->s->audit()->record($c->actor(), 'sos_delete', 'sos_alert', $id, ['agency_id' => $a['agency_id'], 'uid' => $a['uid'], 'status' => $a['status']]);
            RtEvents::publish($d, 'sos:' . $a['agency_id'], 'sos.deleted', $id);
        });
    }

    // ---------------------------------------------------------------- okuma

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        $a = $this->s->db()->one('SELECT * FROM sos_alerts WHERE id = ?', [$id]);
        if ($a === null || !$this->canRead($c, $a)) {
            throw In::notFound('SOS uyarısı');
        }
        return self::dto($a);
    }

    /**
     * GET /v1/sos?agency_id=&status=&trip_id=&uid=&limit=: görünen uyarılar (yeniden eskiye).
     * @param array<string,mixed> $q
     * @return list<array<string,mixed>>
     */
    public function list(Ctx $c, array $q): array
    {
        $ag = In::qId($q, 'agency_id');
        $trip = In::qId($q, 'trip_id');
        $uid = In::qId($q, 'uid');
        $status = $q['status'] ?? null;
        if ($status !== null && $status !== '' && !in_array($status, ['active', 'resolved'], true)) {
            throw In::bad('status active ya da resolved olmalı.');
        }
        $limit = isset($q['limit']) && is_string($q['limit']) && ctype_digit($q['limit']) ? max(1, min(500, (int)$q['limit'])) : 200;
        $w = [];
        $p = [];
        // Görünürlük (canRead ile aynı).
        $vis = ['a.uid = ?', 'a.relayed_by = ?'];
        array_push($p, $c->uid, $c->uid);
        if ($c->isGlobal()) {
            $vis[] = 'TRUE';
        } elseif ($c->isAgencyAdmin() && $c->agency !== null) {
            $vis[] = 'a.agency_id = ?';
            $p[] = $c->agency;
        } elseif ($c->role === 'rehber' && $c->agency !== null) {
            $vis[] = 'EXISTS (SELECT 1 FROM trip_managers tm WHERE tm.trip_id = a.trip_id AND tm.user_id = ? AND tm.agency_id = ?)';
            $vis[] = '(a.agency_id = ? AND EXISTS (SELECT 1 FROM users o WHERE o.id = a.uid AND o.rehber_uid = ?))';
            array_push($p, $c->uid, $c->agency, $c->agency, $c->uid);
        }
        $w[] = '(' . implode(' OR ', $vis) . ')';
        foreach (['agency_id' => $ag, 'trip_id' => $trip, 'uid' => $uid] as $k => $v) {
            if ($v !== null) {
                $w[] = "a.$k = ?";
                $p[] = $v;
            }
        }
        if ($status !== null && $status !== '') {
            $w[] = 'a.status = ?';
            $p[] = $status;
        }
        $rows = $this->s->db()->all('SELECT a.* FROM sos_alerts a WHERE ' . implode(' AND ', $w) . " ORDER BY a.created_at DESC, a.id LIMIT $limit", $p);
        return array_map(self::dto(...), $rows);
    }
}
