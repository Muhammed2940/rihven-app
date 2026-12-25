<?php
declare(strict_types=1);

namespace UmreApi\Modules\Hotels;

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Modules\Trips\AgencyScope;
use UmreApi\Modules\Users\In;
use UmreApi\Services;

/** Oteller. Rehber yalnız atandığı seferin otellerini okur. */
final class HotelService
{
    public const FIELDS = ['id', 'agency_id', 'trip_id', 'name', 'address', 'city', 'phone', 'capacity', 'lat', 'lng', 'created_at', 'updated_at'];
    public const INPUT = ['agency_id', 'trip_id', 'name', 'address', 'city', 'phone', 'capacity', 'lat', 'lng'];

    private AgencyScope $scope;

    public function __construct(private Services $s)
    {
        $this->scope = new AgencyScope($s);
    }

    /** @param array<string,mixed> $h @return array<string,mixed> */
    public static function dto(array $h): array
    {
        $o = In::dto($h, self::FIELDS);
        $o['capacity'] = $h['capacity'] === null ? 0 : (int)$h['capacity'];
        $o['lat'] = $h['lat'] === null ? null : (float)$h['lat'];
        $o['lng'] = $h['lng'] === null ? null : (float)$h['lng'];
        return $o;
    }

    private function now(): string
    {
        return Db::ts($this->s->clock->now());
    }

    private static function publish(Db $d, string $agency, ?string $trip, string $id, string $tur): void
    {
        RtEvents::publish($d, 'agency:' . $agency, $tur, $id);
        if ($trip !== null) {
            RtEvents::publish($d, 'trip:' . $trip, $tur, $id);
        }
    }

    /** @param array<string,mixed> $q @return list<array<string,mixed>> */
    public function list(Ctx $c, array $q): array
    {
        $p = [];
        $w = $this->scope->where($c, In::qId($q, 'agency_id'), 'h.agency_id', 'h.trip_id', $p);
        if ($w === null) {
            throw Policy::forbidden();
        }
        if (($t = In::qId($q, 'trip_id')) !== null) {
            $w .= ' AND h.trip_id = ?';
            $p[] = $t;
        }
        return array_map([self::class, 'dto'], $this->s->db()->all("SELECT h.* FROM hotels h WHERE $w ORDER BY h.name, h.id", $p));
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $id): array
    {
        $h = $this->s->db()->one('SELECT * FROM hotels WHERE id = ?', [$id]);
        if ($h === null || !$this->scope->canRead($c, $h['agency_id'], $h['trip_id'])) {
            throw In::notFound('Otel');
        }
        return self::dto($h);
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    private function fields(Db $d, array $b, bool $create, string $agency): array
    {
        $f = [];
        if ($create || array_key_exists('name', $b)) {
            $f['name'] = In::str($b, 'name', 160);
        }
        foreach (['address' => 500, 'city' => 60, 'phone' => 30] as $k => $max) {
            if (array_key_exists($k, $b)) {
                $f[$k] = In::optStr($b, $k, $max);
            }
        }
        if (array_key_exists('capacity', $b)) {
            $f['capacity'] = In::optInt($b, 'capacity', 0, 100000);
        }
        if (array_key_exists('lat', $b)) {
            $f['lat'] = In::optFloat($b, 'lat', -90, 90);
        }
        if (array_key_exists('lng', $b)) {
            $f['lng'] = In::optFloat($b, 'lng', -180, 180);
        }
        if (array_key_exists('trip_id', $b)) {
            $f['trip_id'] = In::optId($b, 'trip_id');
            if ($f['trip_id'] !== null && $d->value('SELECT 1 FROM trips WHERE id = ? AND agency_id = ?', [$f['trip_id'], $agency]) === null) {
                throw In::bad('trip_id bu acentenin seferi değil.');
            }
        }
        return $f;
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function create(Ctx $c, array $b): array
    {
        Json::only($b, self::INPUT);
        $agency = $this->scope->writeAgency($c, In::optId($b, 'agency_id'));
        return self::dto($this->s->db()->tx(function (Db $d) use ($b, $agency) {
            $f = $this->fields($d, $b, true, $agency) + ['agency_id' => $agency, 'created_at' => $this->now(), 'updated_at' => $this->now()];
            $h = $d->one('INSERT INTO hotels (' . implode(', ', array_keys($f)) . ') VALUES (' . implode(', ', array_fill(0, count($f), '?')) . ') RETURNING *', array_values($f));
            self::publish($d, $agency, $h['trip_id'], (string)$h['id'], 'hotel_updated');
            return $h;
        }));
    }

    /** @param array<string,mixed> $b @return array<string,mixed> */
    public function patch(Ctx $c, string $id, array $b): array
    {
        Json::only($b, self::INPUT);
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $id, $b) {
            $h = $d->one('SELECT * FROM hotels WHERE id = ? FOR UPDATE', [$id]);
            if ($h === null || !$this->scope->canRead($c, $h['agency_id'], $h['trip_id'])) {
                throw In::notFound('Otel');
            }
            Policy::require(Policy::sameAgency($c, $h['agency_id']));
            if (array_key_exists('agency_id', $b) && $b['agency_id'] !== $h['agency_id']) {
                throw In::bad('Otelin acentesi değiştirilemez.');
            }
            $f = $this->fields($d, $b, false, (string)$h['agency_id']);
            if ($f === []) {
                return $h;
            }
            $f['updated_at'] = $this->now();
            $cols = array_map(static fn($k) => "$k = ?", array_keys($f));
            $n = $d->one('UPDATE hotels SET ' . implode(', ', $cols) . ' WHERE id = ? RETURNING *', [...array_values($f), $id]);
            self::publish($d, (string)$h['agency_id'], $n['trip_id'] ?? $h['trip_id'], $id, 'hotel_updated');
            return $n;
        }));
    }

    /** Otel silinir: odaları ve kişilerin otel/oda atamaları kalkar. */
    public function delete(Ctx $c, string $id): void
    {
        $this->s->db()->tx(function (Db $d) use ($c, $id) {
            $h = $d->one('SELECT * FROM hotels WHERE id = ? FOR UPDATE', [$id]);
            if ($h === null || !$this->scope->canRead($c, $h['agency_id'], $h['trip_id'])) {
                throw In::notFound('Otel');
            }
            Policy::require(Policy::sameAgency($c, $h['agency_id']));
            foreach (['mekke', 'medine'] as $city) {
                $d->exec("UPDATE users SET {$city}_otel_id = NULL, {$city}_oda_id = NULL, updated_at = ? WHERE {$city}_otel_id = ?", [$this->now(), $id]);
            }
            $d->exec('DELETE FROM hotels WHERE id = ?', [$id]);
            self::publish($d, (string)$h['agency_id'], $h['trip_id'], $id, 'hotel_deleted');
        });
    }
}
