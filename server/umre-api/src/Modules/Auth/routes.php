<?php
declare(strict_types=1);

// /v1/auth/* (P0b): PostgreSQL kimlik yolu. Yalnız auth_mode = 'pg'; 'firebase' modunda
// /v1/auth/login ve /v1/auth/change-secret eski (Firebase custom token) işleyicilerdedir (Api.php).

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $a = $s->auth();
    $r->post('/v1/auth/login', fn(Request $q) => Json::ok($a->login($q)));
    $r->post('/v1/auth/merchant', fn(Request $q) => Json::ok($a->merchant($q)));
    $r->post('/v1/auth/google', fn(Request $q) => Json::ok($a->google($q)));
    $r->post('/v1/auth/refresh', fn(Request $q) => Json::ok($a->refresh($q)));
    $r->post('/v1/auth/logout', fn(Request $q) => Json::ok($a->logout($q)));
    $r->post('/v1/auth/change-secret', fn(Request $q) => Json::ok($a->changeSecret($q)));
};
