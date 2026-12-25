<?php
declare(strict_types=1);

// P2: döviz tablosu (currencies). Okuma: genel yönetici; kendi acentesi (rehber dahil: rehberReads).
// Yazma: sameAgency (genel yönetici, kendi acentesinin admini).

use UmreApi\ApiException;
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

    $cols = 'id, agency_id, name, value, emoji, created_at, updated_at';
    $dto = static fn(array $x): array => [
        'id' => $x['id'],
        'agency_id' => $x['agency_id'],
        'name' => $x['name'],
        'value' => (float)$x['value'],
        'emoji' => $x['emoji'],
        'created_at' => Db::iso($x['created_at']),
        'updated_at' => Db::iso($x['updated_at']),
    ];

    /** @param array<string,mixed> $b @return array<string,mixed> */
    $fields = static function (array $b, bool $create): array {
        $o = [];
        if ($create || array_key_exists('name', $b)) {
            $o['name'] = P2Http::str($b, 'name', 40);
        }
        if ($create || array_key_exists('value', $b)) {
            $v = $b['value'] ?? null;
            if (is_string($v)) {
                $v = str_replace(',', '.', trim($v));
                if (preg_match('/^[0-9]{1,10}(\.[0-9]{1,4})?$/D', $v) !== 1) {
                    throw P2Http::bad('value 0 ya da pozitif sayı olmalı (en çok 4 ondalık).');
                }
            } elseif (is_int($v) || is_float($v)) {
                if (!is_finite((float)$v) || $v < 0 || $v >= 1e10) {
                    throw P2Http::bad('value 0 ya da pozitif sayı olmalı.');
                }
                $v = number_format((float)$v, 4, '.', '');
            } else {
                throw P2Http::bad('value sayı olmalı.');
            }
            $o['value'] = $v;
        }
        if (array_key_exists('emoji', $b)) {
            $o['emoji'] = P2Http::optStr($b, 'emoji', 16);
        }
        return $o;
    };

    $conflict = static fn(): ApiException => new ApiException(409, 'conflict', 'Bu acentede aynı adlı döviz zaten var.');

    $r->get('/v1/currencies', static function (Request $q) use ($s, $dto, $cols) {
        $c = $s->auth()->authenticate($q);
        $ag = AgencyScope::readAgency($c, P2Http::qId($q, 'agency_id'));
        $rows = $ag === null
            ? $s->db()->all("SELECT $cols FROM currencies ORDER BY name, agency_id LIMIT 2000")
            : $s->db()->all("SELECT $cols FROM currencies WHERE agency_id = ? ORDER BY name", [$ag]);
        return Json::ok(['items' => array_map($dto, $rows)]);
    });

    $r->post('/v1/currencies', static function (Request $q) use ($s, $dto, $cols, $fields, $conflict) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['agency_id', 'name', 'value', 'emoji']);
        $ag = P2Http::optId($b, 'agency_id');
        if ($ag === null) {
            throw P2Http::bad('agency_id gerekli.');
        }
        Policy::require(AgencyScope::canAdminWrite($c, $ag));
        $f = $fields($b, true);
        AgencyScope::requireAgency($s->db(), $ag);
        try {
            $row = $s->db()->tx(static function (Db $d) use ($f, $ag, $cols) {
                $f['agency_id'] = $ag;
                $k = array_keys($f);
                $row = $d->one(
                    'INSERT INTO currencies (' . implode(', ', $k) . ') VALUES (' . implode(', ', array_fill(0, count($k), '?')) . ") RETURNING $cols",
                    array_values($f)
                );
                RtEvents::publish($d, 'agency:' . $ag, 'currency_created', $row['id']);
                return $row;
            });
        } catch (\PDOException $e) {
            throw Db::isUniqueViolation($e) ? $conflict() : $e;
        }
        return Json::ok(['currency' => $dto($row), 'id' => $row['id']], 201);
    });

    $load = static function (Ctx $c, string $id) use ($s, $cols): array {
        $row = P2Http::isId($id) ? $s->db()->one("SELECT $cols FROM currencies WHERE id = ?", [$id]) : null;
        if ($row === null || (!$c->isGlobal() && $row['agency_id'] !== $c->agency)) {
            throw P2Http::notFound();
        }
        Policy::require(AgencyScope::canAdminWrite($c, $row['agency_id']));
        return $row;
    };

    $r->patch('/v1/currencies/{id}', static function (Request $q, array $p) use ($s, $dto, $cols, $fields, $conflict, $load) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['name', 'value', 'emoji']);
        $old = $load($c, $p['id']);
        $f = $fields($b, false);
        if ($f === []) {
            return Json::ok(['currency' => $dto($old)]);
        }
        try {
            $row = $s->db()->tx(static function (Db $d) use ($f, $old, $cols) {
                $set = implode(', ', array_map(static fn(string $k): string => "$k = ?", array_keys($f)));
                $row = $d->one("UPDATE currencies SET $set, updated_at = now() WHERE id = ? RETURNING $cols", [...array_values($f), $old['id']]);
                RtEvents::publish($d, 'agency:' . $old['agency_id'], 'currency_updated', $old['id']);
                return $row;
            });
        } catch (\PDOException $e) {
            throw Db::isUniqueViolation($e) ? $conflict() : $e;
        }
        return Json::ok(['currency' => $dto($row)]);
    });

    $r->delete('/v1/currencies/{id}', static function (Request $q, array $p) use ($s, $load) {
        $c = $s->auth()->authenticate($q);
        $old = $load($c, $p['id']);
        $s->db()->tx(static function (Db $d) use ($old) {
            $d->exec('DELETE FROM currencies WHERE id = ?', [$old['id']]);
            RtEvents::publish($d, 'agency:' . $old['agency_id'], 'currency_deleted', $old['id']);
        });
        return Json::ok(['ok' => true]);
    });
};
