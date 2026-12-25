<?php
declare(strict_types=1);

namespace UmreApi\Modules\Me;

use UmreApi\ApiException;
use UmreApi\Auth\AuthService;
use UmreApi\Auth\Ctx;
use UmreApi\Db;
use UmreApi\Http\Json;
use UmreApi\Request;
use UmreApi\Services;

/** GET/PATCH /v1/me ve GET /v1/me/bootstrap (sözleşme: API_SOZLESME.md §3). */
final class MeService
{
    /** Kullanıcının kendisine dönen alanlar (sıra sözleşmedeki gibi). */
    private const USER_FIELDS = [
        'id', 'login_id', 'user_type', 'account_kind', 'auth_provider', 'agency_id', 'shop_id', 'rehber_uid',
        'user_name', 'user_tc', 'user_tel', 'email', 'cinsiyet', 'dogum_tarihi', 'kvkk_version', 'kvkk_accepted_at',
        'location_consent', 'mekke_seferi_id', 'medine_seferi_id', 'mekke_otel_id', 'medine_otel_id',
        'mekke_oda_id', 'medine_oda_id', 'last_active_at', 'created_at',
    ];
    private const TS_FIELDS = ['kvkk_accepted_at', 'last_active_at', 'created_at'];

    public function __construct(private Services $s)
    {
    }

    /** @param array<string,mixed> $u users satırı @return array<string,mixed> */
    public static function userDto(array $u): array
    {
        $o = [];
        foreach (self::USER_FIELDS as $k) {
            $v = $u[$k] ?? null;
            $o[$k] = in_array($k, self::TS_FIELDS, true) ? Db::iso($v) : $v;
        }
        $o['dogum_tarihi'] = \UmreApi\Modules\Users\UserFields::formatBirth($u['dogum_tarihi'] ?? null);
        $o['location_consent'] = ($u['location_consent'] ?? false) === true;
        return $o;
    }

    /** @return array<string,mixed> */
    public function me(Ctx $c): array
    {
        $db = $this->s->db();
        $agency = null;
        if ($c->agency !== null) {
            $a = $db->one('SELECT id, name, is_active FROM agencies WHERE id = ?', [$c->agency]);
            $agency = $a === null ? null : ['id' => $a['id'], 'name' => $a['name'], 'is_active' => $a['is_active'] === true];
        }
        return [
            'user' => self::userDto($c->user),
            'role' => $c->role,
            'amr' => $c->amr,
            'is_root' => $c->isRoot,
            'agency' => $agency,
            'trip_manager_of' => $this->s->policy()->managedTrips($c),
            'entitlement' => $this->entitlement($c->uid),
        ];
    }

    /** @return array<string,mixed>|null */
    private function entitlement(string $uid): ?array
    {
        // Full planı (tarih/otel) dahil: Entitlements modülü (P7).
        if ($this->s->has('entitlements.service')) {
            return $this->s->get('entitlements.service')->ofUser($uid);
        }
        $e = $this->s->db()->one('SELECT paket, status, paid_until FROM entitlements WHERE user_id = ?', [$uid]);
        if ($e === null) {
            return null;
        }
        $until = Db::epoch($e['paid_until']) ?? 0;
        return [
            'paket' => $e['paket'],
            'status' => $e['status'],
            'paid_until' => Db::iso($e['paid_until']),
            'active' => $e['status'] === 'active' && $until > $this->s->clock->now(),
        ];
    }

    /** PATCH /v1/me @return array<string,mixed> */
    public function patch(Ctx $c, Request $req): array
    {
        $b = Json::body($req);
        Json::only($b, ['location_consent', 'touch', 'user_name']);
        if ($b === []) {
            throw new ApiException(400, 'invalid_request', 'Değiştirilecek alan yok.');
        }
        $set = [];
        $p = [];
        if (array_key_exists('location_consent', $b)) {
            if (!is_bool($b['location_consent'])) {
                throw new ApiException(400, 'invalid_request', 'location_consent true/false olmalı.');
            }
            $set[] = 'location_consent = ?';
            $p[] = $b['location_consent'];
        }
        if (array_key_exists('touch', $b)) {
            if ($b['touch'] !== true) {
                throw new ApiException(400, 'invalid_request', 'touch yalnız true olabilir.');
            }
            $set[] = 'last_active_at = ?';
            $p[] = Db::ts($this->s->clock->now());
        }
        if (array_key_exists('user_name', $b)) {
            if ($c->kind !== 'bireysel') {
                throw new ApiException(403, 'forbidden', 'Adınızı acenteniz değiştirebilir.');
            }
            if (!is_string($b['user_name']) || trim($b['user_name']) === '' || mb_strlen($b['user_name']) > 80) {
                throw new ApiException(400, 'invalid_request', 'Ad 1-80 karakter olmalı.');
            }
            $set[] = 'user_name = ?';
            $p[] = AuthService::cleanName($b['user_name']);
        }
        $p[] = $c->uid;
        $row = $this->s->db()->one('UPDATE users SET ' . implode(', ', $set) . ' WHERE id = ? RETURNING *', $p);
        $fresh = Ctx::fromUser((array)$row, $c->amr, $c->isRoot, $c->authTime, $c->sid);
        return $this->me($fresh);
    }

    /** GET /v1/me/bootstrap @return array<string,mixed> */
    public function bootstrap(Ctx $c): array
    {
        $db = $this->s->db();
        $u = $c->user;
        $out = ['me' => $this->me($c)];
        foreach (['mekke', 'medine'] as $city) {
            $trip = $hotel = $room = null;
            if ($c->agency !== null) {
                $t = $u[$city . '_seferi_id'] ?? null;
                $h = $u[$city . '_otel_id'] ?? null;
                $r = $u[$city . '_oda_id'] ?? null;
                if (is_string($t)) {
                    $trip = $db->one('SELECT id, agency_id, name, location, start_date, end_date, note FROM trips WHERE id = ? AND agency_id = ?', [$t, $c->agency]);
                }
                if (is_string($h)) {
                    $hotel = $db->one('SELECT id, trip_id, name, address, city, phone, lat, lng FROM hotels WHERE id = ? AND agency_id = ?', [$h, $c->agency]);
                }
                if (is_string($r)) {
                    $room = $db->one('SELECT id, hotel_id, room_number, capacity, gender, note FROM rooms WHERE id = ? AND agency_id = ?', [$r, $c->agency]);
                }
            }
            if ($trip !== null) {
                $trip['start_date'] = Db::iso($trip['start_date']);
                $trip['end_date'] = Db::iso($trip['end_date']);
            }
            if ($hotel !== null) {
                $hotel['lat'] = $hotel['lat'] === null ? null : (float)$hotel['lat'];
                $hotel['lng'] = $hotel['lng'] === null ? null : (float)$hotel['lng'];
            }
            $out[$city] = ['trip' => $trip, 'hotel' => $hotel, 'room' => $room];
        }

        $today = (new \DateTimeImmutable('@' . $this->s->clock->now()))->setTimezone(new \DateTimeZone('Asia/Riyadh'))->format('Y-m-d');
        $pt = ['mekke' => null, 'medine' => null];
        foreach ($db->all('SELECT city, day::text AS day, gun, hicri, imsak, gunes, ogle, ikindi, aksam, yatsi FROM prayer_times WHERE day = ?', [$today]) as $row) {
            $city = $row['city'];
            unset($row['city']);
            $pt[$city] = $row;
        }
        $out['prayer_times'] = $pt;

        $out['currencies'] = [];
        $out['notifications'] = [];
        if ($c->agency !== null) {
            foreach ($db->all('SELECT id, name, value, emoji, updated_at FROM currencies WHERE agency_id = ? ORDER BY name', [$c->agency]) as $row) {
                $row['value'] = (float)$row['value'];
                $row['updated_at'] = Db::iso($row['updated_at']);
                $out['currencies'][] = $row;
            }
            if ($c->isAdmin()) {
                $rows = $db->all('SELECT id, title, message, trip_id, created_at FROM notifications WHERE agency_id = ? ORDER BY created_at DESC, id DESC LIMIT 20', [$c->agency]);
            } else {
                $trips = $c->role === 'rehber'
                    ? $this->s->policy()->managedTrips($c)
                    : array_values(array_filter([$u['mekke_seferi_id'] ?? null, $u['medine_seferi_id'] ?? null], 'is_string'));
                $rows = $db->all(
                    'SELECT id, title, message, trip_id, created_at FROM notifications
                     WHERE agency_id = ? AND (trip_id IS NULL OR trip_id = ANY(?::text[]))
                       AND (target_user_id IS NULL OR target_user_id = ?)
                     ORDER BY created_at DESC, id DESC LIMIT 20',
                    [$c->agency, self::textArray($trips), $c->uid]
                );
            }
            foreach ($rows as $row) {
                $row['created_at'] = Db::iso($row['created_at']);
                $out['notifications'][] = $row;
            }
        }
        $app = $db->value("SELECT data::text FROM platform_settings WHERE id = 'app'");
        $app = is_string($app) ? json_decode($app, true) : null;
        $out['settings_app'] = is_array($app) && $app !== [] ? $app : new \stdClass();
        $out['server_time'] = gmdate('Y-m-d\TH:i:s\Z', $this->s->clock->now());
        return $out;
    }

    /** Kimlik listesi -> PostgreSQL dizi sabiti ('{"a","b"}'); kimlikler yalnız [A-Za-z0-9_.-]. @param list<string> $ids */
    public static function textArray(array $ids): string
    {
        $ids = array_values(array_filter($ids, static fn($s) => is_string($s) && preg_match('/^[A-Za-z0-9_.-]{1,128}$/D', $s) === 1));
        return '{' . implode(',', array_map(static fn($s) => '"' . $s . '"', $ids)) . '}';
    }
}
