<?php
declare(strict_types=1);

// P2 içerik: ezan vakti düzeltmeleri (prayer_times), genel içerik belgeleri (content_docs: cuma,
// canli, ...), paketler, rehber_mekanlar/gorseller/notlari/ai_istekleri, site_icerik.
// Açık okuma uçları ETag + Cache-Control (P2Http::cached) verir; If-None-Match eşleşirse 304.
// Yetki kaynağı firestore.rules (prayer_times/content/paketler: süper; rehber_*/site_icerik: genel admin).

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\Content\P2Http;
use UmreApi\Modules\Content\Validate;
use UmreApi\Modules\Realtime\RtEvents;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }

    $audit = static function (Ctx $c, string $action, string $type, string $id, array $details = []) use ($s): void {
        $s->audit()->record($c->actor(), $action, $type, $id, $details);
    };

    // ================================================================ ezan vakitleri
    $times = ['imsak', 'gunes', 'ogle', 'ikindi', 'aksam', 'yatsi'];
    $ptDto = static function (array $x) use ($times): array {
        $o = ['city' => $x['city'], 'day' => $x['day'], 'gun' => $x['gun'], 'hicri' => $x['hicri']];
        foreach ($times as $t) {
            $o[$t] = $x[$t];
        }
        return $o + ['manual' => true];
    };

    // GET /v1/public/prayer-times?city=&day= | from=&to= (YYYY-MM-DD, dahil; en çok 400 gün)
    $r->get('/v1/public/prayer-times', static function (Request $q) use ($s, $ptDto) {
        $city = $q->query['city'] ?? null;
        if ($city !== null && $city !== '' && !in_array($city, ['mekke', 'medine'], true)) {
            throw P2Http::bad('city mekke ya da medine olmalı.');
        }
        $day = $q->query['day'] ?? null;
        if ($day !== null && $day !== '') {
            $from = $to = P2Http::day($day, 'day');
        } else {
            $from = P2Http::day($q->query['from'] ?? null, 'from');
            $to = isset($q->query['to']) && $q->query['to'] !== '' ? P2Http::day($q->query['to'], 'to') : $from;
        }
        if ($to < $from || (strtotime($to) - strtotime($from)) > 400 * 86400) {
            throw P2Http::bad('Tarih aralığı geçersiz (en çok 400 gün).');
        }
        $s->throttle('p2pt:' . $q->ip, 600, 60);
        $params = [$from, $to];
        $cityW = '';
        if (is_string($city) && $city !== '') {
            $cityW = ' AND city = ?';
            $params[] = $city;
        }
        $rows = $s->db()->all(
            "SELECT city, day::text AS day, gun, hicri, imsak, gunes, ogle, ikindi, aksam, yatsi FROM prayer_times
             WHERE day BETWEEN ?::date AND ?::date$cityW ORDER BY day, city",
            $params
        );
        return P2Http::cached($q, ['items' => array_map($ptDto, $rows)]);
    });

    // PUT /v1/admin/prayer-times {items: [{city, day, gun?, hicri?, imsak?, ...}]} (süper admin; upsert)
    $r->put('/v1/admin/prayer-times', static function (Request $q) use ($s, $times, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        $b = Json::body($q);
        Json::only($b, ['items']);
        $items = $b['items'] ?? null;
        if (!is_array($items) || !array_is_list($items) || $items === [] || count($items) > 100) {
            throw P2Http::bad('items 1-100 kayıtlık liste olmalı.');
        }
        $rows = [];
        foreach ($items as $i => $it) {
            if (!is_array($it)) {
                throw P2Http::bad("items[$i] nesne olmalı.");
            }
            Json::only($it, ['city', 'day', 'gun', 'hicri', ...$times]);
            if (!in_array($it['city'] ?? null, ['mekke', 'medine'], true)) {
                throw P2Http::bad("items[$i].city mekke ya da medine olmalı.");
            }
            $row = ['city' => $it['city'], 'day' => P2Http::day($it['day'] ?? null, "items[$i].day"),
                'gun' => P2Http::optStr($it, 'gun', 20), 'hicri' => P2Http::optStr($it, 'hicri', 60)];
            foreach ($times as $t) {
                $v = P2Http::optStr($it, $t, 5);
                if ($v !== null && preg_match('/^([01][0-9]|2[0-3]):[0-5][0-9]$/D', $v) !== 1) {
                    throw P2Http::bad("items[$i].$t HH:MM olmalı.");
                }
                $row[$t] = $v;
            }
            $rows[] = $row;
        }
        $s->db()->tx(static function (Db $d) use ($rows, $times) {
            foreach ($rows as $row) {
                $k = array_keys($row);
                $d->exec(
                    'INSERT INTO prayer_times (' . implode(', ', $k) . ') VALUES (' . implode(', ', array_fill(0, count($k), '?')) . ')
                     ON CONFLICT (city, day) DO UPDATE SET gun = EXCLUDED.gun, hicri = EXCLUDED.hicri, '
                    . implode(', ', array_map(static fn(string $t): string => "$t = EXCLUDED.$t", $times)),
                    array_values($row)
                );
            }
            RtEvents::publish($d, 'content:prayer_times', 'prayer_times_updated');
        });
        $audit($c, 'content_update', 'prayer_times', $rows[0]['city'] . '/' . $rows[0]['day'], ['count' => count($rows)]);
        return Json::ok(['ok' => true, 'count' => count($rows)]);
    });

    // DELETE /v1/admin/prayer-times/{city}/{day}: elle düzeltmeyi kaldırır (gün yeniden hesaplanır).
    $r->delete('/v1/admin/prayer-times/{city}/{day}', static function (Request $q, array $p) use ($s, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        if (!in_array($p['city'], ['mekke', 'medine'], true)) {
            throw P2Http::notFound();
        }
        $day = P2Http::day($p['day'], 'day');
        $n = $s->db()->tx(static function (Db $d) use ($p, $day) {
            $n = $d->exec('DELETE FROM prayer_times WHERE city = ? AND day = ?::date', [$p['city'], $day]);
            RtEvents::publish($d, 'content:prayer_times', 'prayer_times_updated');
            return $n;
        });
        $audit($c, 'content_update', 'prayer_times', $p['city'] . '/' . $day, ['reset' => 'otomatik']);
        return Json::ok(['ok' => true, 'deleted' => $n > 0]);
    });

    // ================================================================ content/{path}
    $validPath = static function (string $path): string {
        if (preg_match('/^[a-z0-9_-]{1,60}$/D', $path) !== 1) {
            throw P2Http::notFound();
        }
        return $path;
    };

    // GET /v1/content/{path} (oturumlu herkes; firestore.rules content: signedIn)
    $r->get('/v1/content/{path}', static function (Request $q, array $p) use ($s, $validPath) {
        $s->auth()->authenticate($q);
        $path = $validPath($p['path']);
        $row = $s->db()->one('SELECT data::text AS data, updated_at FROM content_docs WHERE path = ?', [$path]);
        return P2Http::cached($q, [
            'path' => $path,
            'data' => $row === null ? null : P2Http::obj(P2Http::jsonCol($row['data'])),
            'updated_at' => $row === null ? null : Db::iso($row['updated_at']),
        ], 60, false);
    });

    // PUT /v1/content/{path} {data: {...}, merge?: bool} (süper admin). merge: üst düzey alanlar birleşir.
    $r->put('/v1/content/{path}', static function (Request $q, array $p) use ($s, $validPath, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        $path = $validPath($p['path']);
        $b = Json::body($q);
        Json::only($b, ['data', 'merge']);
        $data = Validate::map($b['data'] ?? null, 'data', 14000);
        $merge = array_key_exists('merge', $b) ? Validate::bool($b['merge'], 'merge') : false;
        $row = $s->db()->tx(static function (Db $d) use ($path, $data, $merge, $c) {
            $row = $d->one(
                'INSERT INTO content_docs (path, data, updated_by) VALUES (?, ?::jsonb, ?)
                 ON CONFLICT (path) DO UPDATE SET data = ' . ($merge ? 'content_docs.data || EXCLUDED.data' : 'EXCLUDED.data')
                . ', updated_by = EXCLUDED.updated_by, updated_at = now() RETURNING data::text AS data, updated_at',
                [$path, Validate::json($data), $c->uid]
            );
            RtEvents::publish($d, 'content:' . $path, 'content_updated', $path);
            return $row;
        });
        $audit($c, 'content_update', 'content', $path, ['merge' => $merge]);
        return Json::ok(['path' => $path, 'data' => P2Http::obj(P2Http::jsonCol($row['data'])), 'updated_at' => Db::iso($row['updated_at'])]);
    });

    // ================================================================ paketler
    $paketCols = 'id, sira, aktif, ad::text AS ad, rozet::text AS rozet, sure_metni::text AS sure_metni, fiyat, para, sure_gun, kisi,
                  maddeler::text AS maddeler, magaza_urun::text AS magaza_urun, updated_at';
    $paketDto = static fn(array $x): array => [
        'id' => $x['id'],
        'sira' => (int)$x['sira'],
        'aktif' => (bool)$x['aktif'],
        'ad' => P2Http::obj(P2Http::jsonCol($x['ad'])),
        'rozet' => P2Http::obj(P2Http::jsonCol($x['rozet'])),
        'sure_metni' => P2Http::obj(P2Http::jsonCol($x['sure_metni'])),
        'fiyat' => (float)$x['fiyat'],
        'para' => $x['para'],
        'sure_gun' => $x['sure_gun'] === null ? null : (int)$x['sure_gun'],
        'kisi' => $x['kisi'] === null ? null : (int)$x['kisi'],
        'maddeler' => P2Http::jsonCol($x['maddeler']),
        'magaza_urun' => P2Http::obj(P2Http::jsonCol($x['magaza_urun'])),
        'updated_at' => Db::iso($x['updated_at']),
    ];

    $r->get('/v1/public/paketler', static function (Request $q) use ($s, $paketCols, $paketDto) {
        $rows = $s->db()->all("SELECT $paketCols FROM paketler ORDER BY sira, id");
        return P2Http::cached($q, ['items' => array_map($paketDto, $rows)]);
    });

    $paketId = static function (string $id): string {
        if (!in_array($id, ['ucretsiz', 'umre', 'aile', 'full'], true)) {
            throw P2Http::notFound('Böyle bir paket yok.');
        }
        return $id;
    };

    // PUT /v1/admin/paketler/{id}: belgenin tamamı (süper admin). Zorunlu: sira, aktif, ad, fiyat, para, maddeler.
    $r->put('/v1/admin/paketler/{id}', static function (Request $q, array $p) use ($s, $paketCols, $paketDto, $paketId, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        $id = $paketId($p['id']);
        $b = Json::body($q);
        Json::only($b, ['sira', 'aktif', 'ad', 'rozet', 'sure_metni', 'fiyat', 'para', 'sure_gun', 'kisi', 'maddeler', 'magaza_urun']);
        foreach (['sira', 'aktif', 'ad', 'fiyat', 'para', 'maddeler'] as $k) {
            if (!array_key_exists($k, $b)) {
                throw P2Http::bad("$k gerekli.");
            }
        }
        $fiyat = $b['fiyat'];
        if (!(is_int($fiyat) || is_float($fiyat)) || !is_finite((float)$fiyat) || $fiyat < 0 || $fiyat > 1e9) {
            throw P2Http::bad('fiyat 0 ya da pozitif sayı olmalı.');
        }
        if (!in_array($b['para'], ['TRY', 'USD'], true)) {
            throw P2Http::bad('para TRY ya da USD olmalı.');
        }
        $m = $b['maddeler'];
        if (!is_array($m) || !array_is_list($m) || count($m) < 1 || count($m) > 12) {
            throw P2Http::bad('maddeler 1-12 öğelik liste olmalı.');
        }
        foreach ($m as $i => $it) {
            if (is_string($it)) {
                if (mb_strlen($it) > 2000) {
                    throw P2Http::bad("maddeler[$i] çok uzun.");
                }
            } else {
                Validate::trMap($it, "maddeler[$i]");
            }
        }
        $row = [
            'id' => $id,
            'sira' => Validate::int($b['sira'], 'sira', -1000000, 1000000),
            'aktif' => Validate::bool($b['aktif'], 'aktif'),
            'ad' => Validate::json(Validate::trMap($b['ad'], 'ad')),
            'rozet' => isset($b['rozet']) ? Validate::json(Validate::trMap($b['rozet'], 'rozet')) : null,
            'sure_metni' => isset($b['sure_metni']) ? Validate::json(Validate::trMap($b['sure_metni'], 'sure_metni')) : null,
            'fiyat' => number_format((float)$fiyat, 2, '.', ''),
            'para' => $b['para'],
            'sure_gun' => isset($b['sure_gun']) ? Validate::int($b['sure_gun'], 'sure_gun', 0, 100000) : null,
            'kisi' => isset($b['kisi']) ? Validate::int($b['kisi'], 'kisi', 0, 1000) : null,
            'maddeler' => (string)json_encode($m, JSON_UNESCAPED_UNICODE),
            'magaza_urun' => isset($b['magaza_urun']) ? Validate::json(Validate::map($b['magaza_urun'], 'magaza_urun', 2000)) : null,
            'updated_by' => $c->uid,
        ];
        $saved = $s->db()->tx(static function (Db $d) use ($row, $paketCols) {
            $k = array_keys($row);
            $ph = array_map(static fn(string $x): string => in_array($x, ['ad', 'rozet', 'sure_metni', 'maddeler', 'magaza_urun'], true) ? '?::jsonb' : '?', $k);
            $upd = implode(', ', array_map(static fn(string $x): string => "$x = EXCLUDED.$x", array_diff($k, ['id'])));
            $saved = $d->one(
                'INSERT INTO paketler (' . implode(', ', $k) . ') VALUES (' . implode(', ', $ph) . ")
                 ON CONFLICT (id) DO UPDATE SET $upd, updated_at = now() RETURNING $paketCols",
                array_values($row)
            );
            RtEvents::publish($d, 'content:paketler', 'paket_updated', $row['id']);
            return $saved;
        });
        $audit($c, 'content_update', 'paketler', $id, ['fiyat' => $row['fiyat'], 'para' => $row['para'], 'aktif' => $row['aktif']]);
        return Json::ok(['paket' => $paketDto($saved)]);
    });

    $r->delete('/v1/admin/paketler/{id}', static function (Request $q, array $p) use ($s, $paketId, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        $id = $paketId($p['id']);
        $s->db()->tx(static function (Db $d) use ($id) {
            $d->exec('DELETE FROM paketler WHERE id = ?', [$id]);
            RtEvents::publish($d, 'content:paketler', 'paket_deleted', $id);
        });
        $audit($c, 'content_delete', 'paketler', $id);
        return Json::ok(['ok' => true]);
    });

    // ================================================================ rehber_mekanlar (gezilecek yerler)
    $mekanCols = 'id, veri::text AS veri, durum, yeni, sira, gorsel_id, gorsel_kaldir, gorsel_yazar, updated_by, updated_by_ad, updated_at';
    $mekanDto = static fn(array $x): array => [
        'id' => $x['id'],
        'veri' => P2Http::obj(P2Http::jsonCol($x['veri'])),
        'durum' => $x['durum'],
        'yeni' => (bool)$x['yeni'],
        'sira' => $x['sira'] === null ? null : (int)$x['sira'],
        'gorsel_id' => $x['gorsel_id'],
        'gorsel_kaldir' => (bool)$x['gorsel_kaldir'],
        'gorsel_yazar' => $x['gorsel_yazar'],
        'updated_by_uid' => $x['updated_by'],
        'updated_by_ad' => $x['updated_by_ad'],
        'updated_at' => Db::iso($x['updated_at']),
    ];
    $mekanId = static function (string $id): string {
        if (preg_match('/^[a-z][a-z0-9_]{1,58}[a-z0-9]$/D', $id) !== 1) {
            throw P2Http::notFound();
        }
        return $id;
    };

    $r->get('/v1/public/rehber-mekanlar', static function (Request $q) use ($s, $mekanCols, $mekanDto) {
        $rows = $s->db()->all("SELECT $mekanCols FROM rehber_mekanlar ORDER BY sira NULLS LAST, id");
        return P2Http::cached($q, ['items' => array_map($mekanDto, $rows)]);
    });

    // PUT /v1/admin/rehber-mekanlar/{id}: oluşturur ya da yalnız verilen alanları günceller (genel admin).
    $r->put('/v1/admin/rehber-mekanlar/{id}', static function (Request $q, array $p) use ($s, $mekanCols, $mekanDto, $mekanId, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $id = $mekanId($p['id']);
        $b = Json::body($q);
        Json::only($b, ['veri', 'durum', 'yeni', 'sira', 'gorsel_id', 'gorsel_kaldir', 'gorsel_yazar']);
        $f = [];
        if (array_key_exists('veri', $b)) {
            $f['veri'] = Validate::json(Validate::map($b['veri'], 'veri', 14000));
        }
        if (array_key_exists('durum', $b)) {
            if (!in_array($b['durum'], ['aktif', 'gizli'], true)) {
                throw P2Http::bad('durum aktif ya da gizli olmalı.');
            }
            $f['durum'] = $b['durum'];
        }
        if (array_key_exists('yeni', $b)) {
            $f['yeni'] = Validate::bool($b['yeni'], 'yeni');
        }
        if (array_key_exists('sira', $b)) {
            $f['sira'] = $b['sira'] === null ? null : Validate::int($b['sira'], 'sira', 1, 9999);
        }
        if (array_key_exists('gorsel_id', $b)) {
            $g = $b['gorsel_id'];
            if (!is_string($g) || ($g !== '' && preg_match('/^[A-Za-z0-9_-]{6,64}$/D', $g) !== 1)) {
                throw P2Http::bad('gorsel_id geçersiz.');
            }
            $f['gorsel_id'] = $g === '' ? null : $g;
        }
        if (array_key_exists('gorsel_kaldir', $b)) {
            $f['gorsel_kaldir'] = Validate::bool($b['gorsel_kaldir'], 'gorsel_kaldir');
        }
        if (array_key_exists('gorsel_yazar', $b)) {
            $f['gorsel_yazar'] = P2Http::optStr($b, 'gorsel_yazar', 120);
        }
        $f['updated_by'] = $c->uid;
        $f['updated_by_ad'] = mb_substr($c->name(), 0, 120);
        $row = $s->db()->tx(static function (Db $d) use ($id, $f, $mekanCols) {
            $k = array_keys($f);
            $ph = array_map(static fn(string $x): string => $x === 'veri' ? '?::jsonb' : '?', $k);
            $upd = implode(', ', array_map(static fn(string $x): string => "$x = EXCLUDED.$x", $k));
            $row = $d->one(
                'INSERT INTO rehber_mekanlar (id, ' . implode(', ', $k) . ') VALUES (?, ' . implode(', ', $ph) . ")
                 ON CONFLICT (id) DO UPDATE SET $upd, updated_at = now() RETURNING $mekanCols",
                [$id, ...array_values($f)]
            );
            RtEvents::publish($d, 'content:rehber_mekanlar', 'rehber_mekan_updated', $id);
            return $row;
        });
        $audit($c, 'content_update', 'rehber_mekanlar', $id);
        return Json::ok(['mekan' => $mekanDto($row)]);
    });

    $r->delete('/v1/admin/rehber-mekanlar/{id}', static function (Request $q, array $p) use ($s, $mekanId, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $id = $mekanId($p['id']);
        $s->db()->tx(static function (Db $d) use ($id) {
            $d->exec('DELETE FROM rehber_mekanlar WHERE id = ?', [$id]);
            RtEvents::publish($d, 'content:rehber_mekanlar', 'rehber_mekan_deleted', $id);
        });
        $audit($c, 'content_delete', 'rehber_mekanlar', $id);
        return Json::ok(['ok' => true]);
    });

    // ---------------------------------------------------------------- rehber_gorseller
    $gorselDto = static fn(array $x): array => [
        'id' => $x['id'], 'mekan_id' => $x['mekan_id'], 'file_id' => $x['file_id'],
        'url' => '/v1/files/' . rawurlencode((string)$x['file_id']),
        'en' => (int)$x['en'], 'boy' => (int)$x['boy'], 'updated_by_ad' => $x['updated_by_ad'], 'updated_at' => Db::iso($x['updated_at']),
    ];
    $r->get('/v1/public/rehber-gorseller', static function (Request $q) use ($s, $gorselDto) {
        $m = $q->query['mekan_id'] ?? null;
        if ($m !== null && $m !== '' && (!is_string($m) || preg_match('/^[a-z][a-z0-9_]{1,58}[a-z0-9]$/D', $m) !== 1)) {
            throw P2Http::bad('mekan_id geçersiz.');
        }
        $rows = is_string($m) && $m !== ''
            ? $s->db()->all('SELECT * FROM rehber_gorseller WHERE mekan_id = ? ORDER BY updated_at DESC, id', [$m])
            : $s->db()->all('SELECT * FROM rehber_gorseller ORDER BY mekan_id, updated_at DESC, id LIMIT 2000');
        return P2Http::cached($q, ['items' => array_map($gorselDto, $rows)]);
    });

    // POST /v1/admin/rehber-gorseller {id, mekan_id, file_id, en, boy}: değişmez; yenisi eklenir, eskisi silinir.
    $r->post('/v1/admin/rehber-gorseller', static function (Request $q) use ($s, $gorselDto, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $b = Json::body($q);
        Json::only($b, ['id', 'mekan_id', 'file_id', 'en', 'boy']);
        $id = $b['id'] ?? null;
        if (!is_string($id) || preg_match('/^[A-Za-z0-9_-]{6,64}$/D', $id) !== 1) {
            throw P2Http::bad('id 6-64 karakter [A-Za-z0-9_-] olmalı.');
        }
        $mekan = $b['mekan_id'] ?? null;
        if (!is_string($mekan) || preg_match('/^[a-z][a-z0-9_]{1,58}[a-z0-9]$/D', $mekan) !== 1) {
            throw P2Http::bad('mekan_id geçersiz.');
        }
        $file = P2Http::optId($b, 'file_id') ?? throw P2Http::bad('file_id gerekli.');
        $en = Validate::int($b['en'] ?? null, 'en', 1, 20000);
        $boy = Validate::int($b['boy'] ?? null, 'boy', 1, 20000);
        $db = $s->db();
        if ($db->value("SELECT 1 FROM files WHERE id = ? AND kind = 'rehber_gorsel'", [$file]) === null) {
            throw P2Http::bad('file_id bir rehber görseli olmalı.');
        }
        if ($db->value('SELECT 1 FROM rehber_mekanlar WHERE id = ?', [$mekan]) === null) {
            throw P2Http::bad('mekan_id bulunamadı.');
        }
        try {
            $row = $db->tx(static function (Db $d) use ($id, $mekan, $file, $en, $boy, $c) {
                $row = $d->one(
                    'INSERT INTO rehber_gorseller (id, mekan_id, file_id, en, boy, updated_by, updated_by_ad) VALUES (?, ?, ?, ?, ?, ?, ?) RETURNING *',
                    [$id, $mekan, $file, $en, $boy, $c->uid, mb_substr($c->name(), 0, 120)]
                );
                RtEvents::publish($d, 'content:rehber_mekanlar', 'rehber_gorsel_created', $id);
                return $row;
            });
        } catch (\PDOException $e) {
            if (Db::isUniqueViolation($e)) {
                throw new ApiException(409, 'conflict', 'Bu görsel kimliği zaten var.');
            }
            throw $e;
        }
        $audit($c, 'content_update', 'rehber_gorseller', $id, ['mekan_id' => $mekan]);
        return Json::ok(['gorsel' => $gorselDto($row)], 201);
    });

    $r->delete('/v1/admin/rehber-gorseller/{id}', static function (Request $q, array $p) use ($s, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $id = $p['id'];
        $s->db()->tx(static function (Db $d) use ($id) {
            $d->exec('DELETE FROM rehber_gorseller WHERE id = ?', [$id]);
            RtEvents::publish($d, 'content:rehber_mekanlar', 'rehber_gorsel_deleted', $id);
        });
        $audit($c, 'content_delete', 'rehber_gorseller', $id);
        return Json::ok(['ok' => true]);
    });

    // ---------------------------------------------------------------- rehber_notlari (yalnız genel admin)
    $notDto = static fn(array $x): array => ['id' => $x['id'], 'not' => $x['notu'], 'updated_by_uid' => $x['updated_by'],
        'updated_by_ad' => $x['updated_by_ad'], 'updated_at' => Db::iso($x['updated_at'])];
    $r->get('/v1/admin/rehber-notlari', static function (Request $q) use ($s, $notDto) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        return Json::ok(['items' => array_map($notDto, $s->db()->all('SELECT * FROM rehber_notlari ORDER BY id'))]);
    });
    $r->put('/v1/admin/rehber-notlari/{id}', static function (Request $q, array $p) use ($s, $notDto) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        if (!P2Http::isId($p['id'])) {
            throw P2Http::notFound();
        }
        $b = Json::body($q);
        Json::only($b, ['not']);
        $not = P2Http::str($b, 'not', 4000, 0);
        $row = $s->db()->one(
            'INSERT INTO rehber_notlari (id, notu, updated_by, updated_by_ad) VALUES (?, ?, ?, ?)
             ON CONFLICT (id) DO UPDATE SET notu = EXCLUDED.notu, updated_by = EXCLUDED.updated_by,
               updated_by_ad = EXCLUDED.updated_by_ad, updated_at = now() RETURNING *',
            [$p['id'], $not, $c->uid, mb_substr($c->name(), 0, 120)]
        );
        return Json::ok(['not' => $notDto($row)]);
    });
    $r->delete('/v1/admin/rehber-notlari/{id}', static function (Request $q, array $p) use ($s) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $s->db()->exec('DELETE FROM rehber_notlari WHERE id = ?', [$p['id']]);
        return Json::ok(['ok' => true]);
    });

    // ---------------------------------------------------------------- rehber_ai_istekleri (genel admin açar/okur/siler)
    $aiDto = static fn(array $x): array => ['id' => $x['id'], 'ad' => $x['ad'], 'ipucu' => $x['ipucu'], 'durum' => $x['durum'],
        'hata' => $x['hata'], 'isteyen_uid' => $x['isteyen_uid'], 'isteyen_ad' => $x['isteyen_ad'], 'created_at' => Db::iso($x['created_at']),
        'guncellendi' => Db::iso($x['guncellendi']), 'mekan_id' => $x['mekan_id'], 'gorsel' => $x['gorsel']];
    $r->get('/v1/admin/rehber-ai-istekleri', static function (Request $q) use ($s, $aiDto) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        return Json::ok(['items' => array_map($aiDto, $s->db()->all('SELECT * FROM rehber_ai_istekleri ORDER BY created_at DESC, id LIMIT 200'))]);
    });
    $r->post('/v1/admin/rehber-ai-istekleri', static function (Request $q) use ($s, $aiDto) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $b = Json::body($q);
        Json::only($b, ['ad', 'ipucu']);
        $ad = P2Http::str($b, 'ad', 120, 2);
        $ipucu = array_key_exists('ipucu', $b) ? P2Http::str($b, 'ipucu', 500, 0) : '';
        $s->throttle('p2ai:' . $c->uid, 20, 3600);
        $row = $s->db()->one(
            "INSERT INTO rehber_ai_istekleri (ad, ipucu, durum, hata, isteyen_uid, isteyen_ad) VALUES (?, ?, 'bekliyor', '', ?, ?) RETURNING *",
            [$ad, $ipucu, $c->uid, mb_substr($c->name(), 0, 120)]
        );
        return Json::ok(['istek' => $aiDto($row)], 201);
    });
    // Kuyruğu işleyen betik: sahiplenme (yalnız 'bekliyor' olan, tek işlem) ve durum bildirimi.
    $r->post('/v1/admin/rehber-ai-istekleri/{id}/al', static function (Request $q, array $p) use ($s, $aiDto) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $row = $s->db()->one("UPDATE rehber_ai_istekleri SET durum = 'isleniyor', guncellendi = ? WHERE id = ? AND durum = 'bekliyor' RETURNING *",
            [Db::ts($s->clock->now()), $p['id']]);
        if ($row === null) {
            throw new \UmreApi\ApiException(409, 'conflict', 'İstek yok ya da başka bir çalışma aldı.');
        }
        return Json::ok(['istek' => $aiDto($row)]);
    }, ['body' => 'any']);
    $r->patch('/v1/admin/rehber-ai-istekleri/{id}', static function (Request $q, array $p) use ($s, $aiDto) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $b = Json::body($q);
        Json::only($b, ['durum', 'hata', 'mekan_id', 'gorsel']);
        if (!in_array($b['durum'] ?? null, ['tamam', 'hata'], true)) {
            throw P2Http::bad('durum tamam|hata olmalı.');
        }
        $gorsel = $b['gorsel'] ?? null;
        if ($gorsel !== null && !is_bool($gorsel)) {
            throw P2Http::bad('gorsel true/false olmalı.');
        }
        $row = $s->db()->one(
            'UPDATE rehber_ai_istekleri SET durum = ?, hata = ?, mekan_id = ?, gorsel = ?, guncellendi = ? WHERE id = ? RETURNING *',
            [$b['durum'], isset($b['hata']) ? P2Http::str($b, 'hata', 500, 0) : '', P2Http::optId($b, 'mekan_id'),
                $gorsel === null ? null : ($gorsel ? 'true' : 'false'), Db::ts($s->clock->now()), $p['id']]
        );
        if ($row === null) {
            throw P2Http::notFound();
        }
        return Json::ok(['istek' => $aiDto($row)]);
    });
    $r->delete('/v1/admin/rehber-ai-istekleri/{id}', static function (Request $q, array $p) use ($s) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $s->db()->exec('DELETE FROM rehber_ai_istekleri WHERE id = ?', [$p['id']]);
        return Json::ok(['ok' => true]);
    });

    // ================================================================ site_icerik
    $siteDto = static fn(array $x): array => [
        'sayfa' => $x['sayfa'],
        'tr' => P2Http::obj(P2Http::jsonCol($x['tr'])),
        'en' => P2Http::obj(P2Http::jsonCol($x['en'])),
        'ar' => P2Http::obj(P2Http::jsonCol($x['ar'])),
        'not' => $x['notu'],
        'istendi_at' => Db::iso($x['istendi_at']),
        'istendi_by_ad' => $x['istendi_by_ad'],
        'updated_by_uid' => $x['updated_by'],
        'updated_by_ad' => $x['updated_by_ad'],
        'updated_at' => Db::iso($x['updated_at']),
    ];
    $siteCols = 'sayfa, tr::text AS tr, en::text AS en, ar::text AS ar, notu, istendi_at, istendi_by_ad, updated_by, updated_by_ad, updated_at';
    $sayfa = static function (string $v): string {
        if (preg_match('/^[a-z0-9_-]{1,80}$/D', $v) !== 1) {
            throw P2Http::notFound();
        }
        return $v;
    };
    $r->get('/v1/public/site-icerik', static function (Request $q) use ($s, $siteDto, $siteCols) {
        return P2Http::cached($q, ['items' => array_map($siteDto, $s->db()->all("SELECT $siteCols FROM site_icerik ORDER BY sayfa"))]);
    });
    $r->get('/v1/public/site-icerik/{sayfa}', static function (Request $q, array $p) use ($s, $siteDto, $siteCols, $sayfa) {
        $row = $s->db()->one("SELECT $siteCols FROM site_icerik WHERE sayfa = ?", [$sayfa($p['sayfa'])]);
        if ($row === null) {
            throw P2Http::notFound('Sayfa bulunamadı.');
        }
        return P2Http::cached($q, ['sayfa' => $siteDto($row)]);
    });
    // PUT /v1/admin/site-icerik/{sayfa} {tr?, en?, ar?, not?, istendi?: true} (genel admin; verilen alanlar güncellenir)
    $r->put('/v1/admin/site-icerik/{sayfa}', static function (Request $q, array $p) use ($s, $siteDto, $siteCols, $sayfa, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isGlobal());
        $id = $sayfa($p['sayfa']);
        $b = Json::body($q);
        Json::only($b, ['tr', 'en', 'ar', 'not', 'istendi']);
        $f = [];
        foreach (['tr', 'en', 'ar'] as $l) {
            if (array_key_exists($l, $b)) {
                $f[$l] = Validate::json(Validate::map($b[$l], $l, 12000));
            }
        }
        if (array_key_exists('not', $b)) {
            $f['notu'] = P2Http::optStr($b, 'not', 1000);
        }
        $ad = mb_substr($c->name(), 0, 120);
        $istendi = array_key_exists('istendi', $b) && Validate::bool($b['istendi'], 'istendi');
        $f['updated_by'] = $c->uid;
        $f['updated_by_ad'] = $ad;
        $row = $s->db()->tx(static function (Db $d) use ($id, $f, $istendi, $ad, $siteCols) {
            $k = array_keys($f);
            $ph = array_map(static fn(string $x): string => in_array($x, ['tr', 'en', 'ar'], true) ? '?::jsonb' : '?', $k);
            $upd = array_map(static fn(string $x): string => "$x = EXCLUDED.$x", $k);
            $extraCols = $istendi ? ', istendi_at, istendi_by_ad' : '';
            $extraVals = $istendi ? ', now(), ?' : '';
            if ($istendi) {
                $upd[] = 'istendi_at = now()';
                $upd[] = 'istendi_by_ad = EXCLUDED.istendi_by_ad';
            }
            $params = [$id, ...array_values($f)];
            if ($istendi) {
                $params[] = $ad;
            }
            $row = $d->one(
                'INSERT INTO site_icerik (sayfa, ' . implode(', ', $k) . $extraCols . ') VALUES (?, ' . implode(', ', $ph) . $extraVals . ')
                 ON CONFLICT (sayfa) DO UPDATE SET ' . implode(', ', $upd) . ", updated_at = now() RETURNING $siteCols",
                $params
            );
            RtEvents::publish($d, 'content:site_icerik', 'site_icerik_updated', $id);
            return $row;
        });
        $audit($c, 'content_update', 'site_icerik', $id, ['istendi' => $istendi]);
        return Json::ok(['sayfa' => $siteDto($row)]);
    });
    $r->delete('/v1/admin/site-icerik/{sayfa}', static function (Request $q, array $p) use ($s, $sayfa, $audit) {
        $c = $s->auth()->authenticate($q);
        Policy::require($c->isSuper());
        $id = $sayfa($p['sayfa']);
        $s->db()->tx(static function (Db $d) use ($id) {
            $d->exec('DELETE FROM site_icerik WHERE sayfa = ?', [$id]);
            RtEvents::publish($d, 'content:site_icerik', 'site_icerik_deleted', $id);
        });
        $audit($c, 'content_delete', 'site_icerik', $id);
        return Json::ok(['ok' => true]);
    });
};
