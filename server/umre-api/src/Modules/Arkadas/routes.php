<?php
declare(strict_types=1);

// Arkadaş kodu ve arkadaşlık uçları (P4). Sözleşme: API_SOZLESME.md §P4.3.

use UmreApi\ApiException;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Arkadas\ArkadasService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): ArkadasService => $s->get('arkadas.service');

    $r->get('/v1/arkadas-kodlari', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $k = $svc()->myCode($c);
        if ($k === null) {
            throw new ApiException(404, 'not_found', 'Henüz arkadaş kodunuz yok.');
        }
        return Json::ok($k);
    });
    $r->post('/v1/arkadas-kodlari', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['yenile']);
        $yenile = $b['yenile'] ?? false;
        if (!is_bool($yenile)) {
            throw new ApiException(400, 'invalid_request', 'yenile true/false olmalı.');
        }
        return Json::ok($svc()->ensureCode($c, $yenile));
    }, ['body' => 'any']);
    $r->delete('/v1/arkadas-kodlari', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $svc()->deleteCode($c);
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/arkadas-kodlari/{kod}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->lookup($c, $p['kod']));
    });

    $r->get('/v1/arkadasliklar', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->list($c)]);
    });
    $r->post('/v1/arkadasliklar', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['kod']);
        $kod = $b['kod'] ?? null;
        if (!is_string($kod)) {
            throw new ApiException(400, 'invalid_request', 'kod gerekli.');
        }
        $res = $svc()->request($c, $kod);
        return Json::ok($res, $res['sonuc'] === 'gonderildi' ? 201 : 200);
    });
    $r->delete('/v1/arkadasliklar', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['silinen' => $svc()->deleteAll($c)]);
    });
    $r->post('/v1/arkadasliklar/{id}/kabul', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        Json::only(Json::body($q), []);
        return Json::ok(['arkadaslik' => $svc()->accept($c, $p['id'])]);
    }, ['body' => 'any']);
    $r->delete('/v1/arkadasliklar/{id}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $svc()->delete($c, $p['id']);
        return Json::ok(['ok' => true]);
    });
};
