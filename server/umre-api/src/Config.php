<?php
declare(strict_types=1);

namespace UmreApi;

final class Config
{
    /** En dar çalışan OAuth kapsamları (bkz. PLESK_KURULUM.md "Kapsamlar"). */
    public const DEFAULT_SCOPES = [
        'https://www.googleapis.com/auth/datastore',
        'https://www.googleapis.com/auth/identitytoolkit',
        // Aile Takibi: Realtime Database REST okuması (personal_locations, locations).
        'https://www.googleapis.com/auth/firebase.database',
        'https://www.googleapis.com/auth/userinfo.email',
    ];

    /**
     * @param array<string,mixed> $cfg private/config.php içeriği
     * @return array<string,mixed>
     */
    public static function withDefaults(array $cfg): array
    {
        return $cfg + [
            'project_id' => 'umrerehberim-cc99e',
            'service_account_file' => null, // null: <private>/service-account.json
            'root_email' => '10000000146@umrerehberim.app',
            // Doluysa kök hesap YALNIZ bu uid ile tanınır (e-posta eşleşmesi kullanılmaz).
            'root_uid' => null,
            // ZORUNLU: en az 32 baytlık rastgele değer (PLESK_KURULUM.md). Değişirse tüm PIN/şifreler geçersizleşir.
            'pepper' => null,
            'bcrypt_cost' => 11,
            // (Kullanıcı, IP/64) başına: pencere içinde en fazla bu kadar doğrulama, sonra kilit.
            'max_failed' => 5,
            'lock_seconds' => 900,
            // Kullanıcı ID başına (tüm IP'ler; bilinmeyen ID'ler dahil). Personele uygulanmaz.
            'account_limit' => 50,
            'account_window' => 3600,
            // IP (/64) başına giriş denemesi.
            'ip_limit' => 30,
            'ip_window' => 600,
            // Tüm sunucu için giriş denemesi.
            'global_limit' => 600,
            'global_window' => 60,
            // Çağıran (uid) başına yönetim işlemleri.
            'reset_limit' => 60,
            'reset_window' => 3600,
            'create_limit' => 200,
            'create_window' => 86400,
            'change_limit' => 5,
            'change_window' => 900,
            'migrate_limit' => 60,
            'migrate_window' => 3600,
            // Yönetim uçları için en eski kabul edilen oturum açma (auth_time) yaşı (sn).
            'admin_max_auth_age' => 43200,
            'migrate_max_auth_age' => 900,
            'migrate_enabled' => true,
            // Yalnız güvenilen vekil arkasında: istemci IP'sinin bulunduğu başlık ve
            // sağdan atlanacak vekil girdisi sayısı. Plesk'te null bırakın.
            'ip_header' => null,
            'trusted_proxies' => 0,
            // Firebase Web API anahtarı (herkese açık; yalnız bin/verify_legacy_closed.php kullanır).
            'api_key' => null,
            'oauth_scopes' => self::DEFAULT_SCOPES,
            // Aile Takibi (POST /v1/track). Tarayıcıdan çağrıya izin verilen web kökenleri
            // (ör. ['https://umrerehberim.app']); boşsa tarayıcı isteği reddedilir.
            'web_origins' => [],
            // Yönetim paneli kökenleri (CORS: /v1/admin/site/publish, /v1/admin/lead-file). Tam eşleşme.
            'panel_origins' => [],
            // Site formları (/v1/web/lead): IP (/64) başına pencere içinde en fazla bu kadar başvuru.
            'lead_limit' => 5,
            'lead_window' => 600,
            // Yeni başvuru bildirimi alacak e-posta (metin ya da liste); boş: bildirim yok.
            'bildirim_eposta' => '',
            // Rehber başvurusu belgelerinin klasörü (belge kökü DIŞINDA); null: <gizli klasör>/uploads.
            'uploads_dir' => null,
            // SMTP (bin/mail_gonder.php): host, port, secure (tls|ssl), user, pass, from, from_name.
            'smtp' => null,
            // Siteyi yeniden derletme (POST /v1/admin/site/publish): ['token' => ..., 'repo' => 'sahip/depo'].
            'github_dispatch' => null,
            // Kullanıcı başına yayın isteği (varsayılan dakikada 1).
            'publish_limit' => 1,
            'publish_window' => 60,
            // Realtime DB adresi; null: https://<project_id>-default-rtdb.firebaseio.com
            'rtdb_base' => null,
            // IP (/64) başına dakikada en fazla bu kadar sorgu.
            'track_limit' => 30,
            'track_window' => 60,
            // Bağlantı başına yanıt önbelleği (sn) ve aynı ziyaretçinin views güncelleme aralığı (sn).
            'track_cache_ttl' => 20,
            'track_view_interval' => 1800,
            // Hız sınırı klasöründe alt klasör (256 adet) başına en fazla dosya.
            'ratelimit_max_files' => 4000,
            // ---------------------------------------------------------------- PostgreSQL (P0)
            // 'firebase': bugünkü akış (Firebase custom token). 'pg': PostgreSQL + kendi JWT'miz
            // (API_SOZLESME.md). Geçiş bayrağı; eski kod yolu silinmedi.
            'auth_mode' => 'firebase',
            // PDO DSN, ör. 'pgsql:host=127.0.0.1;port=5432;dbname=umre;sslmode=prefer'. null: DB yok.
            'db_dsn' => null,
            'db_user' => null,
            'db_pass' => null,
            'db_statement_timeout_ms' => 10000,
            // Hız sınırı deposu: 'file' (private/ratelimit), 'pg' (rate_limit_hits), 'auto' (DB varsa pg).
            'ratelimit_store' => 'auto',
            // Erişim jetonu (ES256). jwt_keys: [kid => PEM ya da gizli klasöre göre dosya yolu].
            'jwt_keys' => [],
            'jwt_active_kid' => null,
            'access_ttl' => 900,
            // Yenileme jetonu kayan ömrü (sn): 60 gün.
            'refresh_ttl' => 5184000,
            'refresh_ip_limit' => 120,
            'refresh_ip_window' => 600,
            // Girişte 11 haneli TC kimlik no da Kullanıcı ID yerine kabul edilsin mi.
            'login_by_tc' => true,
            // Gizli bilgi özeti: 'argon2id' (PASSWORD_ARGON2ID varsa) ya da 'bcrypt'.
            'hash_algo' => 'argon2id',
            'argon_memory_kib' => 65536,
            'argon_time' => 3,
            // Google ile giriş: kabul edilen OAuth istemci kimlikleri (Android, iOS, Web). Boş: kapalı.
            'google_client_ids' => [],
            'google_certs_url' => GoogleCerts::OAUTH_URL,
            // Geçiş dönemi: pg modunda girişte ek olarak Firebase custom token (servis hesabı gerekir).
            'pg_bridge_firebase' => false,
            // Cron yoksa bakım isteklerin ~1/N'inde çalışır (0: kapalı); en sık min_gap sn'de bir.
            'maintenance_every' => 200,
            'maintenance_min_gap' => 600,
            // ---------------------------------------------------------------- P5 (konum, SOS, takip, telsiz)
            // Konum geçmişi saklama süresi (gün). 0: geçmiş tutulmaz (yalnız son konum).
            'location_history_days' => 7,
            // Kullanıcı başına iki konum gönderimi arası en az (sn). Toplu gönderimde en çok 20 nokta.
            'location_min_interval' => 10,
            // Aile Takibi /v1/track kaynağı: 'auto' (pg modunda PostgreSQL, değilse Firestore+RTDB), 'firebase' (eski yol).
            'track_source' => 'auto',
            // LiveKit (telsiz). Anahtar ve gizli değer YALNIZ private/config.php'de; boşsa /v1/telsiz/token 503 döner.
            'livekit_url' => null,
            'livekit_api_key' => null,
            'livekit_api_secret' => null,
            'livekit_ttl' => 21600,
            'emulator' => false,
            'firestore_base' => 'https://firestore.googleapis.com/v1',
            'identity_base' => 'https://identitytoolkit.googleapis.com',
            'certs_url' => GoogleCerts::URL,
        ];
    }
}
