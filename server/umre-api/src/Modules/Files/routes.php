<?php
declare(strict_types=1);

// P2: dosyalar (Firestore'daki *_base64 alanlarının yerine). Bayt sunucu diskinde
// (config files_dir, yoksa <private>/files), üst bilgi `files` tablosunda.
//   POST   /v1/files (multipart: kind, file)  kind'a göre: agency_logo/rehber_gorsel genel admin,
//          shop_logo süper admin ya da esnaf, lead_belge merkez (HQ), diger personel
//   GET    /v1/files/{id}  logo ve rehber görseli herkese açık; diğerleri sahibi ya da HQ
//   DELETE /v1/files/{id}  sahibi ya da genel admin (kullanımdaysa 409)

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Auth\RefreshTokens;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Content\P2Http;
use UmreApi\Request;
use UmreApi\Response;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }

    $public = ['shop_logo', 'agency_logo', 'rehber_gorsel'];
    $maxBytes = 10485760;
    $dir = static fn(): string => rtrim((string)($s->cfg['files_dir'] ?? ($s->privateDir() . '/files')), '/\\');

    $canUpload = static fn(Ctx $c, string $kind): bool => match ($kind) {
        'agency_logo', 'rehber_gorsel' => $c->isGlobal(),
        'shop_logo' => $c->isSuper() || ($c->role === 'esnaf' && $c->shop !== null),
        'lead_belge' => $c->isHq(),
        'diger' => $c->isStaff(),
        default => false,
    };

    /** Sihirli baytlardan tür (istemcinin bildirdiği Content-Type'a güvenilmez). */
    $sniff = static function (string $b): ?string {
        if (strncmp($b, "\xFF\xD8\xFF", 3) === 0) {
            return 'image/jpeg';
        }
        if (strncmp($b, "\x89PNG\r\n\x1A\n", 8) === 0) {
            return 'image/png';
        }
        if (strncmp($b, 'RIFF', 4) === 0 && substr($b, 8, 4) === 'WEBP') {
            return 'image/webp';
        }
        if (strncmp($b, '%PDF-', 5) === 0) {
            return 'application/pdf';
        }
        return null;
    };
    $ext = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp', 'application/pdf' => 'pdf'];

    $dto = static fn(array $f): array => [
        'id' => $f['id'], 'kind' => $f['kind'], 'mime' => $f['mime'], 'size_bytes' => (int)$f['size_bytes'],
        'sha256' => $f['sha256'], 'width' => $f['width'] === null ? null : (int)$f['width'],
        'height' => $f['height'] === null ? null : (int)$f['height'], 'url' => '/v1/files/' . rawurlencode((string)$f['id']),
        'created_at' => Db::iso($f['created_at']),
    ];

    $r->post('/v1/files', static function (Request $q) use ($s, $canUpload, $sniff, $ext, $dto, $dir, $maxBytes) {
        $c = $s->auth()->authenticate($q);
        $kind = $q->post['kind'] ?? null;
        if (!is_string($kind) || !in_array($kind, ['shop_logo', 'agency_logo', 'rehber_gorsel', 'lead_belge', 'diger'], true)) {
            throw P2Http::bad('kind geçersiz.');
        }
        Policy::require($canUpload($c, $kind));
        $f = $q->files['file'] ?? null;
        if (!is_array($f) || (int)($f['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK || !is_string($f['tmp_name'] ?? null)) {
            $err = is_array($f) ? (int)($f['error'] ?? 0) : UPLOAD_ERR_NO_FILE;
            if ($err === UPLOAD_ERR_INI_SIZE || $err === UPLOAD_ERR_FORM_SIZE) {
                throw new ApiException(413, 'payload_too_large', 'Dosya çok büyük (en çok 10 MB).');
            }
            throw P2Http::bad('file alanında dosya gerekli.');
        }
        $s->throttle('p2file:' . $c->uid, 60, 3600);
        $size = @filesize($f['tmp_name']);
        if ($size === false || $size < 1) {
            throw P2Http::bad('Dosya boş.');
        }
        if ($size > $maxBytes) {
            throw new ApiException(413, 'payload_too_large', 'Dosya çok büyük (en çok 10 MB).');
        }
        $bytes = (string)file_get_contents($f['tmp_name']);
        $mime = $sniff($bytes);
        if ($mime === null || ($kind !== 'lead_belge' && $kind !== 'diger' && $mime === 'application/pdf')) {
            throw new ApiException(415, 'unsupported_media_type', 'Yalnız JPEG, PNG, WebP (belgede PDF) kabul edilir.');
        }
        $w = $h = null;
        if ($mime !== 'application/pdf') {
            $info = @getimagesizefromstring($bytes);
            if ($info === false) {
                throw new ApiException(415, 'unsupported_media_type', 'Görsel okunamadı.');
            }
            [$w, $h] = [(int)$info[0], (int)$info[1]];
        }
        $id = RefreshTokens::newId();
        $rel = gmdate('Y/m', $s->clock->now()) . '/' . $id . '.' . $ext[$mime];
        $full = $dir() . '/' . $rel;
        if (!is_dir(dirname($full)) && !@mkdir(dirname($full), 0750, true) && !is_dir(dirname($full))) {
            error_log('files: klasör açılamadı: ' . dirname($full));
            throw new ApiException(503, 'not_configured', 'Dosya deposu kullanılamıyor.');
        }
        if (@file_put_contents($full, $bytes, LOCK_EX) !== strlen($bytes)) {
            @unlink($full);
            throw new ApiException(503, 'not_configured', 'Dosya deposu kullanılamıyor.');
        }
        try {
            $row = $s->db()->one(
                'INSERT INTO files (id, owner_uid, kind, mime, size_bytes, sha256, storage_path, width, height)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING *',
                [$id, $c->uid, $kind, $mime, strlen($bytes), hash('sha256', $bytes), 'disk:' . $rel, $w, $h]
            );
        } catch (\Throwable $e) {
            @unlink($full);
            throw $e;
        }
        return Json::ok(['file' => $dto($row)], 201);
    }, ['body' => 'form']);

    $r->get('/v1/files/{id}', static function (Request $q, array $p) use ($s, $public, $dir) {
        $row = P2Http::isId($p['id']) ? $s->db()->one('SELECT * FROM files WHERE id = ?', [$p['id']]) : null;
        if ($row === null) {
            throw P2Http::notFound('Dosya bulunamadı.');
        }
        $isPublic = in_array($row['kind'], $public, true);
        if (!$isPublic) {
            $c = $s->auth()->authenticate($q);
            if ($row['owner_uid'] !== $c->uid && !$c->isHq()) {
                throw P2Http::notFound('Dosya bulunamadı.');
            }
        }
        $etag = '"' . $row['sha256'] . '"';
        $h = [
            'ETag' => $etag,
            'Cache-Control' => ($isPublic ? 'public, max-age=86400' : 'private, max-age=300'),
            'Content-Type' => (string)$row['mime'],
        ];
        if ($row['mime'] === 'application/pdf') {
            $h['Content-Disposition'] = 'attachment; filename="' . $row['id'] . '.pdf"';
        }
        if (P2Http::etagMatches($q->header('if-none-match'), $etag)) {
            unset($h['Content-Type']);
            return new Response(304, [], $h, '');
        }
        $path = (string)$row['storage_path'];
        if (!str_starts_with($path, 'disk:') || str_contains($path, '..')) {
            throw P2Http::notFound('Dosya bulunamadı.');
        }
        $bytes = @file_get_contents($dir() . '/' . substr($path, 5));
        if (!is_string($bytes)) {
            error_log('files: diskte yok: ' . $path);
            throw P2Http::notFound('Dosya bulunamadı.');
        }
        return new Response(200, [], $h, $bytes);
    });

    $r->delete('/v1/files/{id}', static function (Request $q, array $p) use ($s, $dir) {
        $c = $s->auth()->authenticate($q);
        $row = P2Http::isId($p['id']) ? $s->db()->one('SELECT * FROM files WHERE id = ?', [$p['id']]) : null;
        if ($row === null || ($row['owner_uid'] !== $c->uid && !$c->isGlobal())) {
            throw P2Http::notFound('Dosya bulunamadı.');
        }
        try {
            $s->db()->exec('DELETE FROM files WHERE id = ?', [$row['id']]);
        } catch (\PDOException $e) {
            if (Db::sqlState($e) === '23503') {
                throw new ApiException(409, 'conflict', 'Dosya kullanımda; önce bağlı kaydı silin.');
            }
            throw $e;
        }
        $path = (string)$row['storage_path'];
        if (str_starts_with($path, 'disk:') && !str_contains($path, '..')) {
            @unlink($dir() . '/' . substr($path, 5));
        }
        return Json::ok(['ok' => true]);
    });
};
