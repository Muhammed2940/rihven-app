<?php
declare(strict_types=1);

// P1 acenteler (yalnız pg). GET/POST /v1/agencies, GET/PATCH/DELETE /v1/agencies/{id},
// GET/PUT/DELETE /v1/agencies/{id}/giris, GET /v1/public/acente/{slug} (girişsiz).

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Agencies\AgencyService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): AgencyService => new AgencyService($s);
    $id = static function (array $p): string {
        if (!In::isId($p['id'] ?? null)) {
            throw In::notFound('Acente');
        }
        return $p['id'];
    };
    $r->get('/v1/agencies', static fn(Request $q) => Json::ok(['items' => $svc()->list($s->auth()->authenticate($q))]));
    $r->post('/v1/agencies', static fn(Request $q) => Json::ok(['agency' => $svc()->create($s->auth()->authenticate($q), Json::body($q))], 201));
    $r->get('/v1/agencies/{id}', static fn(Request $q, array $p) => Json::ok(['agency' => $svc()->get($s->auth()->authenticate($q), $id($p))]));
    $r->patch('/v1/agencies/{id}', static fn(Request $q, array $p) => Json::ok(['agency' => $svc()->patch($s->auth()->authenticate($q), $id($p), Json::body($q))]));
    $r->delete('/v1/agencies/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $svc()->delete($s->auth()->authenticate($q, (int)($s->cfg['admin_max_auth_age'] ?? 43200)), $id($p));
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/agencies/{id}/giris', static fn(Request $q, array $p) => Json::ok(['giris' => $svc()->getGiris($s->auth()->authenticate($q), $id($p))]));
    $r->put('/v1/agencies/{id}/giris', static fn(Request $q, array $p) => Json::ok(['giris' => $svc()->putGiris($s->auth()->authenticate($q), $id($p), Json::body($q))]));
    $r->delete('/v1/agencies/{id}/giris', static function (Request $q, array $p) use ($s, $svc, $id) {
        $svc()->deleteGiris($s->auth()->authenticate($q), $id($p));
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/public/acente-girisleri', static function (Request $q) use ($s, $svc) {
        $s->throttle('public:acente:' . \UmreApi\Request::ipKey($q->ip), 120, 600);
        return Json::ok(['items' => $svc()->publicGirisList()]);
    });
    $r->get('/v1/public/acenteler', static function (Request $q) use ($s, $svc) {
        $s->throttle('public:acente:' . \UmreApi\Request::ipKey($q->ip), 120, 600);
        return Json::ok(['items' => $svc()->publicList()]);
    });
    $r->get('/v1/public/acente/{slug}', static function (Request $q, array $p) use ($s, $svc) {
        $s->throttle('public:acente:' . \UmreApi\Request::ipKey($q->ip), 120, 600);
        return Json::ok($svc()->publicGiris((string)$p['slug']));
    });
};
