<?php
declare(strict_types=1);

// P2: platform_settings. firestore.rules:
//   okuma : 'app' herkes (girişten önce: bakım modu, en düşük sürüm, destek iletişim);
//           'eposta' merkez personeli (HQ); diğerleri süper admin + muhasebe
//   yazma : süper admin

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

    $sid = static function (string $id): string {
        if (preg_match('/^[a-z_]{1,40}$/D', $id) !== 1) {
            throw P2Http::notFound('Ayar bulunamadı.');
        }
        return $id;
    };
    $canRead = static fn(Ctx $c, string $id): bool => $id === 'app' || $c->isSuper() || $c->role === 'muhasebe'
        || ($id === 'eposta' && $c->isHq());

    $load = static function (string $id) use ($s): array {
        $row = $s->db()->one('SELECT data::text AS data, updated_at FROM platform_settings WHERE id = ?', [$id]);
        return [
            'id' => $id,
            'data' => P2Http::obj($row === null ? [] : (P2Http::jsonCol($row['data']) ?? [])),
            'updated_at' => $row === null ? null : Db::iso($row['updated_at']),
        ];
    };

    // GET /v1/public/settings/app (girişsiz; açılışta)
    $r->get('/v1/public/settings/app', static function (Request $q) use ($s, $load) {
        $s->throttle('p2set:' . $q->ip, 600, 60);
        return P2Http::cached($q, $load('app'), 60);
    });

    // GET /v1/settings/{id}
    $r->get('/v1/settings/{id}', static function (Request $q, array $p) use ($s, $sid, $canRead, $load) {
        $id = $sid($p['id']);
        $c = $s->auth()->authenticate($q);
        Policy::require($canRead($c, $id));
        return P2Http::cached($q, $load($id), 60, false);
    });

    // PUT /v1/admin/settings/{id} {data: {...}, merge?: bool} (süper admin)
    $r->put('/v1/admin/settings/{id}', static function (Request $q, array $p) use ($s, $sid, $load) {
        $c = $s->auth()->authenticate($q, 900);
        Policy::require($c->isSuper());
        $id = $sid($p['id']);
        $b = Json::body($q);
        Json::only($b, ['data', 'merge']);
        $data = Validate::map($b['data'] ?? null, 'data', 14000);
        $merge = array_key_exists('merge', $b) ? Validate::bool($b['merge'], 'merge') : false;
        $s->db()->tx(static function (Db $d) use ($id, $data, $merge, $c) {
            $d->exec(
                'INSERT INTO platform_settings (id, data, updated_by) VALUES (?, ?::jsonb, ?)
                 ON CONFLICT (id) DO UPDATE SET data = ' . ($merge ? 'platform_settings.data || EXCLUDED.data' : 'EXCLUDED.data')
                . ', updated_by = EXCLUDED.updated_by, updated_at = now()',
                [$id, Validate::json($data), $c->uid]
            );
            RtEvents::publish($d, 'settings:' . $id, 'settings_updated', $id);
        });
        $s->audit()->record($c->actor(), 'settings_update', 'platform_settings', $id, ['keys' => array_slice(array_keys($data), 0, 30), 'merge' => $merge]);
        return Json::ok($load($id));
    });
};
