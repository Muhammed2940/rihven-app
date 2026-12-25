<?php
declare(strict_types=1);

namespace UmreApi\Modules\Trips;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/** Seferler ve sefer yöneticileri/rehberleri (trip_managers). */
final class TripService
{
    public const FIELDS = ['id', 'agency_id', 'name', 'location', 'start_date', 'end_date', 'note', 'created_at', 'updated_at'];
    public const TS = ['start_date', 'end_date', 'created_at', 'updated_at'];
    /** Sefere atanabilen roller. */
    public const MANAGER_TYPES = ['acente_admin', 'rehber', 'yonetici', 'super_admin'];

    private AgencyScope $scope;

    public function __construct(private Services $s)
    {
        $this->scope = new AgencyScope($s);
    }

    /** @param array<string,mixed> $t @return array<string,mixed> */
    public static function dto(array $t): array
    {
        return In::dto($t, self::FIELDS, self::TS);
    }

    private function now(): string
    {
        return Db::ts($this->s->clock->now());
    }

    private static function publish(Db $d, string $agency, string $trip, string $tur): void
    {
        RtEvents::publish($d, 'agency:' . $agency, $tur, $trip);
        RtEvents::publish($d, 'trip:' . $trip, $tur, $trip);
    }

    /** @param array<string,mixed> $q @return list<array<string,mixed>> */
    public function list(Ctx $c, array $q): array
    {
        $p = [];
        $w = $this->scope->where($c, In::qId($q, 'agency_id'), 't.agency_id', 't.id', $p);
        if ($w === null) {
            throw Policy::forbidden();
        }
        return array_map([self::class, 'dto'], $this->s->db()->all(
            "SELECT t.* FROM trips t WHERE $w ORDER BY t.start_date NULLS LAST, t.name, t.id",
            $p
        ));
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        $t = $this->s->db()->one('SELECT * FROM trips WHERE id = ?', [$id]);
        if ($t === null || !$this->scope->canRead($c, $t['agency_id'], $id)) {
            throw In::notFound('Sefer');
        }
        return self::dto($t);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    private function fields(array $b, bool $create): array
    {
        $f = [];
        if ($create || array_key_exists('name', $b)) {
            $f['name'] = In::str($b, 'name', 160);
        }
        if ($create || array_key_exists('location', $b)) {
            $f['location'] = In::str($b, 'location', 40);
        }
        foreach (['start_date', 'end_date'] as $k) {
            if (array_key_exists($k, $b)) {
                $f[$k] = In::optTs($b, $k);
            }
        }
        if (array_key_exists('note', $b)) {
            $f['note'] = In::optStr($b, 'note', 2000);
        }
        return $f;
    }

    private static function checkDates(?string $start, ?string $end): void
    {
        if ($start !== null && $end !== null && strtotime($end) < strtotime($start)) {
            throw In::bad('Bitiş tarihi başlangıçtan önce olamaz.');
        }
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, array $b): array
    {
        Json::only($b, ['agency_id', 'name', 'location', 'start_date', 'end_date', 'note']);
        $agency = $this->scope->writeAgency($c, In::optId($b, 'agency_id'));
        $f = $this->fields($b, true) + ['start_date' => null, 'end_date' => null];
        self::checkDates($f['start_date'], $f['end_date']);
        $f += ['agency_id' => $agency, 'created_at' => $this->now(), 'updated_at' => $this->now()];
        return self::dto($this->s->db()->tx(function (Db $d) use ($f, $agency) {
            $t = $d->one('INSERT INTO trips (' . implode(', ', array_keys($f)) . ') VALUES (' . implode(', ', array_fill(0, count($f), '?')) . ') RETURNING *', array_values($f));
            self::publish($d, $agency, (string)$t['id'], 'trip_updated');
            return $t;
        }));
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $id, array $b): array
    {
        Json::only($b, ['agency_id', 'name', 'location', 'start_date', 'end_date', 'note']);
        $f = $this->fields($b, false);
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $b, $f) {
            $t = $d->one('SELECT * FROM trips WHERE id = ? FOR UPDATE', [$id]);
            if ($t === null || !$this->scope->canRead($c, $t['agency_id'], $id)) {
                throw In::notFound('Sefer');
            }
            Policy::require(Policy::sameAgency($c, $t['agency_id']));
            if (array_key_exists('agency_id', $b) && $b['agency_id'] !== $t['agency_id']) {
                throw In::bad('Seferin acentesi değiştirilemez.');
            }
            if ($f === []) {
                return $t;
            }
            $after = array_merge($t, $f);
            self::checkDates($after['start_date'], $after['end_date']);
            $f['updated_at'] = $this->now();
            $cols = array_map(static fn($k) => "$k = ?", array_keys($f));
            $t = $d->one('UPDATE trips SET ' . implode(', ', $cols) . ' WHERE id = ? RETURNING *', [...array_values($f), $id]);
            self::publish($d, (string)$t['agency_id'], $id, 'trip_updated');
            return $t;
        }));
    }

    /** Sefer silinir: kişilerin o şehirdeki sefer/otel/oda atamaları ve yönetici kayıtları kalkar. */
    public function delete(Ctx $c, string $id): void
    {
        $this->s->db()->tx(function (Db $d) use ($c, $id) {
            $t = $d->one('SELECT * FROM trips WHERE id = ? FOR UPDATE', [$id]);
            if ($t === null || !$this->scope->canRead($c, $t['agency_id'], $id)) {
                throw In::notFound('Sefer');
            }
            Policy::require(Policy::sameAgency($c, $t['agency_id']));
            foreach (['mekke', 'medine'] as $city) {
                $d->exec("UPDATE users SET {$city}_seferi_id = NULL, {$city}_otel_id = NULL, {$city}_oda_id = NULL, updated_at = ?
                          WHERE {$city}_seferi_id = ?", [$this->now(), $id]);
            }
            $d->exec('DELETE FROM trips WHERE id = ?', [$id]);
            self::publish($d, (string)$t['agency_id'], $id, 'trip_deleted');
        });
    }

    // ------------------------------------------------------------------ sefer yöneticileri

    /** @param array<string,mixed> $m @return array<string,mixed> */
    private static function tmDto(array $m): array
    {
        return In::dto($m, ['id', 'trip_id', 'user_id', 'agency_id', 'created_at'], ['created_at']);
    }

    /** GET /v1/trip-managers?trip_id=&user_id=&agency_id= @param array<string,mixed> $q @return list<array<string,mixed>> */
    public function managers(Ctx $c, array $q): array
    {
        $p = [];
        $where = [];
        $agency = In::qId($q, 'agency_id');
        $user = In::qId($q, 'user_id');
        if ($c->isGlobal()) {
            if ($agency !== null) {
                $where[] = 'agency_id = ?';
                $p[] = $agency;
            }
        } else {
            Policy::require($c->agency !== null && ($agency === null || $agency === $c->agency));
            $where[] = 'agency_id = ?';
            $p[] = $c->agency;
            if ($c->is('rehber')) {
                Policy::require($user === null || $user === $c->uid);
                $user = $c->uid; // rehber yalnız kendi atamaları
            }
        }
        if (($t = In::qId($q, 'trip_id')) !== null) {
            $where[] = 'trip_id = ?';
            $p[] = $t;
        }
        if ($user !== null) {
            $where[] = 'user_id = ?';
            $p[] = $user;
        }
        $sql = 'SELECT * FROM trip_managers' . ($where === [] ? '' : ' WHERE ' . implode(' AND ', $where)) . ' ORDER BY trip_id, user_id';
        return array_map([self::class, 'tmDto'], $this->s->db()->all($sql, $p));
    }

    /** POST /v1/trip-managers {trip_id, user_id}: kimlik sabit `<trip>_<user>`; varsa dokunulmaz. @param array<string,mixed> $b @return array<string,mixed> */
    public function assign(Ctx $c, array $b): array
    {
        Json::only($b, ['trip_id', 'user_id', 'agency_id']);
        $tripId = In::id($b, 'trip_id');
        $uid = In::id($b, 'user_id');
        return $this->s->db()->tx(function (Db $d) use ($c, $b, $tripId, $uid) {
            $t = $d->one('SELECT * FROM trips WHERE id = ?', [$tripId]);
            if ($t === null || !$this->scope->canRead($c, $t['agency_id'], $tripId)) {
                throw In::notFound('Sefer');
            }
            Policy::require(Policy::sameAgency($c, $t['agency_id']));
            if (isset($b['agency_id']) && $b['agency_id'] !== $t['agency_id']) {
                throw In::bad('agency_id seferin acentesi olmalı.');
            }
            $u = $d->one('SELECT * FROM users WHERE id = ? AND deleted_at IS NULL', [$uid]);
            if ($u === null || !in_array($u['user_type'], self::MANAGER_TYPES, true)
                || !($u['agency_id'] === $t['agency_id'] || in_array($u['user_type'], ['yonetici', 'super_admin'], true))) {
                throw In::bad('Sefere yalnız aynı acentenin yöneticisi/rehberi atanabilir.');
            }
            $id = $tripId . '_' . $uid;
            if (strlen($id) > 128) {
                throw In::bad('Kimlik çok uzun.');
            }
            $m = $d->one(
                'INSERT INTO trip_managers (id, trip_id, user_id, agency_id, created_at) VALUES (?, ?, ?, ?, ?)
                 ON CONFLICT (trip_id, user_id) DO NOTHING RETURNING *',
                [$id, $tripId, $uid, $t['agency_id'], $this->now()]
            );
            if ($m === null) {
                return self::tmDto((array)$d->one('SELECT * FROM trip_managers WHERE trip_id = ? AND user_id = ?', [$tripId, $uid]));
            }
            self::publish($d, (string)$t['agency_id'], $tripId, 'trip_managers_changed');
            RtEvents::publish($d, 'user:' . $uid, 'trip_managers_changed', $tripId);
            return self::tmDto($m);
        });
    }

    public function unassign(Ctx $c, string $tripId, string $uid): void
    {
        $this->s->db()->tx(function (Db $d) use ($c, $tripId, $uid) {
            $t = $d->one('SELECT * FROM trips WHERE id = ?', [$tripId]);
            if ($t === null || !$this->scope->canRead($c, $t['agency_id'], $tripId)) {
                throw In::notFound('Sefer');
            }
            Policy::require(Policy::sameAgency($c, $t['agency_id']));
            if ($d->exec('DELETE FROM trip_managers WHERE trip_id = ? AND user_id = ?', [$tripId, $uid]) > 0) {
                self::publish($d, (string)$t['agency_id'], $tripId, 'trip_managers_changed');
                RtEvents::publish($d, 'user:' . $uid, 'trip_managers_changed', $tripId);
            }
        });
    }
}
