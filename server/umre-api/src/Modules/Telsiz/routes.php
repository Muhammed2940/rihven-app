<?php
declare(strict_types=1);

// P5 telsiz (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md §8.4. Olaylar agency:<acente> kanalında.
//   GET  /v1/telsiz?agency_id=          GET/PUT/DELETE /v1/telsiz/{id}   (id = <acente>_<sefer|all>)
//   POST /v1/telsiz/{id}/release
//   GET/POST/DELETE /v1/telsiz/{id}/talk-requests      DELETE /v1/telsiz/{id}/talk-requests/{uid}
//   POST /v1/telsiz/token {room, name?}  → LiveKit oda jetonu (eski Worker /token)

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Telsiz\TelsizService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): TelsizService => $s->get('telsiz.service');
    $id = static function (array $p, string $k = 'id'): string {
        if (!In::isId($p[$k] ?? null)) {
            throw In::notFound('Yayın');
        }
        return $p[$k];
    };

    $r->post('/v1/telsiz/token', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->token($c, Json::body($q)));
    });
    $r->get('/v1/telsiz', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->list($c, $q->query)]);
    });
    $r->get('/v1/telsiz/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['broadcast' => $svc()->get($c, $id($p))]);
    });
    $r->put('/v1/telsiz/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['broadcast' => $svc()->put($c, $id($p), Json::body($q))]);
    });
    $r->delete('/v1/telsiz/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        $svc()->delete($c, $id($p));
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/telsiz/{id}/release', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['broadcast' => $svc()->release($c, $id($p))]);
    }, ['body' => 'any']);
    $r->get('/v1/telsiz/{id}/talk-requests', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->talkRequests($c, $id($p))]);
    });
    $r->post('/v1/telsiz/{id}/talk-requests', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['request' => $svc()->requestTalk($c, $id($p), Json::body($q))], 201);
    });
    $r->delete('/v1/telsiz/{id}/talk-requests', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['ok' => true, 'deleted' => $svc()->deleteRequest($c, $id($p), null)]);
    });
    $r->delete('/v1/telsiz/{id}/talk-requests/{uid}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['ok' => true, 'deleted' => $svc()->deleteRequest($c, $id($p), $id($p, 'uid'))]);
    });
};
