<?php
declare(strict_types=1);

// P3 web muhasebe: /v1/muhasebe/hareketler*, /v1/muhasebe/acente-ucretleri*. Sözleşme: API_SOZLESME.md §7.6.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Muhasebe\MuhasebeService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): MuhasebeService => $s->get('muhasebe.service');
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);

    $r->get('/v1/muhasebe/hareketler', static fn(Request $q) => Json::ok(['items' => $svc()->list($auth($q), $q)]));
    $r->post('/v1/muhasebe/hareketler', static fn(Request $q) => Json::ok(['hareket' => $svc()->create($auth($q), Json::body($q))], 201));
    $r->patch('/v1/muhasebe/hareketler/{id}', static fn(Request $q, array $p) => Json::ok(['hareket' => $svc()->pay($auth($q), $p['id'], Json::body($q))]));
    $r->delete('/v1/muhasebe/hareketler/{id}', static function (Request $q, array $p) use ($svc, $auth) {
        $svc()->delete($auth($q), $p['id']);
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/muhasebe/acente-ucretleri', static fn(Request $q) => Json::ok(['items' => $svc()->fees($auth($q))]));
    $r->get('/v1/muhasebe/acente-ucretleri/{agencyId}', static fn(Request $q, array $p) => Json::ok(['ucret' => $svc()->fee($auth($q), $p['agencyId'])]));
    $r->put('/v1/muhasebe/acente-ucretleri/{agencyId}', static fn(Request $q, array $p) => Json::ok(['ucret' => $svc()->setFee($auth($q), $p['agencyId'], Json::body($q))]));
};
