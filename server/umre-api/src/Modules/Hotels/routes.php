<?php
declare(strict_types=1);

// P1 oteller (yalnız pg): GET/POST /v1/hotels?agency_id=&trip_id=, GET/PATCH/DELETE /v1/hotels/{id}.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Hotels\HotelService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): HotelService => new HotelService($s);
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);
    $id = static function (array $p): string {
        if (!In::isId($p['id'] ?? null)) {
            throw In::notFound('Otel');
        }
        return $p['id'];
    };
    $r->get('/v1/hotels', static fn(Request $q) => Json::ok(['items' => $svc()->list($auth($q), $q->query)]));
    $r->post('/v1/hotels', static fn(Request $q) => Json::ok(['hotel' => $svc()->create($auth($q), Json::body($q))], 201));
    $r->get('/v1/hotels/{id}', static fn(Request $q, array $p) => Json::ok(['hotel' => $svc()->get($auth($q), $id($p))]));
    $r->patch('/v1/hotels/{id}', static fn(Request $q, array $p) => Json::ok(['hotel' => $svc()->patch($auth($q), $id($p), Json::body($q))]));
    $r->delete('/v1/hotels/{id}', static function (Request $q, array $p) use ($svc, $auth, $id) {
        $svc()->delete($auth($q), $id($p));
        return Json::ok(['ok' => true]);
    });
};
