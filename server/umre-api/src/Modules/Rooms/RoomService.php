<?php
declare(strict_types=1);

namespace UmreApi\Modules\Rooms;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Trips\AgencyScope;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/** Odalar. Acente otelden gelir; rehber otelin seferine atanmışsa okur. */
final class RoomService
{
    public const FIELDS = ['id', 'agency_id', 'hotel_id', 'room_number', 'capacity', 'gender', 'note', 'created_at', 'updated_at'];
    public const INPUT = ['agency_id', 'hotel_id', 'room_number', 'capacity', 'gender', 'note'];
    private const HOTEL_TRIP = '(SELECT h.trip_id FROM hotels h WHERE h.id = r.hotel_id)';

    private AgencyScope $scope;

    public function __construct(private Services $s)
    {
        $this->scope = new AgencyScope($s);
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r): array
    {
        $o = In::dto($r, self::FIELDS);
        $o['capacity'] = $r['capacity'] === null ? 0 : (int)$r['capacity'];
        return $o;
    }

    private function now(): string
    {
        return Db::ts($this->s->clock->now());
    }

    /** @return array<string,mixed>|null oda + otelin seferi (hotel_trip) */
    private function load(Db $d, string $id, bool $lock = false): ?array
    {
        return $d->one('SELECT r.*, ' . self::HOTEL_TRIP . ' AS hotel_trip FROM rooms r WHERE r.id = ?' . ($lock ? ' FOR UPDATE OF r' : ''), [$id]);
    }

    private static function publish(Db $d, string $agency, string $id, string $tur): void
    {
        RtEvents::publish($d, 'agency:' . $agency, $tur, $id);
    }

    /** @param array<string,mixed> $q @return list<array<string,mixed>> */
    public function list(Ctx $c, array $q): array
    {
        $p = [];
        $w = $this->scope->where($c, In::qId($q, 'agency_id'), 'r.agency_id', self::HOTEL_TRIP, $p);
        if ($w === null) {
            throw Policy::forbidden();
        }
        if (($h = In::qId($q, 'hotel_id')) !== null) {
            $w .= ' AND r.hotel_id = ?';
            $p[] = $h;
        }
        return array_map([self::class, 'dto'], $this->s->db()->all("SELECT r.* FROM rooms r WHERE $w ORDER BY r.room_number, r.id", $p));
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        $r = $this->load($this->s->db(), $id);
        if ($r === null || !$this->scope->canRead($c, $r['agency_id'], $r['hotel_trip'])) {
            throw In::notFound('Oda');
        }
        return self::dto($r);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    private function fields(array $b, bool $create): array
    {
        $f = [];
        if ($create || array_key_exists('room_number', $b)) {
            $v = $b['room_number'] ?? null;
            if (is_int($v)) {
                $b['room_number'] = (string)$v;
            }
            $f['room_number'] = In::str($b, 'room_number', 40);
        }
        if (array_key_exists('capacity', $b)) {
            $f['capacity'] = In::optInt($b, 'capacity', 0, 1000);
        }
        if (array_key_exists('gender', $b)) {
            $f['gender'] = In::optStr($b, 'gender', 20);
        }
        if (array_key_exists('note', $b)) {
            $f['note'] = In::optStr($b, 'note', 2000);
        }
        return $f;
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, array $b): array
    {
        Json::only($b, self::INPUT);
        $hotelId = In::id($b, 'hotel_id');
        $f = $this->fields($b, true);
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $b, $hotelId, $f) {
            $h = $d->one('SELECT * FROM hotels WHERE id = ?', [$hotelId]);
            if ($h === null || !$this->scope->canRead($c, $h['agency_id'], $h['trip_id'])) {
                throw In::notFound('Otel');
            }
            Policy::require(Policy::sameAgency($c, $h['agency_id']));
            if (isset($b['agency_id']) && $b['agency_id'] !== $h['agency_id']) {
                throw In::bad('agency_id otelin acentesi olmalı.');
            }
            $f += ['hotel_id' => $hotelId, 'agency_id' => $h['agency_id'], 'created_at' => $this->now(), 'updated_at' => $this->now()];
            $r = $d->one('INSERT INTO rooms (' . implode(', ', array_keys($f)) . ') VALUES (' . implode(', ', array_fill(0, count($f), '?')) . ') RETURNING *', array_values($f));
            self::publish($d, (string)$h['agency_id'], (string)$r['id'], 'room_updated');
            return $r;
        }));
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $id, array $b): array
    {
        Json::only($b, self::INPUT);
        $f = $this->fields($b, false);
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $b, $f) {
            $r = $this->load($d, $id, true);
            if ($r === null || !$this->scope->canRead($c, $r['agency_id'], $r['hotel_trip'])) {
                throw In::notFound('Oda');
            }
            Policy::require(Policy::sameAgency($c, $r['agency_id']));
            if (array_key_exists('agency_id', $b) && $b['agency_id'] !== $r['agency_id']) {
                throw In::bad('Odanın acentesi değiştirilemez.');
            }
            if (array_key_exists('hotel_id', $b) && $b['hotel_id'] !== $r['hotel_id']) {
                $hid = In::id($b, 'hotel_id');
                if ($d->value('SELECT 1 FROM hotels WHERE id = ? AND agency_id = ?', [$hid, $r['agency_id']]) === null) {
                    throw In::bad('hotel_id bu acentenin oteli değil.');
                }
                $f['hotel_id'] = $hid;
            }
            if ($f === []) {
                return $r;
            }
            $f['updated_at'] = $this->now();
            $cols = array_map(static fn($k) => "$k = ?", array_keys($f));
            $n = $d->one('UPDATE rooms SET ' . implode(', ', $cols) . ' WHERE id = ? RETURNING *', [...array_values($f), $id]);
            if (isset($f['hotel_id'])) {
                // Oda başka otele taşındı: eski otel atamasıyla çelişen kişi atamaları kalkar.
                foreach (['mekke', 'medine'] as $city) {
                    $d->exec("UPDATE users SET {$city}_oda_id = NULL WHERE {$city}_oda_id = ? AND {$city}_otel_id IS DISTINCT FROM ?", [$id, $f['hotel_id']]);
                }
            }
            self::publish($d, (string)$r['agency_id'], $id, 'room_updated');
            return $n;
        }));
    }

    public function delete(Ctx $c, string $id): void
    {
        $this->s->db()->tx(function (Db $d) use ($c, $id) {
            $r = $this->load($d, $id, true);
            if ($r === null || !$this->scope->canRead($c, $r['agency_id'], $r['hotel_trip'])) {
                throw In::notFound('Oda');
            }
            Policy::require(Policy::sameAgency($c, $r['agency_id']));
            $d->exec('DELETE FROM rooms WHERE id = ?', [$id]); // users.*_oda_id: FK ON DELETE SET NULL
            self::publish($d, (string)$r['agency_id'], $id, 'room_deleted');
        });
    }
}
