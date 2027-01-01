<?php
declare(strict_types=1);

namespace UmreApi\Migration;

use UmreApi\Auth\PgAccounts;
use UmreApi\Ts;

/**
 * Firestore → PostgreSQL eşlemesi (docs/POSTGRES_GECIS.md §6.1). Varsayılan: koleksiyon adı = tablo adı,
 * belge kimliği tablonun tek sütunlu birincil anahtarına, alan adları aynı adlı sütunlara gider
 * (eşleşmeyen alan raporda "atlanan alan" olarak sayılır). Özel dönüşümler [maps] içinde.
 *
 * Bilerek aktarılmayanlar: [IGNORED]. Kapsam denetimi: bin/fs_kapsam.php, tablo: docs/gecis/VERI_KAPSAM.md.
 */
final class Plan
{
    public const COLLECTIONS = [
        'agencies', 'users', 'users/*/konaklama', 'genel_bildirimler', 'login_ids', 'auth_secrets', 'ilk_sifreler', 'deletion_requests',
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

    public const RTDB = [
        'locations', 'personal_locations', 'guide_assignments', 'tracking_public',
        'friend_invites', 'friend_codes', 'friend_requests', 'friend_links', 'friend_keys', 'friend_fixes', 'friend_msgs',
        'sos_relay', 'sos_pubs', 'chat_pubs',
    ];

    /** Bilerek aktarılmayan Firestore koleksiyonları ve gerekçeleri (geçici sayaç/kilit, türetilebilir). */
    public const IGNORED = [
        'auth_attempts' => 'giriş kilidi sayacı; yeni sistemde sıfırdan başlar',
        'hatim_rate' => 'hız sınırı sayacı',
        'site_sayac' => 'site formu hız sayacı',
        'system' => 'geçici kilit ve sayaçlar',
        'roles' => 'users.user_type/agency_id ile aynı bilgi',
    ];

    /**
     * Sütunu olmayan ama verisi başka yere taşınan alanlar (tablo → alanlar); "atlanan alan" sayılmaz.
     * Ayrıca boş (null) alanlar ve `demo_seed` işareti sayılmaz.
     */
    public const CONSUMED = [
        'users' => ['fcm_token'], // → push_devices
        'entitlements' => ['mekke_start', 'mekke_end', 'medine_start', 'medine_end', 'mekke_hotel', 'medine_hotel'], // → plan
        'sohbetler' => ['son_mesaj', 'okundu', 'adlar', 'uyeler'], // → sütunlar ve sohbet_uyeleri
        'hatim_groups' => ['members', 'holds'], // → hatim_members
        'arkadasliklar' => ['uyeler', 'adlar'], // → uye_a/b, ad_a/b
        'rehber_gorseller' => ['updated_by_ad'], // ad, updated_by üzerinden bulunur
        'paketler' => ['updated_by_ad'], // ad, updated_by üzerinden bulunur
        'coupons' => ['code'], // = id
        'agency_link_requests' => ['uid'], // = birincil anahtar
        'shop_transactions' => ['token_id'], // = id
        'ilk_sifreler' => ['sifre'], // → sifre_enc (şifreli)
    ];

    /** base64 görsel → `files` satırı (`_bytes` içe aktarırken diske yazılır). @return array{0:string,1:array<string,mixed>}|null */
    private static function file(mixed $b64, string $kind, mixed $at): ?array
    {
        if (!is_string($b64) || $b64 === '') {
            return null;
        }
        $bytes = base64_decode((string)preg_replace('/^data:[^,]*,/', '', $b64), true);
        $info = $bytes === false || $bytes === '' ? false : @getimagesizefromstring($bytes);
        $ext = $info === false ? null : (['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'][$info['mime']] ?? null);
        if ($ext === null) {
            return null;
        }
        $sha = hash('sha256', $bytes);
        $id = 'mig_' . substr($sha, 0, 24) . '_' . $kind;
        return ['files', ['id' => $id, 'kind' => $kind, 'mime' => $info['mime'], 'size_bytes' => strlen($bytes), 'sha256' => $sha,
            'storage_path' => "disk:tasima/$id.$ext", 'width' => $info[0], 'height' => $info[1], 'created_at' => $at, '_bytes' => $bytes]];
    }

    public static function durum(string $pattern): string
    {
        if (in_array($pattern, self::SKIP, true)) {
            return 'arşiv (içe aktarılmaz)';
        }
        if (in_array($pattern, self::COLLECTIONS, true)) {
            return 'eşlendi';
        }
        return isset(self::IGNORED[$pattern]) ? 'gereksiz: ' . self::IGNORED[$pattern] : 'EŞLEME YOK';
    }

    public static function rtdbDurum(string $root): string
    {
        if (in_array($root, self::RTDB, true)) {
            return 'eşlendi';
        }
        return isset(self::IGNORED[$root]) ? 'gereksiz: ' . self::IGNORED[$root] : 'EŞLEME YOK';
    }

    /** Dökümü alınıp içe aktarılmayan koleksiyonlar (şu an yok). */
    public const SKIP = [];

    /** Koleksiyon → tablo (ad farklıysa). */
    public const TABLES = [
        'telsiz' => 'telsiz_broadcasts',
        'telsiz/*/talk_requests' => 'telsiz_talk_requests',
        'tracking_links/*/views' => 'tracking_link_views',
        'hatim_groups/*/parts' => 'hatim_parts',
        'users/*/konaklama' => 'konaklama',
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
            'users/*/konaklama' => static function (string $id, ?string $p, array $d): array {
                $at = $d['updated_at'] ?? null;
                unset($d['updated_at']);
                return $d === [] ? [] : [['konaklama', ['user_id' => $p, 'veri' => $d, 'updated_at' => $at]]];
            },
            'agencies' => static function (string $id, ?string $p, array $d): array {
                $f = self::file($d['logo_base64'] ?? null, 'agency_logo', $d['created_at'] ?? null);
                if ($f !== null) { // çevrilemeyen görsel "atlanan alan" olarak görünsün diye yalnız burada silinir
                    unset($d['logo_base64']);
                    $d['logo_file_id'] = $f[1]['id'];
                }
                return [...($f === null ? [] : [$f]), ['agencies', ['id' => $id] + $d]];
            },
            'acente_girisleri' => static function (string $id, ?string $p, array $d): array {
                $f = self::file($d['logo_base64'] ?? null, 'agency_logo', $d['updated_at'] ?? null);
                if ($f !== null) {
                    unset($d['logo_base64']);
                }
                return [...($f === null ? [] : [$f]), ['acente_girisleri', ['slug' => $id, 'logo_file_id' => $f[1]['id'] ?? null] + $d]];
            },
            'rehber_gorseller' => static function (string $id, ?string $p, array $d): array {
                $f = self::file($d['veri'] ?? null, 'rehber_gorsel', $d['updated_at'] ?? null);
                if ($f !== null) {
                    unset($d['veri']);
                }
                return [...($f === null ? [] : [$f]), ['rehber_gorseller', ['id' => $id, 'file_id' => $f[1]['id'] ?? null] + $d]];
            },
            // Bekleyen e-posta taşınınca bin/mail_gonder.php onu GERÇEK alıcıya (yeniden) gönderirdi: arşive alınır.
            // `gonderildi` denmez (gitmedi); `hata` kuyruğa girmez, personel isterse panelden yeniden dener.
            'email_outbox' => static fn(string $id, ?string $p, array $d): array => [['email_outbox', ['id' => $id]
                + (in_array($d['durum'] ?? 'bekliyor', ['bekliyor', 'gonderiliyor'], true)
                    ? ['durum' => 'hata', 'hata' => 'Taşıma: kesmede bekliyordu, otomatik gönderilmedi.'] : [])
                + $d]],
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
     * `firebase_auth.json` (bin/fs_export.php ya da `firebase auth:export --format=json`):
     * - Google/Apple `sub` → auth_identities. Kullanıcı bir şey yapmaz; ilk girişte eşleşir (§6.2).
     * - Şifre özeti (Firebase scrypt) → auth_secrets `algo='firebase_scrypt'`: herkes mevcut şifresiyle
     *   girer, ilk başarılı girişte yeni algoritmayla yeniden özetlenir. Firestore'dan gelen
     *   auth_secrets varsa ona dokunulmaz (`yoksa:`). TC=şifre hesapları (`<tc>@`) taşınmaz, yeni PIN
     *   alır; tek istisna kök hesap ($rootUid): şifresi korunur.
     * @param array<string,mixed> $json @param array<string,string> $userTypes dökümdeki users.id → user_type
     * @return list<array{0:string,1:array<string,mixed>}>
     */
    public static function authExport(array $json, array $userTypes = [], string $rootUid = ''): array
    {
        $out = [];
        foreach (is_array($json['users'] ?? null) ? $json['users'] : [] as $u) {
            $uid = is_array($u) ? ($u['localId'] ?? null) : null;
            if (!is_string($uid) || $uid === '') {
                continue;
            }
            $ms = (int)($u['createdAt'] ?? 0);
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
                $out[] = ['auth_identities', ['provider' => $prov, 'subject' => $sub, 'user_id' => $uid,
                    'email' => $p['email'] ?? ($u['email'] ?? null), 'email_verified' => ($u['emailVerified'] ?? false) === true,
                    'created_at' => $ms > 0 ? new Ts(intdiv($ms, 1000)) : null]];
            }
            $hash = (string)($u['passwordHash'] ?? '');
            $salt = (string)($u['salt'] ?? '');
            $tc = preg_match('/^\d{11}@/', (string)($u['email'] ?? '')) === 1;
            if ($hash === '' || $salt === '' || base64_decode($hash) === 'REDACTED' || !isset($userTypes[$uid]) || ($tc && $uid !== $rootUid)) {
                continue;
            }
            $out[] = ['yoksa:auth_secrets', ['user_id' => $uid, 'kind' => PgAccounts::kindFor($userTypes[$uid]),
                'algo' => 'firebase_scrypt', 'hash' => $hash, 'legacy_salt' => $salt]];
        }
        return $out;
    }

    /** RTDB kök yolu (database.rules.json) → satırlar. @param array<string,mixed> $tree @return list<array{0:string,1:array<string,mixed>}> */
    public static function rtdb(string $root, array $tree): array
    {
        $out = [];
        // İki düzeyli ağaçlar: $a/$b → satır.
        $iki = static function (callable $fn) use ($tree, &$out): void {
            foreach ($tree as $a => $alt) {
                foreach (is_array($alt) ? $alt : [] as $b => $v) {
                    $fn((string)$a, (string)$b, $v);
                }
            }
        };
        switch ($root) {
            case 'locations':
                $iki(static function (string $ag, string $uid, $v) use (&$out): void {
                    self::location($out, $uid, $ag, $v);
                });
                break;
            case 'personal_locations':
                foreach ($tree as $uid => $v) {
                    self::location($out, (string)$uid, null, $v);
                }
                break;
            case 'guide_assignments':
                $iki(static function (string $rehber, string $haci, $v) use (&$out): void {
                    if ($v === true) {
                        $out[] = ['guide_assignments', ['rehber_id' => $rehber, 'haci_id' => $haci]];
                    }
                });
                break;
            case 'tracking_public':
                // Bağlantı belgesine (tracking_links) yaklaşık/son konum eklenir; bağlantısı silinmiş kayıt düşer.
                foreach ($tree as $hash => $v) {
                    if (!is_array($v)) {
                        continue;
                    }
                    $konum = is_numeric($v['lat'] ?? null) && is_numeric($v['lng'] ?? null);
                    $out[] = ['patch:tracking_links', ['_key' => ['hash' => (string)$hash], 'pub_name' => $v['name'] ?? null,
                        'pub_lat' => $konum ? $v['lat'] : null, 'pub_lng' => $konum ? $v['lng'] : null,
                        'pub_accuracy' => $konum ? ($v['accuracy'] ?? null) : null, 'pub_updated_at' => $v['updated_at'] ?? null]];
                }
                break;
            case 'friend_invites':
                $iki(static function (string $owner, string $inv, $v) use (&$out): void {
                    if (!is_array($v)) {
                        return;
                    }
                    $bas = (int)($v['created_at'] ?? 0);
                    // Cihaz saati kaymışsa süre 1 günü aşabilir; şema sınırına çekilir.
                    $son = min((int)($v['expires_at'] ?? 0), $bas + 86400000);
                    $out[] = ['friend_invites', ['owner_uid' => $owner, 'invite_id' => $inv, 'secret' => $v['secret'] ?? null,
                        'used_by' => $v['used_by'] ?? null, 'created_at' => $bas, 'expires_at' => $son]];
                });
                break;
            case 'friend_codes':
                foreach ($tree as $code => $v) {
                    if (is_array($v)) {
                        $out[] = ['friend_codes', ['code' => (string)$code, 'owner_uid' => $v['owner'] ?? null,
                            'invite_id' => $v['invite'] ?? null, 'name' => $v['name'] ?? '', 'pub' => $v['pub'] ?? null,
                            'secret' => $v['secret'] ?? null, 'expires_at' => $v['expires_at'] ?? null]];
                    }
                }
                break;
            case 'friend_requests':
                $iki(static function (string $owner, string $req, $v) use (&$out): void {
                    if (is_array($v)) {
                        $out[] = ['friend_requests', ['owner_uid' => $owner, 'requester_uid' => $req, 'invite_id' => $v['invite'] ?? null,
                            'name' => $v['name'] ?? null, 'pub' => $v['pub'] ?? null, 'created_at' => $v['created_at'] ?? null]];
                    }
                });
                break;
            case 'friend_links':
                $iki(static function (string $owner, string $friend, $v) use (&$out): void {
                    if ($v === true) {
                        $out[] = ['friend_links', ['owner_uid' => $owner, 'friend_uid' => $friend]];
                    }
                });
                break;
            case 'friend_keys':
                $iki(static function (string $to, string $from, $v) use (&$out): void {
                    if (is_array($v)) {
                        $out[] = ['friend_keys', ['recipient_uid' => $to, 'sender_uid' => $from, 'p' => $v['p'] ?? null,
                            'updated_at' => $v['updated_at'] ?? null]];
                    }
                });
                break;
            case 'friend_fixes':
                foreach ($tree as $uid => $v) {
                    if (is_array($v)) {
                        $out[] = ['friend_fixes', ['user_id' => (string)$uid, 'p' => $v['p'] ?? null, 't' => $v['t'] ?? null]];
                    }
                }
                break;
            case 'friend_msgs':
                $iki(static function (string $to, string $id, $v) use (&$out): void {
                    if (is_array($v)) {
                        $out[] = ['friend_msgs', ['recipient_uid' => $to, 'msg_id' => $id, 'from_uid' => $v['from'] ?? null,
                            'p' => $v['p'] ?? null, 'u' => $v['u'] ?? null, 't' => $v['t'] ?? null]];
                    }
                });
                break;
            case 'sos_relay':
                $iki(static function (string $tag, string $pid, $v) use (&$out): void {
                    if (is_array($v)) {
                        $out[] = ['sos_relay', ['tag' => $tag, 'pid' => $pid, 'p' => $v['p'] ?? null, 'at' => $v['at'] ?? null,
                            'by_uid' => $v['by'] ?? null]];
                    }
                });
                break;
            case 'sos_pubs':
            case 'chat_pubs':
                foreach ($tree as $uid => $v) {
                    if (is_string($v)) {
                        $out[] = [$root, ['user_id' => (string)$uid, 'pub' => $v]];
                    }
                }
                break;
        }
        return $out;
    }

    /** @param list<array{0:string,1:array<string,mixed>}> $out @param mixed $v */
    private static function location(array &$out, string $uid, ?string $agency, $v): void
    {
        if (!is_array($v) || !is_numeric($v['latitude'] ?? null) || !is_numeric($v['longitude'] ?? null)) {
            return;
        }
        $ms = (int)($v['timestamp'] ?? 0);
        $at = $ms > 0 ? new Ts(intdiv($ms, 1000)) : null;
        $out[] = ['user_locations', ['user_id' => $uid, 'agency_id' => $agency, 'user_name' => $v['userName'] ?? null,
            'latitude' => (float)$v['latitude'], 'longitude' => (float)$v['longitude'], 'accuracy' => $v['accuracy'] ?? null,
            'recorded_at' => $at, 'received_at' => $at]];
    }
}
