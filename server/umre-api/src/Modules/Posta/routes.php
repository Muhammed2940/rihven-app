<?php
declare(strict_types=1);

// Yönetim paneli gelen kutusu (sunucudaki posta kutuları). Ayrıntı: PostaService.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Posta\PostaService;
use UmreApi\Request;
use UmreApi\Response;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    $svc = static fn(): PostaService => $s->get('posta.service');
    $cors = static fn(string $m, string $expose = '') => ['cors' => [
        'origins' => 'panel_origins', 'methods' => $m . ', OPTIONS', 'headers' => 'Content-Type, Authorization', 'expose' => $expose]];
    $q = static fn(Request $x, string $k, string $d = ''): string => is_string($x->query[$k] ?? null) ? (string)$x->query[$k] : $d;

    $r->get('/v1/admin/posta/kutular', static function (Request $x) use ($svc) {
        $svc()->caller($x);
        return Json::ok(['kutular' => $svc()->kutular()]);
    }, $cors('GET'));

    $r->get('/v1/admin/posta/iletiler', static function (Request $x) use ($svc, $q) {
        $svc()->caller($x);
        return Json::ok($svc()->liste($q($x, 'kutu'), $q($x, 'klasor', 'INBOX'), (int)$q($x, 'sayfa', '1'), trim($q($x, 'ara'))));
    }, $cors('GET'));

    $r->get('/v1/admin/posta/ileti', static function (Request $x) use ($svc, $q) {
        $svc()->caller($x);
        return Json::ok(['ileti' => $svc()->oku($q($x, 'kutu'), $q($x, 'klasor', 'INBOX'), (int)$q($x, 'uid'))]);
    }, $cors('GET'));

    $r->get('/v1/admin/posta/ek', static function (Request $x) use ($svc, $q) {
        $svc()->caller($x);
        $e = $svc()->ek($q($x, 'kutu'), $q($x, 'klasor', 'INBOX'), (int)$q($x, 'uid'), $q($x, 'parca'));
        $ascii = preg_replace('/[^A-Za-z0-9._-]+/', '_', $e['ad']) ?? 'ek';
        return new Response(200, [], [
            'Content-Type' => 'application/octet-stream',
            'Content-Disposition' => 'attachment; filename="' . $ascii . '"; filename*=UTF-8\'\'' . rawurlencode($e['ad']),
            'Content-Length' => (string)strlen($e['veri']),
        ], $e['veri']);
    }, $cors('GET', 'Content-Disposition'));

    $r->post('/v1/admin/posta/isaretle', static function (Request $x) use ($svc, $q) {
        $svc()->caller($x);
        $b = Json::body($x);
        $svc()->isaretle((string)($b['kutu'] ?? ''), (string)($b['klasor'] ?? 'INBOX'), $b);
        return Json::ok(['ok' => true]);
    }, $cors('POST'));

    $r->post('/v1/admin/posta/tasi', static function (Request $x) use ($svc) {
        $svc()->caller($x);
        $b = Json::body($x);
        $svc()->tasi((string)($b['kutu'] ?? ''), (string)($b['klasor'] ?? 'INBOX'), $b);
        return Json::ok(['ok' => true]);
    }, $cors('POST'));

    // Gönderim: JSON ya da (ek varsa) multipart/form-data: 'veri' = JSON metni, dosyalar 'ek0'..'ek9'.
    $r->post('/v1/admin/posta/gonder', static function (Request $x) use ($svc) {
        $kim = $svc()->caller($x);
        $ct = strtolower(trim(explode(';', $x->header('content-type'))[0]));
        $ekler = [];
        if ($ct === 'multipart/form-data') {
            $b = json_decode((string)($x->post['veri'] ?? ''), true, 8);
            if (!is_array($b)) {
                throw new \UmreApi\ApiException(400, 'invalid_request', 'Geçersiz istek.');
            }
            foreach ($x->files as $alan => $f) {
                if (preg_match('/^ek[0-9]$/D', (string)$alan) !== 1) {
                    continue;
                }
                if ((int)($f['error'] ?? 0) !== UPLOAD_ERR_OK || !is_string($f['tmp_name'] ?? null)) {
                    throw new \UmreApi\ApiException(400, 'invalid_request', 'Dosya yüklenemedi (çok büyük olabilir): ' . (string)($f['name'] ?? ''));
                }
                $ekler[] = ['ad' => (string)($f['name'] ?? 'ek'), 'tur' => (string)($f['type'] ?? ''), 'veri' => (string)file_get_contents($f['tmp_name'])];
            }
        } else {
            $b = Json::body($x);
        }
        return Json::ok(['ok' => true] + $svc()->gonder((string)($b['kutu'] ?? ''), $b, $kim, $ekler));
    }, $cors('POST') + ['body' => 'any']);

    $r->post('/v1/admin/posta/onizleme', static function (Request $x) use ($svc) {
        $svc()->caller($x);
        $b = Json::body($x);
        return Json::ok(['html' => $svc()->onizleme((string)($b['kutu'] ?? ''), $b)]);
    }, $cors('POST'));
};
