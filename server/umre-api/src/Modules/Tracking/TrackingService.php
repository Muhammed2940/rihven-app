<?php
declare(strict_types=1);

namespace UmreApi\Modules\Tracking;

use UmreApi\ApiException;
use UmreApi\Auth\Ctx;
use UmreApi\Auth\Policy;
use UmreApi\Db;
use UmreApi\Modules\Location\LocationService;
use UmreApi\Modules\Users\In;
use UmreApi\Services;
use UmreApi\Tracking;

/**
 * P5 Aile Takibi (PostgreSQL). Eski Firestore + RTDB yolu src/Tracking.php'de duruyor (track_source = 'firebase').
 * Yetki kaynağı firestore.rules `match /tracking_links/{hash}` ve database.rules.json `tracking_public`:
 *  - bağlantı: sahibi (ücretli Aile/Full bireysel ya da acente misafiri) açar; okuma/silme sahibi ve süper;
 *    güncelleme yalnız sahibi ve iptal edilmemişken (label, approx, hidden_until ≤ 121 dk, revoked);
 *    süre en çok 30 gün, bireyselde paket bitişini geçemez;
 *  - views: yalnız sunucu yazar; sahibi okur/siler;
 *  - pub_* (eski tracking_public): sahibinin yazdığı, ziyaretçiye gösterilen (approx ise yaklaşık) konum.
 * POST /v1/track (herkese açık) eski uçla aynı yanıtı verir; konum kaynağı user_locations ya da pub_* (yenisi).
 */
final class TrackingService
{
    private const APPROX_MIN_ACCURACY = 1500;
    private const DEFAULT_ACCURACY = 50;
    private const MAX_LINKS = 50;
    private const FIELDS = ['hash', 'owner_uid', 'kind', 'agency_id', 'label', 'approx', 'hidden_until', 'revoked', 'created_at',
        'expires_at', 'pub_name', 'pub_lat', 'pub_lng', 'pub_accuracy', 'pub_updated_at'];
    private const TS = ['hidden_until', 'created_at', 'expires_at', 'pub_updated_at'];

    public function __construct(private Services $s)
    {
    }

    private function now(): int
    {
        return $this->s->clock->now();
    }

    /** @param array<string,mixed> $r @return array<string,mixed> */
    public static function dto(array $r): array
    {
        $o = In::dto($r, self::FIELDS, self::TS);
        foreach (['pub_lat', 'pub_lng', 'pub_accuracy'] as $k) {
            $o[$k] = $o[$k] === null ? null : (float)$o[$k];
        }
        return $o;
    }

    private static function hash(string $h): string
    {
        if (preg_match('/^[0-9a-f]{64}$/D', $h) !== 1) {
            throw In::notFound('Bağlantı');
        }
        return $h;
    }

    /** @return array<string,mixed> */
    private function owned(Db $d, Ctx $c, string $hash, bool $lock, bool $superOk): array
    {
        $r = $d->one('SELECT * FROM tracking_links WHERE hash = ?' . ($lock ? ' FOR UPDATE' : ''), [self::hash($hash)]);
        if ($r === null || !($r['owner_uid'] === $c->uid || ($superOk && $c->isSuper()))) {
            throw In::notFound('Bağlantı');
        }
        return $r;
    }

    // ---------------------------------------------------------------- bağlantılar

    /**
     * POST /v1/tracking-links {hash, label, approx, expires_at}. Jetonu istemci üretir; sunucu yalnız sha256'sını görür.
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function create(Ctx $c, array $b): array
    {
        $extra = array_diff(array_keys($b), ['hash', 'label', 'approx', 'expires_at']);
        if ($extra !== []) {
            throw In::bad('İzin verilmeyen alan: ' . implode(', ', $extra) . '.');
        }
        $hash = $b['hash'] ?? null;
        if (!is_string($hash) || preg_match('/^[0-9a-f]{64}$/D', $hash) !== 1) {
            throw In::bad('hash 64 küçük onaltılık karakter (sha256) olmalı.');
        }
        $label = In::str($b, 'label', 30);
        $approx = In::bool($b, 'approx');
        $exp = In::optTs($b, 'expires_at');
        $now = $this->now();
        if ($c->role === 'misafir' && $c->agency !== null) {
            [$kind, $agency, $limit] = ['acente', $c->agency, null];
        } elseif ($this->s->policy()->paid($c, ['aile', 'full'], $now)) {
            $limit = Db::epoch($this->s->db()->value('SELECT paid_until FROM entitlements WHERE user_id = ?', [$c->uid]));
            [$kind, $agency] = ['bireysel', null];
        } else {
            throw new ApiException(403, 'plan_required', 'Aile Takibi için Aile ya da Full paket gerekli.');
        }
        $e = $exp === null ? null : Db::epoch($exp);
        if ($e === null || $e <= $now || $e > $now + 30 * 86400 || ($limit !== null && $e > $limit)) {
            throw In::bad('expires_at gelecekte, en çok 30 gün sonra' . ($limit !== null ? ' ve paket bitişinden önce' : '') . ' olmalı.');
        }
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $hash, $label, $approx, $kind, $agency, $exp, $now): array {
            $n = (int)$d->value('SELECT count(*) FROM tracking_links WHERE owner_uid = ?', [$c->uid]);
            if ($n >= self::MAX_LINKS) {
                throw new ApiException(409, 'limit_reached', 'En çok ' . self::MAX_LINKS . ' bağlantı açılabilir; eskileri silin.');
            }
            $r = $d->one(
                'INSERT INTO tracking_links (hash, owner_uid, kind, agency_id, label, approx, created_at, expires_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (hash) DO NOTHING RETURNING *',
                [$hash, $c->uid, $kind, $agency, $label, $approx ? 'true' : 'false', Db::ts($now), $exp]
            );
            if ($r === null) {
                throw new ApiException(409, 'exists', 'Bu bağlantı zaten var.');
            }
            return $r;
        }));
    }

    /** GET /v1/tracking-links[?owner_uid=] @param array<string,mixed> $q @return list<array<string,mixed>> */
    public function list(Ctx $c, array $q): array
    {
        $owner = In::qId($q, 'owner_uid') ?? $c->uid;
        Policy::require($owner === $c->uid || $c->isSuper());
        return array_map(self::dto(...), $this->s->db()->all('SELECT * FROM tracking_links WHERE owner_uid = ? ORDER BY created_at DESC, hash', [$owner]));
    }

    /** @return array<string,mixed> */
    public function get(Ctx $c, string $hash): array
    {
        return self::dto($this->owned($this->s->db(), $c, $hash, false, true));
    }

    /**
     * PATCH /v1/tracking-links/{hash}: label, approx, hidden_until (null ya da en çok 121 dk sonrası), revoked.
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function patch(Ctx $c, string $hash, array $b): array
    {
        $extra = array_diff(array_keys($b), ['label', 'approx', 'hidden_until', 'revoked']);
        if ($extra !== [] || $b === []) {
            throw In::bad($b === [] ? 'Değişecek alan yok.' : 'İzin verilmeyen alan: ' . implode(', ', $extra) . '.');
        }
        $now = $this->now();
        $set = [];
        if (array_key_exists('label', $b)) {
            $set['label'] = In::str($b, 'label', 30);
        }
        if (array_key_exists('approx', $b)) {
            $set['approx'] = In::bool($b, 'approx') ? 'true' : 'false';
        }
        if (array_key_exists('revoked', $b)) {
            $set['revoked'] = In::bool($b, 'revoked') ? 'true' : 'false';
        }
        if (array_key_exists('hidden_until', $b)) {
            $h = In::optTs($b, 'hidden_until');
            if ($h !== null && (int)Db::epoch($h) > $now + 121 * 60) {
                throw In::bad('hidden_until en çok 2 saat sonrası olabilir.');
            }
            $set['hidden_until'] = $h;
        }
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $hash, $set): array {
            $r = $this->owned($d, $c, $hash, true, false);
            if ($r['revoked'] === true) {
                throw new ApiException(409, 'link_revoked', 'Bu bağlantı iptal edildi.');
            }
            // Yaklaşık konuma geçilirse eski tam konum ziyaretçiye gösterilmesin.
            if (($set['approx'] ?? null) === 'true' && $r['approx'] !== true) {
                $set += ['pub_lat' => null, 'pub_lng' => null, 'pub_accuracy' => null, 'pub_updated_at' => null];
            }
            $sql = implode(', ', array_map(static fn(string $k): string => "$k = ?", array_keys($set)));
            return (array)$d->one("UPDATE tracking_links SET $sql WHERE hash = ? RETURNING *", [...array_values($set), $r['hash']]);
        }));
    }

    public function delete(Ctx $c, string $hash): void
    {
        $this->s->db()->tx(function (Db $d) use ($c, $hash): void {
            $r = $this->owned($d, $c, $hash, true, true);
            $d->exec('DELETE FROM tracking_links WHERE hash = ?', [$r['hash']]);
        });
    }

    /**
     * PUT /v1/tracking-links/{hash}/position {name, latitude, longitude, accuracy, updated_at?(ms)}; latitude null: temizle.
     * approx bağlantıda sunucu yuvarlar (2 ondalık, doğruluk ≥ 1500 m).
     * @param array<string,mixed> $b
     * @return array<string,mixed>
     */
    public function position(Ctx $c, string $hash, array $b): array
    {
        $now = $this->now();
        $clear = array_key_exists('latitude', $b) && $b['latitude'] === null;
        $name = $clear ? null : In::str($b, 'name', 40);
        $lat = $clear ? null : In::optFloat($b, 'latitude', -90, 90);
        $lng = $clear ? null : In::optFloat($b, 'longitude', -180, 180);
        if (!$clear && ($lat === null || $lng === null)) {
            throw In::bad('latitude ve longitude gerekli.');
        }
        $acc = $clear ? null : (In::optFloat($b, 'accuracy', 0, 1e7) ?? (float)self::DEFAULT_ACCURACY);
        $t = $b['updated_at'] ?? null;
        $tMs = is_int($t) && $t > 0 && $t <= $now * 1000 + 300_000 ? $t : $now * 1000;
        return self::dto($this->s->db()->tx(function (Db $d) use ($c, $hash, $clear, $name, $lat, $lng, $acc, $tMs, $now): array {
            $r = $this->owned($d, $c, $hash, true, false);
            if ($r['revoked'] === true) {
                throw new ApiException(409, 'link_revoked', 'Bu bağlantı iptal edildi.');
            }
            if ((int)Db::epoch($r['expires_at']) <= $now) {
                throw new ApiException(410, 'link_expired', 'Bu bağlantının süresi doldu.');
            }
            if ($clear) {
                return (array)$d->one('UPDATE tracking_links SET pub_lat = NULL, pub_lng = NULL, pub_accuracy = NULL, pub_updated_at = NULL WHERE hash = ? RETURNING *', [$r['hash']]);
            }
            if ($r['approx'] === true) {
                [$lat, $lng, $acc] = [round((float)$lat, 2), round((float)$lng, 2), max((float)$acc, (float)self::APPROX_MIN_ACCURACY)];
            }
            return (array)$d->one(
                'UPDATE tracking_links SET pub_name = ?, pub_lat = ?, pub_lng = ?, pub_accuracy = ?, pub_updated_at = ? WHERE hash = ? RETURNING *',
                [$name, $lat, $lng, $acc, LocationService::tsMs($tMs), $r['hash']]
            );
        }));
    }

    /** GET /v1/tracking-links/{hash}/views @return list<array<string,mixed>> */
    public function views(Ctx $c, string $hash): array
    {
        $r = $this->owned($this->s->db(), $c, $hash, false, false);
        return array_map(static fn(array $v): array => [
            'visitor_key' => $v['visitor_key'], 'device' => $v['device'], 'count' => (int)$v['count'],
            'first_at' => Db::iso($v['first_at']), 'last_at' => Db::iso($v['last_at']),
        ], $this->s->db()->all('SELECT * FROM tracking_link_views WHERE hash = ? ORDER BY last_at DESC', [$r['hash']]));
    }

    public function deleteViews(Ctx $c, string $hash): int
    {
        $r = $this->owned($this->s->db(), $c, $hash, false, false);
        return $this->s->db()->exec('DELETE FROM tracking_link_views WHERE hash = ?', [$r['hash']]);
    }

    // ---------------------------------------------------------------- POST /v1/track (herkese açık)

    /** @return array<string,mixed> eski uçla aynı yanıt (docs/plan/AILE_TAKIBI_SOZLESME.md) */
    public function lookup(string $token, string $ip, string $ua): array
    {
        if (!Tracking::validToken($token)) {
            throw new ApiException(400, 'bad_request', 'Bağlantı geçersiz.');
        }
        $hash = hash('sha256', $token);
        $now = $this->now();
        $body = $this->build($hash, $now);
        $this->recordView($hash, $ip, $ua, $now);
        return $body;
    }

    /** @return array<string,mixed> */
    private function build(string $hash, int $now): array
    {
        $db = $this->s->db();
        $link = $db->one('SELECT * FROM tracking_links WHERE hash = ?', [$hash]);
        if ($link === null) {
            throw new ApiException(404, 'not_found', 'Bu bağlantı bulunamadı.');
        }
        if ($link['revoked'] === true) {
            throw new ApiException(410, 'link_revoked', 'Bu bağlantı iptal edildi.');
        }
        $exp = (int)Db::epoch($link['expires_at']);
        if ($exp <= $now) {
            throw new ApiException(410, 'link_expired', 'Bu bağlantının süresi doldu.');
        }
        $uid = $link['owner_uid'];
        $user = $db->one('SELECT user_type, agency_id, user_name, disabled, deleted_at FROM users WHERE id = ?', [$uid]);
        if ($user === null || $user['disabled'] === true || $user['deleted_at'] !== null) {
            throw self::planEnded();
        }
        if ($link['kind'] === 'bireysel') {
            $ent = $db->one('SELECT paket, status, paid_until FROM entitlements WHERE user_id = ?', [$uid]);
            if ($user['agency_id'] !== null || $ent === null || !in_array($ent['paket'], ['aile', 'full'], true)
                || $ent['status'] !== 'active' || (int)Db::epoch($ent['paid_until']) <= $now) {
                throw self::planEnded();
            }
        } elseif ($user['user_type'] !== 'misafir' || $user['agency_id'] !== $link['agency_id']) {
            throw self::planEnded();
        }

        $name = trim(explode(' ', trim((string)$user['user_name']))[0] ?? '');
        $approx = $link['approx'] === true;
        $hid = Db::epoch($link['hidden_until']);
        $hiddenMs = $hid !== null && $hid > $now ? $hid * 1000 : null;
        $out = [
            'status' => 'ok',
            'name' => $name,
            'approx' => $approx,
            'hidden_until' => $hiddenMs,
            'location' => null,
            'place' => null,
            'expires_at' => $exp * 1000,
            'server_time' => $now * 1000,
            'refresh_sec' => Tracking::REFRESH_SEC,
        ];
        if ($hiddenMs !== null) {
            $out['status'] = 'hidden';
            return $out;
        }
        $loc = $this->location($link);
        if ($loc === null) {
            $out['status'] = 'no_location';
            return $out;
        }
        [$lat, $lng, $acc, $updated] = $loc;
        if ($approx) {
            $lat = round($lat, 2);
            $lng = round($lng, 2);
            $acc = max($acc, self::APPROX_MIN_ACCURACY);
        } else {
            $lat = round($lat, 5);
            $lng = round($lng, 5);
        }
        $out['location'] = ['lat' => $lat, 'lng' => $lng, 'accuracy' => $acc, 'updated_at' => $updated];
        $out['place'] = Tracking::place($lat, $lng, $approx);
        return $out;
    }

    /**
     * Son konum: user_locations (arka plan servisi; bağlantının türüyle aynı kapsam) ya da pub_* — hangisi yeniyse.
     * @param array<string,mixed> $link
     * @return array{0:float,1:float,2:int,3:int}|null
     */
    private function location(array $link): ?array
    {
        $l = $link['kind'] === 'bireysel'
            ? $this->s->db()->one('SELECT latitude, longitude, accuracy, recorded_at FROM user_locations WHERE user_id = ? AND agency_id IS NULL', [$link['owner_uid']])
            : $this->s->db()->one('SELECT latitude, longitude, accuracy, recorded_at FROM user_locations WHERE user_id = ? AND agency_id = ?', [$link['owner_uid'], $link['agency_id']]);
        $best = null;
        if ($l !== null) {
            $best = [(float)$l['latitude'], (float)$l['longitude'], $l['accuracy'] === null ? self::DEFAULT_ACCURACY : (int)round((float)$l['accuracy']),
                (int)LocationService::ms($l['recorded_at'])];
        }
        if ($link['pub_lat'] !== null) {
            $t = (int)LocationService::ms($link['pub_updated_at']);
            if ($best === null || $t > $best[3]) {
                $best = [(float)$link['pub_lat'], (float)$link['pub_lng'],
                    $link['pub_accuracy'] === null ? self::DEFAULT_ACCURACY : (int)round((float)$link['pub_accuracy']), $t];
            }
        }
        return $best;
    }

    /** Ziyaret (en iyi çaba). Aynı ziyaretçi en çok track_view_interval sn'de bir sayılır; IP/UA ham saklanmaz. */
    private function recordView(string $hash, string $ip, string $ua, int $now): void
    {
        try {
            $salt = hash_hmac('sha256', 'track-visitor-v1', $this->s->pepper());
            $key = substr(hash('sha256', $ip . '|' . $ua . '|' . gmdate('Y-m-d', $now) . '|' . $salt), 0, 24);
            $device = preg_match('/Mobi|Android|iPhone|iPad|iPod/i', $ua) === 1 ? 'mobil' : 'masaustu';
            $this->s->db()->exec(
                'INSERT INTO tracking_link_views (hash, visitor_key, device, count, first_at, last_at) VALUES (?, ?, ?, 1, ?, ?)
                 ON CONFLICT (hash, visitor_key) DO UPDATE SET count = tracking_link_views.count + 1, last_at = EXCLUDED.last_at
                 WHERE tracking_link_views.last_at <= ?',
                [$hash, $key, $device, Db::ts($now), Db::ts($now), Db::ts($now - (int)($this->s->cfg['track_view_interval'] ?? 1800))]
            );
        } catch (\Throwable $e) {
            error_log('Ziyaret kaydı yazılamadı: ' . $e->getMessage());
        }
    }

    private static function planEnded(): ApiException
    {
        return new ApiException(410, 'plan_ended', 'Bu bağlantının sahibi artık konum paylaşamıyor.');
    }
}
