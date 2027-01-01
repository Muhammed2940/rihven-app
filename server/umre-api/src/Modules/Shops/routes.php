<?php
declare(strict_types=1);

// P3 dükkanlar: /v1/public/shops, /v1/shops*. Sözleşme: API_SOZLESME.md §7.1.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Shops\P3;
use UmreApi\Modules\Shops\ShopService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): ShopService => $s->get('shops.service');
    $auth = static fn(Request $q) => $s->auth()->authenticate($q);

    // Girişsiz vitrin: yalnız tüm acentelere açık ve aktif dükkanlar (alan süzgeçli).
    $r->get('/v1/public/shops', static function (Request $q) use ($s, $svc) {
        $s->throttle('shops_public:' . $q->ip, 120, 600);
        return Json::ok(['items' => $svc()->publicList()]);
    });
    $r->get('/v1/shops', static fn(Request $q) => Json::ok(['items' => $svc()->listFor($auth($q), $q)]));
    $r->post('/v1/shops', static fn(Request $q) => Json::ok(['shop' => $svc()->create($auth($q), Json::body($q))], 201));
    $r->put('/v1/shops/order', static fn(Request $q) => Json::ok(['updated' => $svc()->order($auth($q), Json::body($q))]));
    $r->get('/v1/shops/{id}', static fn(Request $q, array $p) => Json::ok(['shop' => $svc()->get($auth($q), $p['id'])]));
    $r->patch('/v1/shops/{id}', static fn(Request $q, array $p) => Json::ok(['shop' => $svc()->patch($auth($q), $p['id'], Json::body($q))]), ['max_body' => 204800]);
    $r->delete('/v1/shops/{id}', static function (Request $q, array $p) use ($svc, $auth) {
        $svc()->delete($auth($q), $p['id']);
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/shops/{id}/view', static fn(Request $q, array $p) => Json::ok($svc()->view($auth($q), $p['id'])));

    // Esnaf hesabı (süper admin; hesap işlemi olduğu için yönetici oturum yaşı sınırı).
    $m = static fn(): \UmreApi\Modules\Shops\MerchantAccountService => $s->get('shops.merchant');
    $adm = static fn(Request $q) => $s->auth()->authenticate($q, (int)($s->cfg['admin_max_auth_age'] ?? 43200));
    $r->post('/v1/shops/{id}/merchant-account', static fn(Request $q, array $p) => Json::ok($m()->create($adm($q), P3::id($p['id'], 'id'), Json::body($q)), 201));
    $r->post('/v1/shops/{id}/merchant-account/reset', static fn(Request $q, array $p) => Json::ok($m()->reset($adm($q), P3::id($p['id'], 'id'), Json::body($q))));
    $r->delete('/v1/shops/{id}/merchant-account', static function (Request $q, array $p) use ($m, $adm) {
        $m()->close($adm($q), P3::id($p['id'], 'id'));
        return Json::ok(['ok' => true]);
    });
};
