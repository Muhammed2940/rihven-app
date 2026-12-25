<?php
declare(strict_types=1);

// P2: cami bilgileri (En Yakın Cami) ve kullanıcı önerileri. firestore.rules:
//   cami_bilgileri       : okuma herkes (girişsiz); yazma/silme genel admin (camiBilgiOk)
//   cami_bilgi_onerileri : oluşturma oturumlu herkes; okuma/silme genel admin
// Ek: POST /v1/cami-oneriler/{id}/apply öneriyi yayınlar ve siler (tek işlem).

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Content\P2Http;
use UmreApi\Modules\Content\Validate;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }

    // camiBilgiAlanlari() + uzunluk sınırları.
    $limits = ['vakif_adi' => 120, 'vakif_telefon' => 20, 'vakif_iban' => 34, 'vakif_web' => 200, 'otopark_bilgi' => 300,
        'kuran_kursu_bilgi' => 300, 'genclik_bilgi' => 300, 'kutuphane_bilgi' => 300, 'aciklama' => 1000];

    $camiId = static function (string $id): string {
        if (preg_match('/^[A-Za-z0-9_.-]{1,40}$/D', $id) !== 1) {
            throw P2Http::notFound('Cami bulunamadı.');
        }
        return $id;
    };

    /** Gövde -> sütunlar (camiBilgiOk). @param array<string,mixed> $b @return array<string,mixed> */
    $fields = static function (array $b) use ($limits): array {
        $o = [];
        foreach ($limits as $k => $max) {
            $o[$k] = P2Http::optStr($b, $k, $max);
        }
        $o['cami_adi'] = P2Http::optStr($b, 'cami_adi', 200);
        $lat = $b['lat'] ?? null;
        $lng = $b['lng'] ?? null;
        if (!(is_int($lat) || is_float($lat)) || $lat < -90 || $lat > 90 || !(is_int($lng) || is_float($lng)) || $lng < -180 || $lng > 180) {
            throw P2Http::bad('lat/lng geçerli koordinat olmalı.');
        }
        $o['lat'] = (float)$lat;
        $o['lng'] = (float)$lng;
        $oz = $b['ozellikler'] ?? [];
        $oz = Validate::map($oz, 'ozellikler', 2000);
        if (count($oz) > 10) {
            throw P2Http::bad('ozellikler en çok 10 alan içerebilir.');
        }
        foreach ($oz as $k => $v) {
            if (!is_string($k) || preg_match('/^[a-z0-9_]{1,40}$/D', $k) !== 1 || !(is_bool($v) || is_string($v) && mb_strlen($v) <= 100)) {
                throw P2Http::bad('ozellikler geçersiz.');
            }
        }
        $o['ozellikler'] = Validate::json($oz);
        return $o;
    };
    $allowed = [...array_keys($limits), 'cami_adi', 'lat', 'lng', 'ozellikler'];

    $dto = static function (array $x) use ($limits): array {
        $o = ['cami_id' => $x['cami_id'], 'cami_adi' => $x['cami_adi'], 'lat' => (float)$x['lat'], 'lng' => (float)$x['lng']];
        foreach (array_keys($limits) as $k) {
            $o[$k] = $x[$k];
        }
        $o['ozellikler'] = P2Http::obj(P2Http::jsonCol($x['ozellikler']));
        return $o;
    };

    $upsert = static function (Db $d, string $id, array $f, Ctx $c): array {
        $k = array_keys($f);
        $ph = array_map(static fn(string $x): string => $x === 'ozellikler' ? '?::jsonb' : '?', $k);
        $upd = implode(', ', array_map(static fn(string $x): string => "$x = EXCLUDED.$x", $k));
        $row = $d->one(
            'INSERT INTO cami_bilgileri (cami_id, ' . implode(', ', $k) . ', updated_by) VALUES (?, ' . implode(', ', $ph) . ", ?)
             ON CONFLICT (cami_id) DO UPDATE SET $upd, updated_by = EXCLUDED.updated_by, updated_at = now()
             RETURNING *, ozellikler::text AS ozellikler",
            [$id, ...array_values($f), $c->uid]
        );
        RtEvents::publish($d, 'cami:' . $id, 'cami_updated', $id);
        return $row;
    };

    // GET /v1/cami/{id} (herkes) -> {bilgi: {...} | null}
    $r->get('/v1/cami/{id}', static function (Request $q, array $p) use ($s, $camiId, $dto) {
        $id = $camiId($p['id']);
        $row = $s->db()->one('SELECT *, ozellikler::text AS ozellikler FROM cami_bilgileri WHERE cami_id = ?', [$id]);
        return P2Http::cached($q, [
            'cami_id' => $id,
            'bilgi' => $row === null ? null : $dto($row),
            'updated_by' => $row['updated_by'] ?? null,
            'updated_at' => $row === null ? null : Db::iso($row['updated_at']),
        ], 120);
    });

    // PUT /v1/cami/{id} (genel admin): bilgiyi yayınlar (belgenin tamamı).
    $r->put('/v1/cami/{id}', static function (Request $q, array $p) use ($s, $camiId, $fields, $allowed, $dto, $upsert) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $id = $camiId($p['id']);
        $b = Json::body($q);
        Json::only($b, $allowed);
        $f = $fields($b);
        $row = $s->db()->tx(static fn(Db $d) => $upsert($d, $id, $f, $c));
        $s->audit()->record($c->actor(), 'content_update', 'cami_bilgileri', $id);
        return Json::ok(['bilgi' => $dto($row)]);
    });

    $r->delete('/v1/cami/{id}', static function (Request $q, array $p) use ($s, $camiId) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $id = $camiId($p['id']);
        $s->db()->tx(static function (Db $d) use ($id) {
            $d->exec('DELETE FROM cami_bilgileri WHERE cami_id = ?', [$id]);
            RtEvents::publish($d, 'cami:' . $id, 'cami_deleted', $id);
        });
        $s->audit()->record($c->actor(), 'content_delete', 'cami_bilgileri', $id);
        return Json::ok(['ok' => true]);
    });

    $oneriDto = static function (array $x) use ($dto): array {
        return ['id' => $x['id'], 'cami_id' => $x['cami_id'], 'uid' => $x['uid'], 'created_at' => Db::iso($x['created_at']), 'bilgi' => $dto($x)];
    };

    // POST /v1/cami/{id}/oneriler (oturumlu herkes): yönetici onayına öneri.
    $r->post('/v1/cami/{id}/oneriler', static function (Request $q, array $p) use ($s, $camiId, $fields, $allowed, $oneriDto) {
        $c = $s->auth()->authenticate($q);
        $id = $camiId($p['id']);
        $b = Json::body($q);
        Json::only($b, $allowed);
        $f = $fields($b);
        $s->throttle('p2cami:' . $c->uid, 10, 3600);
        $row = $s->db()->tx(static function (Db $d) use ($id, $f, $c) {
            $k = array_keys($f);
            $ph = array_map(static fn(string $x): string => $x === 'ozellikler' ? '?::jsonb' : '?', $k);
            $row = $d->one(
                'INSERT INTO cami_bilgi_onerileri (cami_id, ' . implode(', ', $k) . ', uid) VALUES (?, ' . implode(', ', $ph) . ', ?)
                 RETURNING *, ozellikler::text AS ozellikler',
                [$id, ...array_values($f), $c->uid]
            );
            RtEvents::publish($d, 'cami:' . $id, 'cami_oneri_created', $row['id']);
            return $row;
        });
        return Json::ok(['oneri' => $oneriDto($row)], 201);
    });

    // GET /v1/cami/{id}/oneriler (genel admin)
    $r->get('/v1/cami/{id}/oneriler', static function (Request $q, array $p) use ($s, $camiId, $oneriDto) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $rows = $s->db()->all(
            'SELECT *, ozellikler::text AS ozellikler FROM cami_bilgi_onerileri WHERE cami_id = ? ORDER BY created_at DESC, id LIMIT 200',
            [$camiId($p['id'])]
        );
        return Json::ok(['items' => array_map($oneriDto, $rows)]);
    });

    $loadOneri = static function (string $id) use ($s): array {
        $row = P2Http::isId($id) ? $s->db()->one('SELECT *, ozellikler::text AS ozellikler FROM cami_bilgi_onerileri WHERE id = ?', [$id]) : null;
        if ($row === null) {
            throw P2Http::notFound('Öneri bulunamadı.');
        }
        return $row;
    };

    $r->delete('/v1/cami-oneriler/{id}', static function (Request $q, array $p) use ($s, $loadOneri) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $o = $loadOneri($p['id']);
        $s->db()->tx(static function (Db $d) use ($o) {
            $d->exec('DELETE FROM cami_bilgi_onerileri WHERE id = ?', [$o['id']]);
            RtEvents::publish($d, 'cami:' . $o['cami_id'], 'cami_oneri_deleted', $o['id']);
        });
        return Json::ok(['ok' => true]);
    });

    // POST /v1/cami-oneriler/{id}/apply (genel admin): öneriyi yayınlar ve siler.
    $r->post('/v1/cami-oneriler/{id}/apply', static function (Request $q, array $p) use ($s, $loadOneri, $limits, $dto, $upsert) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $row = $s->db()->tx(static function (Db $d) use ($p, $limits, $upsert, $c) {
            $o = $d->one('SELECT *, ozellikler::text AS ozellikler FROM cami_bilgi_onerileri WHERE id = ? FOR UPDATE', [$p['id']]);
            if ($o === null) {
                throw P2Http::notFound('Öneri bulunamadı.');
            }
            $f = ['cami_adi' => $o['cami_adi'], 'lat' => (float)$o['lat'], 'lng' => (float)$o['lng']];
            foreach (array_keys($limits) as $k) {
                $f[$k] = $o[$k];
            }
            $f['ozellikler'] = (string)$o['ozellikler'];
            $row = $upsert($d, (string)$o['cami_id'], $f, $c);
            $d->exec('DELETE FROM cami_bilgi_onerileri WHERE id = ?', [$o['id']]);
            return $row;
        });
        $s->audit()->record($c->actor(), 'content_update', 'cami_bilgileri', (string)$row['cami_id'], ['oneri' => $p['id']]);
        return Json::ok(['bilgi' => $dto($row)]);
    }, ['body' => 'any']);
};
