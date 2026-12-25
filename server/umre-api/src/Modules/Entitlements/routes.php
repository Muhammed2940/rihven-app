<?php
declare(strict_types=1);

// P7 paket hakkı ve mağaza satın almaları (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md "P7. Paketler".
//   GET    /v1/me/entitlement                      → {entitlement|null}
//   POST   /v1/entitlements/full-request           Full Umre talebi (bireysel, hak yokken)
//   DELETE /v1/entitlements/full-request           bekleyen talebi geri çek
//   POST   /v1/purchases/verify {platform, product_id, purchase_token|transaction_id}  (eski Worker /purchase)
//   GET    /v1/admin/entitlements[/{uid}]          süper + muhasebe
//   PUT    /v1/admin/entitlements/{uid} {paket, days}      POST …/{uid}/approve {tarihler, oteller}
//   POST   /v1/admin/entitlements/{uid}/extend {days?}     DELETE /v1/admin/entitlements/{uid}

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Entitlements\EntitlementService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): EntitlementService => $s->get('entitlements.service');
    $uid = static function (array $p): string {
        if (!In::isId($p['uid'] ?? null)) {
            throw In::notFound('Kullanıcı');
        }
        return $p['uid'];
    };

    $r->get('/v1/me/entitlement', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['entitlement' => $svc()->ofUser($c->uid)]);
    });
    $r->post('/v1/entitlements/full-request', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['entitlement' => $svc()->requestFull($c)], 201);
    }, ['body' => 'any']);
    $r->delete('/v1/entitlements/full-request', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $svc()->cancelFull($c);
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/purchases/verify', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        [$st, $body] = $svc()->verifyPurchase($c, Json::body($q));
        return Json::ok($body, $st);
    });

    $r->get('/v1/admin/entitlements', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->adminList($c)]);
    });
    $r->get('/v1/admin/entitlements/{uid}', static function (Request $q, array $p) use ($s, $svc, $uid) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['entitlement' => $svc()->adminGet($c, $uid($p))]);
    });
    $r->put('/v1/admin/entitlements/{uid}', static function (Request $q, array $p) use ($s, $svc, $uid) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['entitlement' => $svc()->adminGrant($c, $uid($p), Json::body($q))]);
    });
    $r->post('/v1/admin/entitlements/{uid}/approve', static function (Request $q, array $p) use ($s, $svc, $uid) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['entitlement' => $svc()->adminApproveFull($c, $uid($p), Json::body($q))]);
    });
    $r->post('/v1/admin/entitlements/{uid}/extend', static function (Request $q, array $p) use ($s, $svc, $uid) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['entitlement' => $svc()->adminExtend($c, $uid($p), Json::body($q))]);
    }, ['body' => 'any']);
    $r->delete('/v1/admin/entitlements/{uid}', static function (Request $q, array $p) use ($s, $svc, $uid) {
        $c = $s->auth()->authenticate($q);
        $svc()->adminRevoke($c, $uid($p));
        return Json::ok(['ok' => true]);
    });
};
