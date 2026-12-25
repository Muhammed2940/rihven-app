<?php
declare(strict_types=1);

// P3 hak ediş: /v1/settlements*, /v1/finance/settings. Sözleşme: API_SOZLESME.md §7.4.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Finance\FinanceService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): FinanceService => $s->get('finance.service');
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);

    $r->get('/v1/finance/settings', static fn(Request $q) => Json::ok($svc()->settings($auth($q))));
    $r->put('/v1/finance/settings', static fn(Request $q) => Json::ok($svc()->setSettings($auth($q), Json::body($q))));
    $r->get('/v1/settlements', static fn(Request $q) => Json::ok(['items' => $svc()->list($auth($q), $q)]));
    $r->post('/v1/settlements/generate', static fn(Request $q) => Json::ok($svc()->generate($auth($q), Json::body($q))));
    $r->post('/v1/settlements/{id}/paid', static fn(Request $q, array $p) => Json::ok(['settlement' => $svc()->markPaid($auth($q), $p['id'], Json::body($q))]));
    $r->post('/v1/settlements/{id}/revert', static fn(Request $q, array $p) => Json::ok(['settlement' => $svc()->revert($auth($q), $p['id'])]));
};
