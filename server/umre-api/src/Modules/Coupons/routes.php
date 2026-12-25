<?php
declare(strict_types=1);

// P3 kupon ve puan: /v1/coupons*, /v1/coupon-redemptions, /v1/point-adjustments*. Sözleşme: API_SOZLESME.md §7.3.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Coupons\CouponService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): CouponService => $s->get('coupons.service');
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);

    $r->get('/v1/coupons', static fn(Request $q) => Json::ok(['items' => $svc()->list($auth($q))]));
    $r->post('/v1/coupons', static fn(Request $q) => Json::ok(['coupon' => $svc()->create($auth($q), Json::body($q))], 201));
    $r->get('/v1/coupons/{code}', static fn(Request $q, array $p) => Json::ok(['coupon' => $svc()->get($auth($q), $p['code'])]));
    $r->patch('/v1/coupons/{code}', static fn(Request $q, array $p) => Json::ok(['coupon' => $svc()->patch($auth($q), $p['code'], Json::body($q))]));
    $r->delete('/v1/coupons/{code}', static function (Request $q, array $p) use ($svc, $auth) {
        $svc()->delete($auth($q), $p['code']);
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/coupon-redemptions', static fn(Request $q) => Json::ok(['items' => $svc()->redemptions($auth($q), $q)]));

    $r->get('/v1/point-adjustments', static fn(Request $q) => Json::ok(['items' => $svc()->adjustments($auth($q), $q)]));
    $r->post('/v1/point-adjustments', static fn(Request $q) => Json::ok(['adjustment' => $svc()->adjust($auth($q), Json::body($q))], 201));
    $r->post('/v1/point-adjustments/bulk', static fn(Request $q) => Json::ok($svc()->bulk($auth($q), Json::body($q)), 201));
    $r->post('/v1/point-adjustments/{id}/revert', static fn(Request $q, array $p) => Json::ok(['adjustment' => $svc()->revert($auth($q), $p['id'], Json::body($q))], 201));
};
