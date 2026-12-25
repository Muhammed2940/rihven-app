<?php
declare(strict_types=1);

// P5 konum (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md §8.1.
//   PUT    /v1/locations/me            tek nokta ya da {points: [...]} (en çok 20), kullanıcı başına 10 sn
//   DELETE /v1/locations/me[?history=1]
//   GET    /v1/locations?agency_id=&trip_id=&since=<ms>
//   GET    /v1/locations/{uid}         GET /v1/locations/{uid}/history?since=<ms>&limit=

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Location\LocationService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): LocationService => $s->get('location.service');
    $uid = static function (array $p): string {
        if (!In::isId($p['uid'] ?? null)) {
            throw In::notFound('Konum');
        }
        return $p['uid'];
    };

    $r->put('/v1/locations/me', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->put($c, Json::body($q)));
    });
    $r->delete('/v1/locations/me', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->deleteMine($c, ($q->query['history'] ?? '') === '1'));
    });
    $r->get('/v1/locations', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->list($c, $q->query));
    });
    $r->get('/v1/locations/{uid}', static function (Request $q, array $p) use ($s, $svc, $uid) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->get($c, $uid($p)));
    });
    $r->get('/v1/locations/{uid}/history', static function (Request $q, array $p) use ($s, $svc, $uid) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->history($c, $uid($p), $q->query));
    });
};
