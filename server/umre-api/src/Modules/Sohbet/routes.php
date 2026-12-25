<?php
declare(strict_types=1);

// Mesajlaşma uçları (P4, plan §5 "Arkadaşlık ve mesajlaşma"). Sözleşme: API_SOZLESME.md §P4.2.

use UmreApi\ApiException;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Sohbet\SohbetService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): SohbetService => $s->get('sohbet.service');
    $intQ = static function (Request $q, string $k): ?int {
        $v = $q->query[$k] ?? null;
        if ($v === null || $v === '') {
            return null;
        }
        if (!is_string($v) || preg_match('/^[0-9]{1,18}$/D', $v) !== 1) {
            throw new ApiException(400, 'invalid_request', "$k tamsayı olmalı.");
        }
        return (int)$v;
    };

    $r->get('/v1/sohbetler', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $tur = $q->query['tur'] ?? null;
        if ($tur !== null && !is_string($tur)) {
            throw new ApiException(400, 'invalid_request', 'tur geçersiz.');
        }
        return Json::ok(['items' => $svc()->list($c, $tur === '' ? null : $tur)]);
    });
    $r->post('/v1/sohbetler', static function (Request $q) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['tur', 'karsi_uid']);
        $tur = $b['tur'] ?? null;
        if (!is_string($tur)) {
            throw new ApiException(400, 'invalid_request', 'tur gerekli.');
        }
        return Json::ok(['sohbet' => $svc()->open($c, $tur, isset($b['karsi_uid']) ? (is_string($b['karsi_uid']) ? $b['karsi_uid'] : '') : null)]);
    });
    $r->get('/v1/sohbetler/{id}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['sohbet' => $svc()->get($c, $p['id'])]);
    });
    $r->get('/v1/sohbetler/{id}/mesajlar', static function (Request $q, array $p) use ($s, $svc, $intQ) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['items' => $svc()->messages($c, $p['id'], $intQ($q, 'after_seq'), $intQ($q, 'before_seq'), $intQ($q, 'limit') ?? 50)]);
    });
    $r->post('/v1/sohbetler/{id}/mesajlar', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['tur', 'metin', 'lat', 'lng', 'istemci_id', 'onizleme']);
        [$m, $new] = $svc()->send($c, $p['id'], $b);
        return Json::ok(['mesaj' => $m], $new ? 201 : 200);
    });
    $r->delete('/v1/sohbetler/{id}/mesajlar/{mid}', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $svc()->deleteMessage($c, $p['id'], $p['mid']);
        return Json::ok(['ok' => true]);
    });
    $r->post('/v1/sohbetler/{id}/okundu', static function (Request $q, array $p) use ($s, $svc) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['seq']);
        $seq = $b['seq'] ?? null;
        if ($seq !== null && (!is_int($seq) || $seq < 0)) {
            throw new ApiException(400, 'invalid_request', 'seq tamsayı olmalı.');
        }
        return Json::ok(['sohbet' => $svc()->markRead($c, $p['id'], $seq)]);
    }, ['body' => 'any']);
};
