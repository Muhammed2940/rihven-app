<?php
declare(strict_types=1);

// P1 seferler (yalnız pg): GET/POST /v1/trips?agency_id=, GET/PATCH/DELETE /v1/trips/{id},
// GET/POST /v1/trip-managers?trip_id=&user_id=&agency_id=, DELETE /v1/trip-managers/{tripId}/{userId}.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Trips\TripService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): TripService => new TripService($s);
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);
    $id = static function (array $p, string $k = 'id'): string {
        if (!In::isId($p[$k] ?? null)) {
            throw In::notFound('Kayıt');
        }
        return $p[$k];
    };
    $r->get('/v1/trips', static fn(Request $q) => Json::ok(['items' => $svc()->list($auth($q), $q->query)]));
    $r->post('/v1/trips', static fn(Request $q) => Json::ok(['trip' => $svc()->create($auth($q), Json::body($q))], 201));
    $r->get('/v1/trips/{id}', static fn(Request $q, array $p) => Json::ok(['trip' => $svc()->get($auth($q), $id($p))]));
    $r->patch('/v1/trips/{id}', static fn(Request $q, array $p) => Json::ok(['trip' => $svc()->patch($auth($q), $id($p), Json::body($q))]));
    $r->delete('/v1/trips/{id}', static function (Request $q, array $p) use ($svc, $auth, $id) {
        $svc()->delete($auth($q), $id($p));
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/trip-managers', static fn(Request $q) => Json::ok(['items' => $svc()->managers($auth($q), $q->query)]));
    $r->post('/v1/trip-managers', static fn(Request $q) => Json::ok(['trip_manager' => $svc()->assign($auth($q), Json::body($q))]));
    $r->delete('/v1/trip-managers/{trip}/{user}', static function (Request $q, array $p) use ($svc, $auth, $id) {
        $svc()->unassign($auth($q), $id($p, 'trip'), $id($p, 'user'));
        return Json::ok(['ok' => true]);
    });
};
