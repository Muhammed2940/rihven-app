<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\Ts;

/**
 * Firestore → PostgreSQL eşlemesi (docs/POSTGRES_GECIS.md §6.1). Varsayılan: koleksiyon adı = tablo adı,
 * belge kimliği tablonun tek sütunlu birincil anahtarına, alan adları aynı adlı sütunlara gider
 * (eşleşmeyen alan raporda "atlanan alan" olarak sayılır). Özel dönüşümler [maps] içinde.
 *
 * Bilerek aktarılmayanlar: audit_logs (kimliği PG üretir; döküm dosyası arşiv olarak kalır),
 * auth_attempts, hatim_rate, site_sayac, system (geçici sayaç/kilit), roles (users'ta var).
 */
final class Plan
{
    public const COLLECTIONS = [
        'agencies', 'users', 'login_ids', 'auth_secrets', 'ilk_sifreler', 'deletion_requests',
        'trips', 'hotels', 'rooms', 'events', 'currencies', 'notifications', 'trip_managers',
        'agency_codes', 'agency_link_requests', 'acente_girisleri', 'acente_ucretleri', 'agency_messages', 'agency_secrets',
        'shops', 'coupons', 'shop_tokens', 'shop_transactions', 'coupon_redemptions', 'point_adjustments', 'shop_reviews',
        'settlements', 'risk_reviews', 'paketler', 'entitlements', 'purchases',
        'tracking_links', 'tracking_links/*/views', 'sos_alerts',
        'telsiz', 'telsiz/*/talk_requests',
        'hatim_groups', 'hatim_groups/*/parts', 'reports',
        'arkadas_kodlari', 'arkadasliklar', 'sohbetler', 'sohbetler/*/mesajlar',
        'mekke_prayer_times', 'medine_prayer_times', 'content', 'platform_settings',
        'cami_bilgileri', 'cami_bilgi_onerileri', 'site_icerik',
        'rehber_mekanlar', 'rehber_gorseller', 'rehber_ai_istekleri', 'rehber_notlari',
        'leads', 'leads/*/olaylar', 'email_outbox', 'muhasebe_hareketleri',
        'audit_logs',
    ];

    public const RTDB = ['locations'];

    /** Bilerek aktarılmayan dökümler (arşiv). */
    public const SKIP = ['audit_logs'];

    /** Koleksiyon → tablo (ad farklıysa). */
    public const TABLES = [
        'telsiz' => 'telsiz_broadcasts',
        'telsiz/*/talk_requests' => 'telsiz_talk_requests',
        'tracking_links/*/views' => 'tracking_link_views',
        'hatim_groups/*/parts' => 'hatim_parts',
        'sohbetler/*/mesajlar' => 'mesajlar',
        'leads/*/olaylar' => 'lead_olaylar',
        'content' => 'content_docs',
    ];

    /** Alt koleksiyonda üst belge kimliğinin gideceği sütun. */
    public const PARENT = [
        'telsiz/*/talk_requests' => 'broadcast_id',
        'tracking_links/*/views' => 'hash',
        'hatim_groups/*/parts' => 'group_id',
        'sohbetler/*/mesajlar' => 'sohbet_id',
        'leads/*/olaylar' => 'lead_id',
    ];

    /** Belge kimliğinin gideceği sütun (tablonun tek sütunlu PK'sinden farklıysa). */
    public const ID = [
        'tracking_links/*/views' => 'visitor_key',
    ];

    /**
     * Özel dönüşümler: fn(string $id, ?string $parent, array $d): list<array{0:string,1:array<string,mixed>}>
     * Dönen her öğe [tablo, satır]; tablo adı `patch:<tablo>` ise satır var olan kaydı günceller
     * (`_key` sütunları eşleşme, kalanlar SET).
     * @return array<string,callable>
     */
    public static function maps(): array
    {
        return [
            'users' => static function (string $id, ?string $p, array $d): array {
                $out = [['users', ['id' => $id] + $d]];
                $tok = $d['fcm_token'] ?? null;
                if (is_string($tok) && $tok !== '') {
                    $at = $d['updated_at'] ?? $d['created_at'] ?? null;
                    $out[] = ['push_devices', [
                        'id' => 'fcm_' . substr(hash('sha256', $tok), 0, 24), 'user_id' => $id, 'token' => $tok,
                        'provider' => 'fcm', 'platform' => (string)($d['platform'] ?? 'android'),
                        'created_at' => $at, 'last_seen_at' => $at,
                    ]];
                }
                return $out;
            },
            // Uygulama sabit tutarlı kuponu 'fixed' yazar; şema 'amount' bekler.
            'coupons' => static fn(string $id, ?string $p, array $d): array => [['coupons',
                ['id' => $id] + (($d['type'] ?? null) === 'fixed' ? ['type' => 'amount'] + $d : $d)]],
            'login_ids' => static fn(string $id, ?string $p, array $d): array => is_string($d['uid'] ?? null)
                ? [['patch:users', ['_key' => ['id' => $d['uid']], 'login_id' => $id]]] : [],
            'auth_secrets' => static fn(string $id, ?string $p, array $d): array => [['auth_secrets', ['user_id' => $id, 'algo' => 'bcrypt_hmac'] + $d]],
            'entitlements' => static function (string $id, ?string $p, array $d): array {
                $plan = [];
                foreach (['mekke_start', 'mekke_end', 'medine_start', 'medine_end', 'mekke_hotel', 'medine_hotel'] as $k) {
                    if (array_key_exists($k, $d)) {
                        $plan[$k] = $d[$k] instanceof Ts ? gmdate('Y-m-d', $d[$k]->t) : $d[$k];
                    }
                }
                return [['entitlements', ['user_id' => $id, 'plan' => $plan === [] ? null : $plan] + $d]];
            },
            'hatim_groups' => static function (string $id, ?string $p, array $d): array {
                $out = [['hatim_groups', ['id' => $id] + $d]];
                $holds = is_array($d['holds'] ?? null) ? $d['holds'] : [];
                foreach (is_array($d['members'] ?? null) ? $d['members'] : [] as $uid) {
                    if (is_string($uid) && $uid !== '') {
                        $out[] = ['hatim_members', ['group_id' => $id, 'user_id' => $uid, 'holds' => (int)($holds[$uid] ?? 0),
                            'joined_at' => $d['created_at'] ?? null]];
                    }
                }
                return $out;
            },
            'hatim_groups/*/parts' => static fn(string $id, ?string $p, array $d): array => [['hatim_parts',
                ['group_id' => $p, 'n' => $d['n'] ?? (ctype_digit($id) ? (int)$id : null), 'round' => $d['round'] ?? 1] + $d]],
            'sohbetler' => static function (string $id, ?string $p, array $d): array {
                $son = is_array($d['son_mesaj'] ?? null) ? $d['son_mesaj'] : [];
                $out = [['sohbetler', ['id' => $id, 'son_mesaj_metin' => (string)($son['metin'] ?? ''),
                    'son_mesaj_gonderen' => $son['gonderen'] ?? null] + $d]];
                $adlar = is_array($d['adlar'] ?? null) ? $d['adlar'] : [];
                $okundu = is_array($d['okundu'] ?? null) ? $d['okundu'] : [];
                foreach (is_array($d['uyeler'] ?? null) ? $d['uyeler'] : [] as $uid) {
                    if (is_string($uid) && $uid !== '') {
                        $out[] = ['sohbet_uyeleri', ['sohbet_id' => $id, 'user_id' => $uid, 'ad' => $adlar[$uid] ?? null,
                            'okundu_at' => $okundu[$uid] ?? null, 'katildi_at' => $d['olusturuldu'] ?? null]];
                    }
                }
                return $out;
            },
            'arkadasliklar' => static function (string $id, ?string $p, array $d): array {
                $u = array_values(array_filter(is_array($d['uyeler'] ?? null) ? $d['uyeler'] : [], 'is_string'));
                $ad = is_array($d['adlar'] ?? null) ? $d['adlar'] : [];
                return [['arkadasliklar', ['id' => $id, 'uye_a' => $u[0] ?? null, 'uye_b' => $u[1] ?? null,
                    'ad_a' => (string)($ad[$u[0] ?? ''] ?? ''), 'ad_b' => (string)($ad[$u[1] ?? ''] ?? '')] + $d]];
            },
            'telsiz' => static fn(string $id, ?string $p, array $d): array => [['telsiz_broadcasts', ['id' => $id, 'trip_id' => $d['trip_id'] ?? $id] + $d]],
            'mekke_prayer_times' => static fn(string $id, ?string $p, array $d): array => self::prayer('mekke', $id, $d),
            'medine_prayer_times' => static fn(string $id, ?string $p, array $d): array => self::prayer('medine', $id, $d),
            'content' => static fn(string $id, ?string $p, array $d): array => [['content_docs', ['path' => $id, 'data' => $d, 'updated_at' => $d['updated_at'] ?? null]]],
            'platform_settings' => static function (string $id, ?string $p, array $d): array {
                $at = $d['updated_at'] ?? null;
                unset($d['updated_at']);
                return [['platform_settings', ['id' => $id, 'data' => $d, 'updated_at' => $at]]];
            },
        ];
    }

    /** Yalnız elle düzeltilmiş günler aktarılır; diğerleri sunucuda hesaplanır. @param array<string,mixed> $d */
    private static function prayer(string $city, string $id, array $d): array
    {
        if (($d['manual'] ?? false) !== true) {
            return [];
        }
        $row = ['city' => $city, 'day' => $id, 'gun' => $d['day'] ?? null, 'hicri' => $d['hicri'] ?? null];
        foreach (['imsak', 'gunes', 'ogle', 'ikindi', 'aksam', 'yatsi'] as $k) {
            $row[$k] = $d[$k] ?? null;
        }
        return [['prayer_times', $row]];
    }

    /**
     * `firebase auth:export firebase_auth.json --format=json` → auth_identities (Google/Apple `sub`).
     * Kullanıcı bir şey yapmaz: ilk `/auth/google` çağrısında `sub` eşleşir (§6.2).
     * @param array<string,mixed> $json @return list<array{0:string,1:array<string,mixed>}>
     */
    public static function authExport(array $json): array
    {
        $out = [];
        foreach (is_array($json['users'] ?? null) ? $json['users'] : [] as $u) {
            $uid = is_array($u) ? ($u['localId'] ?? null) : null;
            if (!is_string($uid) || $uid === '') {
                continue;
            }
            foreach (is_array($u['providerUserInfo'] ?? null) ? $u['providerUserInfo'] : [] as $p) {
                $prov = match ($p['providerId'] ?? '') {
                    'google.com' => 'google',
                    'apple.com' => 'apple',
                    default => null,
                };
                $sub = $p['rawId'] ?? null;
                if ($prov === null || !is_string($sub) || $sub === '') {
                    continue;
                }
                $ms = (int)($u['createdAt'] ?? 0);
                $out[] = ['auth_identities', ['provider' => $prov, 'subject' => $sub, 'user_id' => $uid,
                    'email' => $p['email'] ?? ($u['email'] ?? null), 'email_verified' => ($u['emailVerified'] ?? false) === true,
                    'created_at' => $ms > 0 ? new Ts(intdiv($ms, 1000)) : null]];
            }
        }
        return $out;
    }

    /**
     * RTDB `locations/{agencyId}/{uid}` → user_locations. @param array<string,mixed> $tree
     * @return list<array{0:string,1:array<string,mixed>}>
     */
    public static function rtdbLocations(array $tree): array
    {
        $out = [];
        foreach ($tree as $ag => $users) {
            foreach (is_array($users) ? $users : [] as $uid => $v) {
                if (!is_array($v) || !is_numeric($v['latitude'] ?? null) || !is_numeric($v['longitude'] ?? null)) {
                    continue;
                }
                $ms = (int)($v['timestamp'] ?? 0);
                $at = $ms > 0 ? new Ts(intdiv($ms, 1000)) : null;
                $out[] = ['user_locations', ['user_id' => (string)$uid, 'agency_id' => (string)$ag, 'user_name' => $v['userName'] ?? null,
                    'latitude' => (float)$v['latitude'], 'longitude' => (float)$v['longitude'], 'accuracy' => $v['accuracy'] ?? null,
                    'recorded_at' => $at, 'received_at' => $at]];
            }
        }
        return $out;
    }
}
