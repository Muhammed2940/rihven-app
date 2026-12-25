<?php
declare(strict_types=1);

// P5 Aile Takibi (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md §8.3.
//   POST /v1/tracking-links            GET /v1/tracking-links[?owner_uid=]
//   GET/PATCH/DELETE /v1/tracking-links/{hash}
//   PUT  /v1/tracking-links/{hash}/position
//   GET/DELETE /v1/tracking-links/{hash}/views
//   POST /v1/track (herkese açık, web_origins CORS) — track_source = 'firebase' ise eski Firestore uç (Api.php) kalır.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Tracking\TrackingService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): TrackingService => $s->get('tracking.service');

    $r->post('/v1/tracking-links', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['link' => $svc()->create($c, Json::body($q))], 201);
    });
    $r->get('/v1/tracking-links', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->list($c, $q->query)]);
    });
    $r->get('/v1/tracking-links/{hash}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['link' => $svc()->get($c, $p['hash'])]);
    });
    $r->patch('/v1/tracking-links/{hash}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['link' => $svc()->patch($c, $p['hash'], Json::body($q))]);
    });
    $r->delete('/v1/tracking-links/{hash}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $svc()->delete($c, $p['hash']);
        return Json::ok(['ok' => true]);
    });
    $r->put('/v1/tracking-links/{hash}/position', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['link' => $svc()->position($c, $p['hash'], Json::body($q))]);
    });
    $r->get('/v1/tracking-links/{hash}/views', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->views($c, $p['hash'])]);
    });
    $r->delete('/v1/tracking-links/{hash}/views', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['ok' => true, 'deleted' => $svc()->deleteViews($c, $p['hash'])]);
    });

    if (($s->cfg['track_source'] ?? 'auto') === 'firebase') {
        return;
    }
    $r->post('/v1/track', static function (Request $q) use ($s, $svc) {
        $s->throttle('track:' . Request::ipKey($q->ip), (int)($s->cfg['track_limit'] ?? 30), (int)($s->cfg['track_window'] ?? 60));
        $b = json_decode($q->body, true, 4);
        $token = is_array($b) ? ($b['token'] ?? null) : null;
        if (!is_string($token)) {
            throw new \UmreApi\ApiException(400, 'bad_request', 'Bağlantı geçersiz.');
        }
        return Json::ok($svc()->lookup($token, $q->ip, $q->header('user-agent')));
    }, ['cors' => ['origins' => 'web_origins', 'methods' => 'POST, OPTIONS', 'headers' => 'Content-Type', 'expose' => '']]);
};
