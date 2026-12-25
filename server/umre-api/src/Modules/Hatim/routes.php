<?php
declare(strict_types=1);

// Toplu Hatim uçları (P4, plan §5 "Toplu Hatim"). Sözleşme: API_SOZLESME.md §P4.1.
// Yetki firestore.rules "TOPLU HATİM" ile aynı; ayrıntı HatimService.

use UmreApi\ApiException;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Hatim\HatimService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): HatimService => $s->get('hatim.service');
    $n = static function (string $v): int {
        if (preg_match('/^[0-9]{1,3}$/D', $v) !== 1) {
            throw new ApiException(400, 'invalid_request', 'Parça numarası geçersiz.');
        }
        return (int)$v;
    };
    $noBody = static function (Request $q): void {
        Json::only(Json::body($q), []);
    };

    $r->get('/v1/hatim', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $scope = $q->query['scope'] ?? 'mine';
        $limit = $q->query['limit'] ?? (string)HatimService::LIST_LIMIT;
        if (!is_string($scope) || !is_string($limit) || preg_match('/^[0-9]{1,3}$/D', $limit) !== 1) {
            throw new ApiException(400, 'invalid_request', 'scope/limit geçersiz.');
        }
        return Json::ok(['items' => $svc()->list($c, $scope, (int)$limit)]);
    });
    $r->post('/v1/hatim', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['name', 'niyet', 'unit', 'is_public', 'deadline']);
        return Json::ok(['group' => $svc()->create($c, $b)], 201);
    });
    $r->get('/v1/hatim/{id}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['group' => $svc()->get($c, $p['id'])]);
    });
    $r->patch('/v1/hatim/{id}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['name', 'niyet', 'is_public', 'deadline']);
        return Json::ok(['group' => $svc()->edit($c, $p['id'], $b)]);
    });
    $r->delete('/v1/hatim/{id}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $svc()->delete($c, $p['id']);
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/hatim/{id}/join', static function (Request $q, array $p) use ($s, $svc, $noBody) {
        $c = $s->auth()->authenticate($q);
        $noBody($q);
        return Json::ok(['group' => $svc()->join($c, $p['id'])]);
    }, ['body' => 'any']);
    $r->post('/v1/hatim/{id}/leave', static function (Request $q, array $p) use ($s, $svc, $noBody) {
        $c = $s->auth()->authenticate($q);
        $noBody($q);
        $svc()->leave($c, $p['id']);
        return Json::ok(['ok' => true]);
    }, ['body' => 'any']);
    $r->post('/v1/hatim/{id}/kick/{uid}', static function (Request $q, array $p) use ($s, $svc, $noBody) {
        $c = $s->auth()->authenticate($q);
        $noBody($q);
        return Json::ok(['group' => $svc()->kick($c, $p['id'], $p['uid'])]);
    }, ['body' => 'any']);
    $r->post('/v1/hatim/{id}/new-round', static function (Request $q, array $p) use ($s, $svc, $noBody) {
        $c = $s->auth()->authenticate($q);
        $noBody($q);
        return Json::ok(['group' => $svc()->newRound($c, $p['id'])]);
    }, ['body' => 'any']);
    $r->get('/v1/hatim/{id}/parts', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $round = $q->query['round'] ?? null;
        if ($round !== null && (!is_string($round) || preg_match('/^[1-9][0-9]{0,6}$/D', $round) !== 1)) {
            throw new ApiException(400, 'invalid_request', 'round geçersiz.');
        }
        return Json::ok(['items' => $svc()->parts($c, $p['id'], $round === null ? null : (int)$round)]);
    });
    $r->post('/v1/hatim/{id}/parts/{n}/take', static function (Request $q, array $p) use ($s, $svc, $n, $noBody) {
        $c = $s->auth()->authenticate($q);
        $noBody($q);
        return Json::ok(['part' => $svc()->take($c, $p['id'], $n($p['n']))]);
    }, ['body' => 'any']);
    $r->post('/v1/hatim/{id}/parts/{n}/release', static function (Request $q, array $p) use ($s, $svc, $n, $noBody) {
        $c = $s->auth()->authenticate($q);
        $noBody($q);
        $svc()->release($c, $p['id'], $n($p['n']));
        return Json::ok(['ok' => true]);
    }, ['body' => 'any']);
    $r->post('/v1/hatim/{id}/parts/{n}/done', static function (Request $q, array $p) use ($s, $svc, $n, $noBody) {
        $c = $s->auth()->authenticate($q);
        $noBody($q);
        return Json::ok(['part' => $svc()->done($c, $p['id'], $n($p['n']))]);
    }, ['body' => 'any']);
    // Kullanıcı içeriği şikâyeti (App Store 1.2). Okuma/kapatma Kontrol Merkezi (P3) uçlarında.
    $r->post('/v1/reports', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['type', 'target_id', 'target_name', 'target_owner_uid', 'reason', 'note']);
        return Json::ok(['id' => $svc()->report($c, $b)], 201);
    });
};
