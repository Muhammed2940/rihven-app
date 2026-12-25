<?php
declare(strict_types=1);

// P1 kullanıcı yönetimi (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md §7.
//   GET    /v1/users?agency_id=&type=&trip_id=&rehber_uid=&tc=&q=&limit=
//   GET    /v1/users/{id}                 PATCH /v1/users/{id}          DELETE /v1/users/{id}
//   POST   /v1/users/{id}/unlink          POST  /v1/me/leave-agency
//   POST   /v1/admin/accounts             POST  /v1/admin/reset-secret
//   GET    /v1/ilk-sifreler?agency_id=    GET/DELETE /v1/ilk-sifreler/{uid}
//   GET    /v1/guide-assignments/{rehberUid}   PUT/DELETE /v1/guide-assignments/{rehberUid}/{haciUid}

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Users\IlkSifreler;
use UmreApi\Modules\Users\In;
use UmreApi\Modules\Users\UserService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): UserService => $s->get('users.service');
    $id = static function (array $p, string $k = 'id'): string {
        if (!In::isId($p[$k] ?? null)) {
            throw In::notFound('Kullanıcı');
        }
        return $p[$k];
    };

    $r->get('/v1/users', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->list($c, $q->query)]);
    });
    $r->get('/v1/users/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['user' => $svc()->get($c, $id($p))]);
    });
    $r->patch('/v1/users/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['user' => $svc()->patch($c, $id($p), Json::body($q))]);
    });
    $r->delete('/v1/users/{id}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q, (int)($s->cfg['admin_max_auth_age'] ?? 43200));
        $svc()->delete($c, $id($p));
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/users/{id}/unlink', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['user' => $svc()->unlink($c, $id($p))]);
    }, ['body' => 'any']);
    $r->post('/v1/me/leave-agency', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['user' => $svc()->unlink($c, $c->uid)]);
    }, ['body' => 'any']);

    $r->post('/v1/admin/accounts', static fn(Request $q) => Json::ok($svc()->createAccount($q)));
    $r->post('/v1/admin/reset-secret', static fn(Request $q) => Json::ok($svc()->resetSecret($q)));

    $r->get('/v1/ilk-sifreler', static function (Request $q) use ($s) {
        $c = $s->auth()->authenticate($q, (int)($s->cfg['admin_max_auth_age'] ?? 43200));
        return Json::ok(['items' => (new IlkSifreler($s))->list($c, In::qId($q->query, 'agency_id'))]);
    });
    $r->get('/v1/ilk-sifreler/{id}', static function (Request $q, array $p) use ($s, $id) {
        $c = $s->auth()->authenticate($q, (int)($s->cfg['admin_max_auth_age'] ?? 43200));
        return Json::ok((new IlkSifreler($s))->get($c, $id($p)));
    });
    $r->delete('/v1/ilk-sifreler/{id}', static function (Request $q, array $p) use ($s, $id) {
        $c = $s->auth()->authenticate($q);
        (new IlkSifreler($s))->delete($c, $id($p));
        return Json::ok(['ok' => true]);
    });

    $r->get('/v1/guide-assignments/{rehber}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->guides($c, $id($p, 'rehber')));
    });
    $r->put('/v1/guide-assignments/{rehber}/{haci}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->setGuide($c, $id($p, 'rehber'), $id($p, 'haci'), true));
    }, ['body' => 'any']);
    $r->delete('/v1/guide-assignments/{rehber}/{haci}', static function (Request $q, array $p) use ($s, $svc, $id) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->setGuide($c, $id($p, 'rehber'), $id($p, 'haci'), false));
    });
};
