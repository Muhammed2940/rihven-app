<?php
declare(strict_types=1);

// P3 esnaf paneli ve cüzdan: /v1/shop-tokens*, /v1/shop-transactions*, /v1/shop-reviews*, /v1/me/wallet,
// /v1/me/coupons. Sözleşme: API_SOZLESME.md §7.2.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Esnaf\EsnafService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): EsnafService => $s->get('esnaf.service');
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);

    $r->post('/v1/shop-tokens', static fn(Request $q) => Json::ok(['token' => $svc()->createToken($auth($q), Json::body($q))], 201));
    $r->get('/v1/shop-tokens/{id}', static fn(Request $q, array $p) => Json::ok(['token' => $svc()->getToken($auth($q), $p['id'])]));
    $r->delete('/v1/shop-tokens/{id}', static function (Request $q, array $p) use ($svc, $auth) {
        $svc()->deleteToken($auth($q), $p['id']);
        return Json::ok(['ok' => true]);
    });

    $r->post('/v1/shop-transactions', static fn(Request $q) => Json::ok(['transaction' => $svc()->createTransaction($auth($q), Json::body($q))], 201));
    $r->get('/v1/shop-transactions', static fn(Request $q) => Json::ok(['items' => $svc()->listTransactions($auth($q), $q)]));
    $r->get('/v1/shop-transactions/{id}', static fn(Request $q, array $p) => Json::ok(['transaction' => $svc()->getTransaction($auth($q), $p['id'])]));
    $r->post('/v1/shop-transactions/{id}/cancel', static fn(Request $q, array $p) => Json::ok(['transaction' => $svc()->cancel($auth($q), $p['id'], Json::body($q))]));

    $r->get('/v1/me/wallet', static fn(Request $q) => Json::ok($svc()->wallet($auth($q), $q)));
    $r->get('/v1/me/coupons', static fn(Request $q) => Json::ok(['items' => $svc()->usableCoupons($auth($q), $q)]));

    $r->post('/v1/shop-reviews', static fn(Request $q) => Json::ok(['review' => $svc()->createReview($auth($q), Json::body($q))], 201));
    $r->get('/v1/shop-reviews', static fn(Request $q) => Json::ok(['items' => $svc()->listReviews($auth($q), $q)]));
    $r->delete('/v1/shop-reviews/{txId}', static function (Request $q, array $p) use ($svc, $auth) {
        $svc()->deleteReview($auth($q), $p['txId']);
        return Json::ok(['ok' => true]);
    });
};
