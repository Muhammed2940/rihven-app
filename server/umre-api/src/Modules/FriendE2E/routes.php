<?php
declare(strict_types=1);

// Arkadaş Takibi E2E posta kutusu uçları (P4; RTDB friend_* yollarının karşılığı). Sözleşme: API_SOZLESME.md §P4.4.

use UmreApi\ApiException;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\FriendE2E\FriendService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): FriendService => $s->get('friend.service');
    $ok = static fn() => Json::ok(['ok' => true]);

    $r->post('/v1/friend/invites', static function (Request $q) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['invite_id', 'secret', 'expires_at', 'code', 'name', 'pub']);
        $svc()->publishInvite($c, $b);
        return Json::ok(['ok' => true], 201);
    });
    $r->delete('/v1/friend/invites/{id}', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        $svc()->deleteInvite($c, $p['id']);
        return $ok();
    });
    $r->get('/v1/friend/codes/{code}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->lookupCode($c, $p['code']));
    });
    $r->post('/v1/friend/requests', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['owner_uid', 'invite_id', 'secret', 'name', 'pub', 'key_packet']);
        $svc()->sendRequest($c, $b);
        return Json::ok(['ok' => true], 201);
    });
    $r->post('/v1/friend/requests/{uid}/accept', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['key_packet']);
        $svc()->acceptRequest($c, $p['uid'], is_string($b['key_packet'] ?? null) ? $b['key_packet'] : '');
        return $ok();
    });
    // Ret (sahibi). ?as=requester ile isteyen kendi isteğini geri çeker ({uid} = davet sahibi).
    $r->delete('/v1/friend/requests/{uid}', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        $svc()->deleteRequest($c, $p['uid'], ($q->query['as'] ?? '') === 'requester');
        return $ok();
    });
    $r->put('/v1/friend/keys/{uid}', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['p']);
        $svc()->putKey($c, $p['uid'], is_string($b['p'] ?? null) ? $b['p'] : '');
        return $ok();
    });
    $r->post('/v1/friend/msgs', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['to', 'p', 'u']);
        $u = $b['u'] ?? false;
        if (!is_bool($u)) {
            throw new ApiException(400, 'invalid_request', 'u true/false olmalı.');
        }
        return Json::ok(['id' => $svc()->sendMessage($c, FriendService::uid($b['to'] ?? null, 'to'), is_string($b['p'] ?? null) ? $b['p'] : '', $u)], 201);
    });
    $r->delete('/v1/friend/msgs/{id}', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        $svc()->deleteMessage($c, $p['id']);
        return $ok();
    });
    $r->put('/v1/friend/fixes/{uid}', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        if ($p['uid'] !== $c->uid) {
            throw new ApiException(403, 'forbidden', 'Yalnız kendi konumunuzu yazabilirsiniz.');
        }
        $b = Json::body($q);
        Json::only($b, ['p']);
        $svc()->publishFix($c, is_string($b['p'] ?? null) ? $b['p'] : '');
        return $ok();
    });
    $r->delete('/v1/friend/fixes/{uid}', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        if ($p['uid'] !== $c->uid) {
            throw new ApiException(403, 'forbidden', 'Yalnız kendi konumunuzu silebilirsiniz.');
        }
        $svc()->clearFix($c);
        return $ok();
    });
    $r->get('/v1/friend/fixes/{uid}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->getFix($c, $p['uid']));
    });
    $r->delete('/v1/friend/links/{uid}', static function (Request $q, array $p) use ($s, $svc, $ok) {
        $c = $s->auth()->authenticate($q);
        $svc()->removeFriend($c, $p['uid']);
        return $ok();
    });
    $r->get('/v1/friend/inbox', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok($svc()->inbox($c));
    });
};
