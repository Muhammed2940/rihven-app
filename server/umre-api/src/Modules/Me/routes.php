<?php
declare(strict_types=1);

// /v1/me* (P0b). Yalnız auth_mode = 'pg'.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Me\MeService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $me = new MeService($s);
    $r->get('/v1/me', fn(Request $q) => Json::ok($me->me($s->auth()->authenticate($q))));
    $r->patch('/v1/me', fn(Request $q) => Json::ok($me->patch($s->auth()->authenticate($q), $q)));
    $r->get('/v1/me/bootstrap', fn(Request $q) => Json::ok($me->bootstrap($s->auth()->authenticate($q))));
};
