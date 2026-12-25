<?php
// Bu dosyayı "config.php" adıyla gizli klasöre kopyalayıp doldurun. config.php git'e GİRMEZ.
// service-account.json dosyasını da aynı klasöre yükleyin. Önerilen gizli klasör, alt alan
// adının klasörü DIŞINDA: /var/www/vhosts/<alanadi>/umre-private (PLESK_KURULUM.md, adım 7).
// Dosya izinleri: config.php ve service-account.json için 600, klasör için 700.
return [
    // Firebase proje kimliği.
    'project_id' => 'umrerehberim-cc99e',

    // ZORUNLU. En az 32 baytlık rastgele "biber" (PLESK_KURULUM.md, adım 8'de nasıl üretileceği var).
    // Tüm PIN/şifre özetleri buna bağlıdır: DEĞİŞTİRİRSENİZ ya da KAYBEDERSENİZ herkese yeni PIN/şifre
    // vermeniz gerekir. Kopyasını çevrimdışı güvenli bir yerde saklayın.
    'pepper' => 'BURAYA-EN-AZ-32-BAYTLIK-RASTGELE-DEGER',

    // Boş bırakırsanız gizli klasördeki service-account.json kullanılır.
    // 'service_account_file' => __DIR__ . '/service-account.json',

    // Kök süper admin e-postası (firestore.rules ile aynı olmalı).
    'root_email' => '10000000146@umrerehberim.app',
    // Kök hesabın Auth uid'si (Firebase konsolu > Authentication > Kullanıcılar). Doluysa kök
    // YALNIZ bu uid ile tanınır; boşsa e-posta + şifreli giriş eşleşmesine geri düşülür.
    'root_uid' => null,

    // bcrypt maliyeti (11 önerilir; paylaşımlı sunucu çok yavaşsa 10).
    'bcrypt_cost' => 11,

    // (Kullanıcı, IP ağı) başına: bu kadar hatalı denemede bu kadar saniye kilit.
    'max_failed' => 5,
    'lock_seconds' => 900,

    // IP (/64) başına: pencere (sn) içinde en fazla bu kadar giriş denemesi.
    'ip_limit' => 30,
    'ip_window' => 600,

    // Ters vekil başlığı: Plesk'te null BIRAKIN (Apache gerçek IP'yi zaten REMOTE_ADDR'a koyar).
    // Yalnız kendi kurduğunuz, başlığı kendisi ekleyen bir vekil varsa doldurun; o zaman listenin
    // en sağından 'trusted_proxies' kadar girdi atlanır. Yanlış ayar IP sınırını işe yaramaz kılar.
    'ip_header' => null,
    'trusted_proxies' => 0,

    // Firebase Web API anahtarı (google-services.json > api_key > current_key). Gizli değildir;
    // yalnız bin/verify_legacy_closed.php kullanır.
    'api_key' => null,

    // OAuth kapsamları. Varsayılan en dar küme: datastore + identitytoolkit + (Aile Takibi için Realtime DB
    // okuması) firebase.database + userinfo.email. Bu satırı açarsanız ikisini de listeye KOYUN. Yönetici işlemleri
    // "ACCESS_TOKEN_SCOPE_INSUFFICIENT" ile 502 verirse önce firebase kapsamını ekleyin:
    // 'oauth_scopes' => [
    //     'https://www.googleapis.com/auth/datastore',
    //     'https://www.googleapis.com/auth/identitytoolkit',
    //     'https://www.googleapis.com/auth/firebase',
    // ],

    // Aile Takibi (POST /v1/track): tarayıcıdan (web sayfası) çağrıya izin verilen kökenler. TAM eşleşir
    // (şema + alan adı, sonda eğik çizgi yok). Boşsa /v1/track da yalnız tarayıcısız istemcilere açıktır.
    'web_origins' => [
        // 'https://umrerehberim.app',
    ],
    // Realtime DB adresi. null: https://<project_id>-default-rtdb.firebaseio.com
    // 'rtdb_base' => 'https://umrerehberim-cc99e-default-rtdb.firebaseio.com',
    // IP (/64) başına dakikada en fazla bu kadar sorgu (varsayılan 30).
    // 'track_limit' => 30, 'track_window' => 60,

    // ---- Web sitesi formları ve yönetim paneli (PLESK_KURULUM.md "Web formları ve yönetim paneli") ----
    // Yönetim panelinin kökeni (CORS: /v1/admin/site/publish, /v1/admin/lead-file). Tam eşleşme.
    // Site formları (/v1/web/lead, /v1/web/deletion-request) için yukarıdaki 'web_origins' kullanılır.
    'panel_origins' => [
        // 'https://www.ALAN',
    ],
    // Yeni başvuru bildirimi gidecek adres (metin ya da liste). Boş: bildirim yok.
    'bildirim_eposta' => '',
    // Rehber başvurusu belgelerinin klasörü. Belge kökünün DIŞINDA olmalı. null: <gizli klasör>/uploads.
    // 'uploads_dir' => '/var/www/vhosts/<alanadi>/umre-uploads',
    // Başvuru hız sınırı: IP (/64) başına pencere (sn) içinde en fazla bu kadar başvuru.
    // 'lead_limit' => 5, 'lead_window' => 600,
    // SMTP (bin/mail_gonder.php). secure: 'tls' (STARTTLS, 587) ya da 'ssl' (465). Gerçek değerleri yalnız sunucuya yazın.
    'smtp' => null,
    // 'smtp' => ['host' => 'smtp.ORNEK.com', 'port' => 587, 'secure' => 'tls', 'user' => '...', 'pass' => '...',
    //            'from' => 'bilgi@ALAN', 'from_name' => 'Umre Rehberim'],
    // Siteyi yeniden derletme (GitHub repository_dispatch). Yalnız web deposu için ince taneli PAT.
    'github_dispatch' => null,
    // 'github_dispatch' => ['token' => '<SUNUCUDA DOLDURUN>', 'repo' => 'sahip/web-deposu'],
    // 'publish_limit' => 1, 'publish_window' => 60,   // kullanıcı başına dakikada 1

    // Taşıma uç noktası (bir kez kullanılır). Taşıma bitince kendiliğinden kapanır.
    'migrate_enabled' => true,

    // ---- PostgreSQL ve yeni kimlik (docs/POSTGRES_GECIS.md, API_SOZLESME.md) ----
    // 'firebase' (bugünkü, varsayılan) ya da 'pg'. pg: /v1/auth/* ve /v1/me* PostgreSQL + kendi JWT'miz;
    // servis hesabı gerekmez (varsa Firestore'a bağlı eski uçlar da çalışır).
    'auth_mode' => 'firebase',
    // PDO DSN. Yerel: 'pgsql:host=127.0.0.1;port=5433;dbname=umre_dev' (bin/yerel.ps1).
    // Uzak sunucuda TLS: ';sslmode=require'. Şema: php bin/migrate.php
    'db_dsn' => null,
    'db_user' => null,
    'db_pass' => null,
    // 'db_statement_timeout_ms' => 10000,
    // Hız sınırı deposu: 'auto' (DB varsa PostgreSQL), 'pg' ya da 'file'.
    // 'ratelimit_store' => 'auto',
    // Erişim jetonu imza anahtarı (ES256): php bin/jwt_keygen.php çıktısını buraya yazın.
    'jwt_keys' => [
        // 'k20261225' => 'jwt/k20261225.pem',
    ],
    'jwt_active_kid' => null,
    // 'access_ttl' => 900,          // erişim jetonu 15 dk
    // 'refresh_ttl' => 5184000,     // yenileme jetonu 60 gün (kayan)
    // Kök süper admin pg modunda YALNIZ root_uid ile tanınır (yukarıdaki root_uid'yi doldurun;
    // bin/seed.php demo kökü için '1000146' kimlikli kullanıcının uid'sini yazar).
    // Girişte 11 haneli TC de Kullanıcı ID yerine kabul edilsin mi:
    // 'login_by_tc' => true,
    // Yeni PIN/şifre özeti: 'argon2id' (64 MB, t=3) ya da 'bcrypt'. Eski bcrypt özetleri girişte yükseltilir.
    // 'hash_algo' => 'argon2id', 'argon_memory_kib' => 65536, 'argon_time' => 3,
    // Google ile giriş (bireysel): kabul edilen OAuth istemci kimlikleri (Android, iOS, Web). Boş: kapalı.
    'google_client_ids' => [
        // '1234567890-xxxx.apps.googleusercontent.com',
    ],
    // Geçiş dönemi: pg modunda girişte ayrıca Firebase custom token dönsün (servis hesabı gerekir).
    'pg_bridge_firebase' => false,
    // Cron yoksa bakım (süresi dolan kayıtların silinmesi) isteklerin ~1/N'inde çalışır; 0: kapalı.
    // Plesk'te zamanlanmış görev kurulabiliyorsa bin/cleanup.php saatte bir önerilir.
    // 'maintenance_every' => 200, 'maintenance_min_gap' => 600,
    // İlk şifrelerin (ilk_sifreler, 30 gün) AES-256-GCM anahtarı: base64(32 bayt), ör.
    // php -r "echo base64_encode(random_bytes(32));". Boşsa biberden türetilir (biber değişirse eskiler okunamaz).
    // 'data_key' => '',

    // ---- P5: konum, Aile Takibi, telsiz ----------------------------------------
    // Konum geçmişi saklama (gün; 0: geçmiş yok) ve kullanıcı başına gönderim aralığı (sn).
    // 'location_history_days' => 7, 'location_min_interval' => 10,
    // /v1/track kaynağı: 'auto' (pg modunda PostgreSQL) ya da 'firebase' (eski Firestore + RTDB yolu).
    // 'track_source' => 'auto',
    // LiveKit (POST /v1/telsiz/token). LiveKit Cloud → Settings → Keys. Gerçek değerleri YALNIZ sunucudaki
    // private/config.php'ye yazın; bu örnek dosyada boş kalır. Boşsa uç 503 not_configured döner.
    'livekit_url' => '',          // ör. wss://<proje>.livekit.cloud
    'livekit_api_key' => '',
    'livekit_api_secret' => '',
    // 'livekit_ttl' => 21600,     // oda jetonu ömrü (sn), 6 saat

    // Mağaza satın alma doğrulaması (POST /v1/purchases/verify; eski Worker /purchase). Boşsa uç 503.
    // 'store' => [
    //     'android_package' => 'com.hekzapot.umrerehberim',
    //     'play_service_account_file' => __DIR__ . '/play-service-account.json', // Play Console > API erişimi
    //     'ios_bundle_id' => 'com.hekzapot.umrerehberim',
    //     'asc_issuer_id' => '', 'asc_key_id' => '', 'asc_private_key_file' => __DIR__ . '/AuthKey.p8',
    // ],

    // Push (bin/push_gonder.php, FCM HTTP v1). Servis hesabı 'firebase.messaging' kapsamıyla jeton alır.
    // 'push' => ['fcm_project' => null /* null: project_id */, 'topic_fallback' => true /* eski sürümler için konuya da */],

    // ---- Öykünücü (yerel test) -------------------------------------------------
    // true iken gerçek OAuth yapılmaz ("Bearer owner") ve imzasız ID jetonları kabul edilir.
    // Yalnız servis hesabı dosyası YOKKEN, adresler localhost iken ve istek 127.0.0.1'den
    // geldiğinde çalışır; aksi hâlde servis başlamaz. CANLIDA ASLA true yapmayın.
    'emulator' => false,
    'firestore_base' => 'https://firestore.googleapis.com/v1',
    'identity_base' => 'https://identitytoolkit.googleapis.com',
    // Öykünücü için örnek:
    // 'emulator' => true,
    // 'firestore_base' => 'http://127.0.0.1:8080/v1',
    // 'identity_base' => 'http://127.0.0.1:9099/identitytoolkit.googleapis.com',
];
