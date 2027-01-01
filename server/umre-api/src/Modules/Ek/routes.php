<?php
declare(strict_types=1);

// Geçiş boşlukları (yalnız auth_mode = 'pg'). Sözleşme: API_SOZLESME.md "P8".
//   GET/POST /v1/genel-bildirimler, DELETE /v1/genel-bildirimler/{id}
//   GET/PUT/DELETE /v1/me/konaklama, GET /v1/users/{uid}/konaklama
//   PUT/DELETE /v1/me/chat-pub, GET /v1/chat-pubs/{uid}
//   POST /v1/client-errors, GET /v1/admin/client-errors

use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Content\P2Http;
use UmreApi\Modules\Users\In;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }

    // ------------------------------------------------------------------ genel bildirim

    $genel = static fn(array $n): array => [
        'id' => $n['id'], 'title' => $n['title'], 'message' => $n['message'], 'tur' => $n['tur'],
        'created_at' => Db::iso($n['created_at']),
    ];

    // Panel listesi: gönderen bilgisiyle.
    $r->get('/v1/admin/genel-bildirimler', static function (Request $q) use ($s, $genel) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isHq());
        $limit = P2Http::qLimit($q, 50, 200);
        $rows = $s->db()->all('SELECT * FROM genel_bildirimler ORDER BY created_at DESC, id DESC LIMIT ' . $limit);
        return Json::ok(['items' => array_map(static fn(array $n): array => $genel($n) + ['created_by' => $n['created_by']], $rows)]);
    });

    // Herkese açık (girişsiz uygulama da okur).
    $r->get('/v1/genel-bildirimler', static function (Request $q) use ($s, $genel) {
        $s->throttle('genel.oku:' . Request::ipKey($q->ip), 600, 600);
        $limit = P2Http::qLimit($q, 30, 100);
        $rows = $s->db()->all('SELECT * FROM genel_bildirimler ORDER BY created_at DESC, id DESC LIMIT ' . $limit);
        return Json::ok(['items' => array_map($genel, $rows)]);
    });

    // Yalnız süper admin; FCM `genel` konusuna push kuyruğa yazılır.
    $gonder = static function (Request $q) use ($s, $genel) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        $b = Json::body($q);
        Json::only($b, ['title', 'message', 'tur']);
        $title = P2Http::str($b, 'title', 80);
        $message = P2Http::str($b, 'message', 600);
        $tur = $b['tur'] ?? 'duyuru';
        if (!in_array($tur, ['duyuru', 'guncelleme', 'degisiklik', 'bakim'], true)) {
            throw P2Http::bad('tur duyuru|guncelleme|degisiklik|bakim olmalı.');
        }
        $s->throttle('genel.yaz:' . $c->uid, 10, 600);
        $row = $s->db()->tx(static function (Db $d) use ($c, $title, $message, $tur): array {
            $row = (array)$d->one(
                'INSERT INTO genel_bildirimler (title, message, tur, created_by) VALUES (?, ?, ?, ?) RETURNING *',
                [$title, $message, $tur, $c->uid]
            );
            $d->exec(
                "INSERT INTO push_outbox (target_kind, target, title, body, data, priority, created_by)
                 VALUES ('topic', 'genel', ?, ?, ?::jsonb, 'high', ?)",
                [$title, $message, ['kind' => 'genel', 'genel_id' => $row['id'], 'tur' => $tur], $c->uid]
            );
            return $row;
        });
        $s->audit()->record($c->actor(), 'genel_bildirim_create', 'genel_bildirim', (string)$row['id'], []);
        return Json::ok(['id' => $row['id'], 'item' => $genel($row)], 201);
    };
    $r->post('/v1/genel-bildirimler', $gonder);
    $r->post('/v1/admin/genel-bildirimler', $gonder);

    $sil = static function (Request $q, array $p) use ($s) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        if (!In::isId($p['id']) || $s->db()->exec('DELETE FROM genel_bildirimler WHERE id = ?', [$p['id']]) === 0) {
            throw In::notFound('Bildirim');
        }
        $s->audit()->record($c->actor(), 'genel_bildirim_delete', 'genel_bildirim', $p['id'], []);
        return Json::ok(['ok' => true]);
    };
    $r->delete('/v1/genel-bildirimler/{id}', $sil);
    $r->delete('/v1/admin/genel-bildirimler/{id}', $sil);

    // Erişim jetonunu doğrulayan diğer servisler (Worker) için açık anahtarlar; özel anahtar dönmez.
    $r->get('/v1/jwks.json', static fn(Request $q) => Json::ok(['keys' => $s->tokens()->jwks()]));

    // ------------------------------------------------------------------ bireysel konaklama

    // firestore.rules konaklamaOk ile aynı alan adları ve üst sınırlar; eksik alan boş sayılır.
    $metin = static function (array $m, string $k, int $max): string {
        $v = $m[$k] ?? '';
        if (!is_string($v) || mb_strlen($v) > $max || Json::hasNul($v)) {
            throw P2Http::bad("$k en çok $max karakterlik metin olmalı.");
        }
        return $v;
    };
    $tarih = static function (array $m, string $k): string {
        $v = $m[$k] ?? '';
        if (!is_string($v) || preg_match('/^([0-9]{4}-[0-9]{2}-[0-9]{2})?$/D', $v) !== 1) {
            throw P2Http::bad("$k YYYY-AA-GG ya da boş olmalı.");
        }
        return $v;
    };
    $sehir = static function (mixed $m) use ($metin, $tarih): array {
        if ($m === null) {
            $m = [];
        }
        if (!is_array($m) || ($m !== [] && array_is_list($m))) {
            throw P2Http::bad('mekke/medine bir nesne olmalı.');
        }
        Json::only($m, ['ad', 'adres', 'telefon', 'oda', 'lat', 'lng', 'giris', 'cikis']);
        $out = ['ad' => $metin($m, 'ad', 80), 'adres' => $metin($m, 'adres', 200), 'telefon' => $metin($m, 'telefon', 20),
            'oda' => $metin($m, 'oda', 10), 'lat' => null, 'lng' => null, 'giris' => $tarih($m, 'giris'), 'cikis' => $tarih($m, 'cikis')];
        $lat = $m['lat'] ?? null;
        $lng = $m['lng'] ?? null;
        if ($lat !== null || $lng !== null) {
            if (!(is_int($lat) || is_float($lat)) || !(is_int($lng) || is_float($lng)) || abs($lat) > 90 || abs($lng) > 180) {
                throw P2Http::bad('lat/lng geçersiz.');
            }
            $out['lat'] = $lat;
            $out['lng'] = $lng;
        }
        return $out;
    };
    $oku = static function (string $uid) use ($s): ?array {
        $row = $s->db()->one('SELECT veri::text AS veri, updated_at FROM konaklama WHERE user_id = ?', [$uid]);
        return $row === null ? null : (array)json_decode((string)$row['veri'], true) + ['updated_at' => Db::iso($row['updated_at'])];
    };

    $r->get('/v1/me/konaklama', static function (Request $q) use ($s, $oku) {
        $c = $s->auth()->authenticate($q);
        return Json::ok(['konaklama' => $oku($c->uid)]);
    });

    $r->put('/v1/me/konaklama', static function (Request $q) use ($s, $oku, $metin, $tarih, $sehir) {
        $c = $s->auth()->authenticate($q);
        Policy::require($s->db()->value('SELECT account_kind FROM users WHERE id = ?', [$c->uid]) === 'bireysel');
        $b = Json::body($q);
        Json::only($b, ['konaklama']);
        $k = $b['konaklama'] ?? null;
        if (!is_array($k) || array_is_list($k)) {
            throw P2Http::bad('konaklama bir nesne olmalı.');
        }
        unset($k['updated_at']);
        Json::only($k, ['telefon', 'sehir', 'ulke', 'acil_ad', 'acil_telefon', 'gidis', 'donus', 'mekke', 'medine']);
        $veri = [
            'telefon' => $metin($k, 'telefon', 20), 'sehir' => $metin($k, 'sehir', 60), 'ulke' => $metin($k, 'ulke', 60),
            'acil_ad' => $metin($k, 'acil_ad', 60), 'acil_telefon' => $metin($k, 'acil_telefon', 20),
            'gidis' => $tarih($k, 'gidis'), 'donus' => $tarih($k, 'donus'),
            'mekke' => $sehir($k['mekke'] ?? null), 'medine' => $sehir($k['medine'] ?? null),
        ];
        $s->throttle('konaklama:' . $c->uid, 60, 3600);
        $s->db()->exec(
            'INSERT INTO konaklama (user_id, veri, updated_at) VALUES (?, ?::jsonb, ?)
             ON CONFLICT (user_id) DO UPDATE SET veri = EXCLUDED.veri, updated_at = EXCLUDED.updated_at',
            [$c->uid, $veri, Db::ts($s->clock->now())]
        );
        return Json::ok(['konaklama' => $oku($c->uid)]);
    });

    $r->delete('/v1/me/konaklama', static function (Request $q) use ($s) {
        $c = $s->auth()->authenticate($q);
        $s->db()->exec('DELETE FROM konaklama WHERE user_id = ?', [$c->uid]);
        return Json::ok(['ok' => true]);
    });

    $r->get('/v1/users/{uid}/konaklama', static function (Request $q, array $p) use ($s, $oku) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->uid === $p['uid'] || $c->isSuper() || $c->role === 'destek');
        if (!In::isId($p['uid'])) {
            throw In::notFound('Kullanıcı');
        }
        return Json::ok(['konaklama' => $oku($p['uid'])]);
    });

    // ------------------------------------------------------------------ mesh sohbet açık anahtarı

    $r->put('/v1/me/chat-pub', static function (Request $q) use ($s) {
        $c = $s->auth()->authenticate($q);
        $b = Json::body($q);
        Json::only($b, ['pub']);
        $pub = $b['pub'] ?? null;
        if (!is_string($pub) || preg_match('/^[A-Za-z0-9_-]{43}$/D', $pub) !== 1) {
            throw P2Http::bad('pub 43 karakter base64url olmalı.');
        }
        $s->throttle('chatpub:' . $c->uid, 30, 3600);
        $s->db()->exec(
            'INSERT INTO chat_pubs (user_id, pub, updated_at) VALUES (?, ?, ?)
             ON CONFLICT (user_id) DO UPDATE SET pub = EXCLUDED.pub, updated_at = EXCLUDED.updated_at',
            [$c->uid, $pub, Db::ts($s->clock->now())]
        );
        return Json::ok(['ok' => true]);
    });

    $r->delete('/v1/me/chat-pub', static function (Request $q) use ($s) {
        $c = $s->auth()->authenticate($q);
        $s->db()->exec('DELETE FROM chat_pubs WHERE user_id = ?', [$c->uid]);
        return Json::ok(['ok' => true]);
    });

    $r->get('/v1/chat-pubs/{uid}', static function (Request $q, array $p) use ($s) {
        $s->auth()->authenticate($q);
        $pub = In::isId($p['uid']) ? $s->db()->value('SELECT pub FROM chat_pubs WHERE user_id = ?', [$p['uid']]) : null;
        return Json::ok(['uid' => $p['uid'], 'pub' => $pub]);
    });

    // ------------------------------------------------------------------ istemci hata kaydı

    $r->post('/v1/client-errors', static function (Request $q) use ($s) {
        $s->throttle('cerr:ip:' . Request::ipKey($q->ip), 30, 600);
        $uid = null;
        if ($q->header('authorization') !== '') {
            try {
                $uid = $s->auth()->authenticate($q)->uid;
            } catch (\UmreApi\ApiException) {
                // Oturum bozuksa da hata kaydı alınır (kimliksiz).
            }
        }
        $b = Json::body($q);
        $items = $b['items'] ?? null;
        if (!is_array($items) || !array_is_list($items) || $items === [] || count($items) > 10) {
            throw P2Http::bad('items 1-10 öğelik liste olmalı.');
        }
        $kirp = static fn(mixed $v, int $max): ?string => is_string($v) && $v !== '' ? mb_substr(str_replace("\0", '', mb_scrub($v)), 0, $max) : null;
        $now = $s->clock->now();
        foreach ($items as $it) {
            if (!is_array($it) || $kirp($it['error'] ?? null, 1000) === null) {
                continue;
            }
            $dev = $kirp($it['device_id'] ?? null, 128);
            $s->throttle('cerr:dev:' . ($dev ?? Request::ipKey($q->ip)), 100, 86400);
            $at = is_string($it['at'] ?? null) ? strtotime($it['at']) : false;
            $s->db()->exec(
                'INSERT INTO client_errors (user_id, at, fatal, reason, error, stack, app_version, platform, os, device_id, created_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                [$uid, Db::ts($at === false || $at < 0 || $at > $now + 86400 ? $now : $at), ($it['fatal'] ?? false) === true,
                    $kirp($it['reason'] ?? null, 100), $kirp($it['error'], 1000), $kirp($it['stack'] ?? null, 8000),
                    $kirp($it['app_version'] ?? null, 40), $kirp($it['platform'] ?? null, 20), $kirp($it['os'] ?? null, 80), $dev, Db::ts($now)]
            );
        }
        return Json::ok(['ok' => true], 202);
    }, ['max_body' => 131072]);

    $r->get('/v1/admin/client-errors', static function (Request $q) use ($s) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        $limit = P2Http::qLimit($q, 100, 500);
        $rows = $s->db()->all('SELECT * FROM client_errors ORDER BY id DESC LIMIT ' . $limit);
        foreach ($rows as &$x) {
            $x['at'] = Db::iso($x['at']);
            $x['created_at'] = Db::iso($x['created_at']);
        }
        return Json::ok(['items' => $rows]);
    });
};
