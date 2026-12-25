<?php
declare(strict_types=1);

// P5 SOS (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md §8.2.
//   POST  /v1/sos                      GET /v1/sos?agency_id=&status=&trip_id=&uid=&limit=
//   GET   /v1/sos/{id}                 PATCH /v1/sos/{id}          DELETE /v1/sos/{id} (süper)
//   POST  /v1/sos/{id}/ack             POST  /v1/sos/{id}/resolve
//   POST  /v1/sos/relay (PATCH aynı)   mesh: 'sos_' + mesh_id UPSERT
//   GET/POST /v1/agency-secrets/{agencyId}
//   GET   /v1/sos-relay/{tag}?since=   PUT/DELETE /v1/sos-relay/{tag}/{pid}
//   PUT/DELETE /v1/me/sos-pub          GET /v1/sos-pubs/{uid}

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Sos\SosBox;
use UmreApi\Modules\Sos\SosService;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): SosService => $s->get('sos.service');
    $box = static fn(): SosBox => $s->get('sos.box');
    $id = static function (array $p, string $k = 'id', string $what = 'SOS uyarısı'): string {
        if (!In::isId($p[$k] ?? null)) {
            throw In::notFound($what);
        }
        return $p[$k];
    };
    $tag = static function (array $p): string {
        if (!SosBox::validTag((string)($p['tag'] ?? '')) || (isset($p['pid']) && !SosBox::validPid((string)$p['pid']))) {
            throw In::notFound('Paket');
        }
        return $p['tag'];
    };

    $r->post('/v1/sos', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $res = $svc()->create($c, Json::body($q));
        return Json::ok($res, $res['created'] ? 201 : 200);
    });
    $relay = static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $res = $svc()->relay($c, Json::body($q));
        return Json::ok($res, $res['created'] ? 201 : 200);
    };
    $r->post('/v1/sos/relay', $relay);
    $r->patch('/v1/sos/relay', $relay);
    $r->get('/v1/sos', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->list($c, $q->query)]);
    });
    $r->get('/v1/sos/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['alert' => $svc()->get($c, $id($p))]);
    });
    $r->patch('/v1/sos/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['alert' => $svc()->patchOwn($c, $id($p), Json::body($q))]);
    });
    $r->delete('/v1/sos/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q, (int)($s->cfg['admin_max_auth_age'] ?? 43200));
        $svc()->delete($c, $id($p));
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/sos/{id}/ack', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['alert' => $svc()->ack($c, $id($p))]);
    }, ['body' => 'any']);
    $r->post('/v1/sos/{id}/resolve', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        $b = trim($q->body) === '' ? [] : Json::body($q);
        return Json::ok(['alert' => $svc()->resolve($c, $id($p), $b)]);
    }, ['body' => 'any']);

    $r->get('/v1/agency-secrets/{agency}', static function (Request $q, array $p) use ($s, $box, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($box()->getSecret($c, $id($p, 'agency', 'Anahtar')));
    });
    $r->post('/v1/agency-secrets/{agency}', static function (Request $q, array $p) use ($s, $box, $id) {
        $c = $s->auth()->authenticate($q);
        $res = $box()->putSecret($c, $id($p, 'agency', 'Anahtar'), Json::body($q));
        return Json::ok($res, $res['created'] ? 201 : 200);
    });

    $r->get('/v1/sos-relay/{tag}', static function (Request $q, array $p) use ($s, $box, $tag) {
        $s->auth()->authenticate($q);
        return Json::ok($box()->relayList($tag($p), $q->query));
    });
    $r->put('/v1/sos-relay/{tag}/{pid}', static function (Request $q, array $p) use ($s, $box, $tag) {
        $c = $s->auth()->authenticate($q);
        $res = $box()->relayPut($c, $tag($p), $p['pid'], Json::body($q));
        return Json::ok($res, $res['created'] ? 201 : 200);
    });
    $r->delete('/v1/sos-relay/{tag}/{pid}', static function (Request $q, array $p) use ($s, $box, $tag) {
        $c = $s->auth()->authenticate($q);
        $box()->relayDelete($c, $tag($p), $p['pid']);
        return Json::ok(['ok' => true]);
    });

    $r->put('/v1/me/sos-pub', static function (Request $q) use ($s, $box) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($box()->putPub($c, Json::body($q)));
    });
    $r->delete('/v1/me/sos-pub', static function (Request $q) use ($s, $box) {
        $c = $s->auth()->authenticate($q);
        $box()->deletePub($c);
        return Json::ok(['ok' => true]);
    });
    $r->get('/v1/sos-pubs/{uid}', static function (Request $q, array $p) use ($s, $box, $id) {
        $s->auth()->authenticate($q);
        return Json::ok($box()->getPub($id($p, 'uid', 'Açık anahtar')));
    });
};
