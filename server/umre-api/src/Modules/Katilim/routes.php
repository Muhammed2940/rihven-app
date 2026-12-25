<?php
declare(strict_types=1);

// P1 acenteye katılım (yalnız pg):
//   POST/GET /v1/agencies/{id}/codes, DELETE /v1/agencies/{id}/codes/{code}, GET /v1/agency-codes/{code}
//   POST /v1/link-requests, GET/DELETE /v1/link-requests/{uid}, POST /v1/link-requests/{uid}/approve,
//   GET /v1/agencies/{id}/link-requests

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Katilim\KatilimService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): KatilimService => new KatilimService($s);
    $id = static function (array $p, string $k = 'id'): string {
        if (!In::isId($p[$k] ?? null)) {
            throw In::notFound('Kayıt');
        }
        return $p[$k];
    };
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);

    $r->post('/v1/agencies/{id}/codes', static fn(Request $q, array $p) => Json::ok(['code' => $svc()->createCode($auth($q), $id($p), Json::body($q))], 201), ['body' => 'any']);
    $r->get('/v1/agencies/{id}/codes', static fn(Request $q, array $p) => Json::ok(['items' => $svc()->listCodes($auth($q), $id($p))]));
    $r->delete('/v1/agencies/{id}/codes/{code}', static function (Request $q, array $p) use ($svc, $auth, $id) {
        $svc()->deleteCode($auth($q), $id($p), (string)$p['code']);
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/agency-codes/{code}', static fn(Request $q, array $p) => Json::ok($svc()->previewCode($auth($q), strtoupper((string)$p['code']))));

    $r->post('/v1/link-requests', static fn(Request $q) => Json::ok(['request' => $svc()->request($auth($q), Json::body($q))], 201));
    $r->get('/v1/link-requests/{id}', static fn(Request $q, array $p) => Json::ok(['request' => $svc()->getRequest($auth($q), $id($p))]));
    $r->delete('/v1/link-requests/{id}', static function (Request $q, array $p) use ($svc, $auth, $id) {
        $svc()->deleteRequest($auth($q), $id($p));
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/link-requests/{id}/approve', static function (Request $q, array $p) use ($svc, $auth, $id) {
        $svc()->approve($auth($q), $id($p));
        return Json::ok(['ok' => true]);
    }, ['body' => 'any']);
    $r->get('/v1/agencies/{id}/link-requests', static fn(Request $q, array $p) => Json::ok(['items' => $svc()->listRequests($auth($q), $id($p))]));
};
