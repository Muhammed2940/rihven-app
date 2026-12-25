# Firebase → PHP API + PostgreSQL geçiş planı

Durum: TASLAK (25 Aralık 2026). Şema: `server/umre-api/sql/001_sema.sql`. Şema PGlite (WASM PostgreSQL)
üzerinde hatasız kuruldu ve duman testinden geçti: 83 tablo, 1 görünüm, 175 indeks. PostgreSQL 14+
hedeflenir, PG15'e özgü söz dizimi kullanılmadı.

Karar özeti:
- **Veri ve kimlik:** Firestore, Firebase Auth ve Realtime Database tamamen kalkar. Bunların yerine
  `server/umre-api` (PHP 8.1+, Plesk) asıl API olur, veriler PostgreSQL'de tutulur.
- **Yetki:** API katmanında, `Policy` sınıflarıyla uygulanır. RLS ilk sürümde kapalı, sonra
  derinlemesine savunma olarak eklenebilir.
- **Push:** Android'de FCM HTTP v1 yalnız *taşıyıcı* olarak kullanılır: `firebase_core` ve
  `firebase_messaging` kalır, veritabanı ve Auth kalmaz. iOS'ta APNs (FCM üzerinden ya da doğrudan).
  Hedefleme sunucuda, cihaz jetonlarıyla yapılır.
- **Gerçek zaman:** 1. aşamada REST, kısa yoklama (`rt_events` imleci) ve push ile uyandırma.
  2. aşamada ayrı küçük bir **Centrifugo** servisi (WebSocket). PHP yalnız yayın yapar (HTTP), istemci
  bağlanır. Plesk'te uzun süre açık kalan PHP isteği (long-poll/SSE) **kullanılmaz**.

---

## 1. Envanter: Firebase'in uygulamadaki kullanımı

`lib/` altında Firebase paketlerini (`cloud_firestore`, `firebase_auth`, `firebase_database`,
`firebase_messaging`) içe aktaran **98 Dart dosyası** var. `firebase_storage` ve `cloud_functions`
çağrısı yok; `cloud_functions` yalnız pubspec'te duruyor. `firebase_crashlytics` yalnız `main.dart`'ta.

Sütunlar: **GZ** = gerçek zamanlı dinleme sayısı (`snapshots()`, `onValue`, `onChild*`).
**Y** = yazma (`set`, `update`, `add`, `delete`, `batch`, `transaction`). **O** = tek seferlik
okuma (`get`). Sayılar dosyalardaki çağrı yoğunluğudur.

| Özellik (klasör) | Firestore koleksiyonu / RTDB yolu | Dosya | GZ | Y | O | Not |
|---|---|---:|---:|---:|---:|---|
| Ortak veri katmanı `common/services/firestore_service.dart` | users, agencies, trips, hotels, rooms, events, currencies, notifications, trip_managers, mekke/medine_prayer_times | 1 | 0 | 39 | 36 | Taşımanın merkezi. 5 dk önbellek ve batch içerir |
| Kimlik `auth`, `splash`, `common:auth_*`, `google_auth`, `firebase_id_auth`, `token_service` | Firebase Auth, login_ids, users, RTDB roles | 9 | 0 | 12 | 6 | AUTH_API bayrağı zaten var (`core/config/auth_api_config.dart`) |
| Admin paneli `admin` | users, trips, hotels, rooms, events, currencies, notifications, trip_managers | 10 | 3 | 15 | 1 | Kişi açma `auth_account_service`, ikincil FirebaseApp ile |
| Kontrol merkezi `control_center` (19 dosya) | agencies, users, shops, shop_transactions, settlements, coupons, coupon_redemptions, point_adjustments, shop_reviews, risk_reviews, reports, audit_logs, agency_messages, platform_settings, entitlements, hatim_groups, parts | 19 | 3 | 138 | 45 | En yoğun yazma burada |
| Esnaf `esnaf`, `shops`, `cuzdan` | shops, shop_tokens, shop_transactions, coupons, coupon_redemptions, shop_reviews, point_adjustments | 13 | 9 | 30 | 12 | İşlem bütünlüğü şimdi kurallarda (`existsAfter`); sunucuya taşınmalı |
| Toplu Hatim `hatim` | hatim_groups, hatim_groups/*/parts, hatim_rate, reports | 5 | 5 | 33 | 14 | Sayaç bütünlüğü batch + `getAfter` ile korunuyor. SQL işlemiyle sadeleşir |
| Mesajlaşma `mesajlar` | sohbetler, sohbetler/*/mesajlar | 4 | 7 | 18 | 11 | Gerçek zaman şart |
| Arkadaş Takibi `arkadas_takibi` | RTDB friend_invites, friend_codes, friend_requests, friend_links, friend_keys, friend_fixes, friend_msgs, `.info/connected`; Firestore arkadas_kodlari, arkadasliklar | 2 | 5 | 27 | 1 | `FriendBackend` arayüzü zaten var. Uçtan uca şifreli, sunucu içeriği görmez |
| SOS `sos` | sos_alerts, agency_secrets, RTDB sos_relay, sos_pubs | 7 | 6 | 19 | 6 | `SosRelayBackend` arayüzü var |
| Aile Takibi `aile_takibi`, `common:tracking_public_service` | tracking_links, tracking_links/*/views, RTDB tracking_public | 3 | 1 | 12 | 6 | `/v1/track` zaten PHP'de |
| Konum `common:background_location_service`, `location_firebase_service`, `admin/location_tracking_provider` | RTDB locations/{agency}/{uid}, personal_locations/{uid}, guide_assignments | 3 | 1 | 6 | 2 | Sık yazma (arka plan) |
| Acenteye katılım `acente_katilim` | agency_codes, agency_link_requests, users, RTDB roles | 2 | 4 | 18 | 3 | |
| Telsiz `telsiz`, `common:telsiz_status_service`, `telsiz_token_provider` | telsiz, telsiz/*/talk_requests | 4 | 4 | 12 | 1 | LiveKit jetonu Worker'dan, Firebase ID token ile |
| Cami `cami` | cami_bilgileri, cami_bilgi_onerileri | 3 | 2 | 5 | 1 | |
| Paketler `paketler` | paketler, entitlements | 3 | 1 | 3 | 1 | Satın alma doğrulaması Worker'da (`/purchase`) |
| İçerik `cuma`, `haremeyn_canli`, `home`, `rehber` | content/cuma, content/canli, notifications, rehber_* | 4 | 2 | 1 | 3 | |
| Bildirim `common:firebase_messaging_service`, `notification_topic_service`, `notification_watcher`, `main.dart` | FCM topic `agency_<id>`, `trip_<id>`; users.fcm_token | 4 | 2 | 2 | 0 | |
| Diğer `common:silme_talebi_service`, `guide_assignment_service`, `core/utils/firestore_utils.dart` | deletion_requests, RTDB guide_assignments, Timestamp dönüşümü | 3 | 1 | 5 | 1 | |

Sunucu tarafında Firebase kullanan yerler de taşınmalı:
- `server/umre-api`: `FirestoreRest`, `RtdbRest`, `IdentityToolkit`, `CustomTokenMinter`,
  `IdTokenVerifier`, `Lockout` (auth_attempts), `Audit`, `Tracking`, `LeadService`, `MailQueue`.
- `server/telsiz-token-worker`: `/token` (LiveKit) ve `/purchase` (mağaza doğrulaması → entitlements).
  İkisi de Firebase ID token'ı doğruluyor.
- Web panelleri (`umrerehberim-web`) aynı Firestore'u okuyor. Ayrı bir iş, ama aynı API'yi kullanmalı.
  Kapsam sorusu 9. bölümde.
- Yerel araçlar: `tool/seed.js`, `tool/demo_*.js`, `tool/id_gecis.js`, `tool/rehber_gecis.js` ve
  `tool/rules-test` Firestore'a bağlı. Bunların yerine `bin/seed.php` (ya da SQL seed) gelir.

---

## 2. Hedef mimari

```mermaid
flowchart LR
  subgraph Cihaz
    APP[Flutter uygulaması<br/>Repository arayüzleri<br/>LocalCacheService]
  end
  subgraph Plesk["Plesk (PHP-FPM)"]
    API[umre-api /v1<br/>Router + Modules + Policy]
    CRON[cron: push_gonder.php<br/>mail_gonder.php, cleanup.php]
    DISK[(Dosya deposu<br/>private/files)]
  end
  PG[(PostgreSQL 14+<br/>Plesk ya da yönetilen)]
  CF[Centrifugo<br/>WebSocket, 2. aşama]
  FCM[FCM HTTP v1<br/>yalnız taşıyıcı]
  APNS[APNs]
  LK[LiveKit]

  APP -- HTTPS REST + JWT --> API
  APP -- WSS abonelik jetonu --> CF
  API -- PDO pgsql --> PG
  API -- HTTP publish --> CF
  API --> DISK
  CRON --> PG
  CRON -- push_outbox --> FCM
  CRON --> APNS
  FCM --> APP
  API -- oda jetonu --> APP
  APP --> LK
```

Katmanlar:
- **API (PHP):** Mevcut yapı korunur: Composer yok, `Request`/`Response`/`ApiException`,
  HTTPS zorunlu, `Origin` reddi, `RateLimiter` (dosya), `Lockout`, `Audit`, `Secrets`.
  `Api.php` içindeki tek büyük rota tablosu modüllere bölünür:
  `src/Http/Router.php` ve `src/Modules/<Modul>/routes.php`. Router bu dosyaları glob ile yükler,
  böylece paralel ajanlar ortak dosyaya dokunmadan uç ekleyebilir.
- **Veritabanı:** `src/Db.php` (PDO pgsql, hazırlanmış ifadeler, `tx(callable)`, `SERIALIZABLE`
  yerine gerektiğinde `SELECT ... FOR UPDATE`). Bağlantı bilgisi gizli klasördeki `config.php`'de
  (`db_dsn`, `db_user`, `db_pass`).
- **Göç dosyaları:** `server/umre-api/sql/NNN_*.sql` ve bunları sırayla uygulayıp
  `schema_migrations`'a yazan `bin/migrate.php`.
- **Dosya depolama:** Şu an Storage yok; dosyalar `*_base64` alanlarında tutuluyor (dükkan logosu,
  acente logosu ≤350 KB, rehber görselleri ≤900 KB, lead belgesi). Bunların yeri `files` tablosu ve
  gizli klasör altında `files/YYYY/MM/<id>.<uzantı>` olur. Servisi `GET /v1/files/{id}` yapar: yetki
  denetler, `ETag` ve uzun süreli `Cache-Control` ekler. Herkese açık görseller (rehber mekanları,
  acente logosu) `public` işaretiyle aynı uçtan döner. İleride S3 uyumlu bir depoya (Cloudflare R2,
  Backblaze B2) `storage_path` öneki değiştirilerek geçilir.
- **Cron (Plesk Zamanlanmış Görevler):**
  - `bin/push_gonder.php`: dakikada bir.
  - `bin/mail_gonder.php`: mevcut.
  - `bin/cleanup.php`: saatte bir. `rt_events` 7 günden, `location_history` 7 günden,
    `auth_attempts` süresi dolanlardan, `sos_relay` 24 saatten, süresi dolmuş `shop_tokens`,
    `friend_invites` ve `ilk_sifreler` kayıtlarından temizlenir.

### 2.1 Push seçenekleri

Android'de uygulama kapalıyken (Doze, üretici pil yönetimi) cihazı güvenilir uyandıran tek yol, Google
Play Services'in açık tuttuğu FCM bağlantısıdır. Diğer çözümlerin çoğu ya arka planda FCM kullanır ya
da kullanıcıya ek uygulama veya kalıcı bildirim yükler.

| Seçenek | Uygulama kapalıyken Android | iOS | Maliyet ve işletim | Gizlilik / bağımlılık | Değerlendirme |
|---|---|---|---|---|---|
| **FCM HTTP v1, yalnız taşıyıcı** (Firebase DB/Auth yok, sunucudan servis hesabıyla gönderim) | Çok iyi (GMS cihazlar) | FCM, APNs'e aktarır (APNs anahtarı Firebase'e yüklenir) | Ücretsiz. PHP'de `GoogleAccessToken` + `ServiceAccount` kodu zaten var | Google'a yalnız jeton ve bildirim metni gider. Kullanıcı verisi gitmez | **Önerilen** |
| APNs doğrudan (iOS) | – | En doğrudan yol | Ücretsiz. `.p8` anahtar, HTTP/2 (PHP curl HTTP/2 destekler) | Apple | iOS'ta FCM yerine seçilebilir. 2. adım |
| UnifiedPush + kendi ntfy sunucumuz | Kötü-orta: kullanıcı ntfy uygulamasını kurmalı ya da kalıcı bağlantı gerekir (pil, Xiaomi/Huawei sistemi kapatıyor) | Yok (iOS'ta yine APNs) | Ayrı süreç (Go) gerekir, Plesk'te zor | Tam bağımsız | Yalnız GMS'siz cihazlar için isteğe bağlı ek |
| OneSignal / Pusher Beams / Firebase dışı SaaS | İyi, ama arkada FCM kullanır | Arkada APNs | Ücretsiz katman, sonra ücretli. Ek SDK | Üçüncü tarafa kullanıcı kimliği gider | Gereksiz aracı |
| Huawei Push Kit (HMS) | GMS'siz Huawei'de tek seçenek | – | Ücretsiz, ayrı SDK | Huawei | Huawei kullanıcısı çoksa sonra eklenir (açık soru) |
| Yalnız polling / WebSocket | Uygulama kapalıyken hiç çalışmaz | – | – | – | Push'un yerini tutmaz |

**Öneri:** `firebase_core` ve `firebase_messaging` kalır, Firebase projesi *yalnız FCM için* yaşar.
Firestore, Auth ve RTDB kapatılır, kurallar `deny all` yapılır. Uygulama jetonunu
`POST /v1/push/devices` ile kaydeder. Gönderim `push_outbox` kuyruğundan, cron ile yapılır.

**Topic yerine sunucuda hedefleme.** FCM topic'lerine herhangi bir istemci abone olabilir. Acente
kimliğini bilen biri `agency_<id>` duyurularını alabilir; bu bugün de böyle. Sunucuda hedeflemede alıcı
kümesi SQL ile, yetkiyle seçilir: `users` → `push_devices`. Böylece "sefere atanmış misafirler",
"SOS: acente personeli ve rehber" gibi kesin hedefler mümkün olur. HTTP v1'de toplu gönderim olmadığı
için `curl_multi` ile paralel gönderilir (ör. 50'şer). Binlerce cihaz için dakikalık cron yeter. SOS
`priority=high` ile hemen, kuyruğu beklemeden de gönderilebilir.

Geçiş döneminde eski uygulama sürümleri topic'e abone kalır. Bu yüzden duyurular bir süre hem
topic'e hem jetonlara gider (`target_kind='topic'`); en düşük sürüm zorunlu olunca topic'ler bırakılır.

### 2.2 Gerçek zaman seçenekleri

İhtiyaç: mesajlaşma (saniyeler), canlı konum haritası (10-30 sn), SOS (anında; push ile birlikte),
hatim ilerlemesi, telsiz durumu, duyuru listesi, esnaf işlem onayı.

| Seçenek | Plesk/PHP-FPM uyumu | Gecikme | Ölçek / maliyet | Değerlendirme |
|---|---|---|---|---|
| Kısa yoklama (`GET /v1/rt/poll?since=<seq>`, 5-15 sn, yalnız açık ekranda) | Tam uyumlu, her istek kısa | 5-15 sn | Her istek bir indeksli sorgu. Yüzlerce eşzamanlı kullanıcıda sorun yok | **1. aşama** |
| Uzun yoklama / SSE (PHP'de 25 sn bekleyen istek) | **Zayıf.** Her bağlantı bir FPM işçisini tutar (Plesk'te çoğu zaman `pm.max_children` 5-20). Birkaç düzine kullanıcı siteyi kilitler | <1 sn | – | **Kullanılmaz** |
| PostgreSQL `LISTEN/NOTIFY` | PHP-FPM dinleyemez (istek ömrü kısa). Yalnız ayrı bir süreç dinler | – | – | Yalnız bir köprü için yararlı. Şemada `rt_events` tetikleyicisi `pg_notify('rt', …)` hazır |
| **Centrifugo** (tek Go ikilisi, Apache-2.0, kendi barındırmamız) | Plesk Docker eklentisi ya da küçük VPS (≈5 €/ay). PHP yalnız HTTP `publish` çağırır | <1 sn | On binlerce bağlantı. Dart istemcisi `centrifuge` paketi var | **2. aşama, önerilen** |
| Soketi (Pusher protokolü, Node) | Node süreci gerekir | <1 sn | Bakımı yavaşladı | Alternatif |
| Ably / Pusher Channels (SaaS) | Kurulum yok | <1 sn | Ücretsiz katman sınırlı (Pusher 100 bağlantı / 200k mesaj/gün), sonra ücretli. Veri yurt dışında | Hızlı başlangıç gerekirse |
| Ayrı küçük WebSocket servisi (kendi Node/Go kodumuz) | Node/Go süreci gerekir | <1 sn | Bakım bizde | Centrifugo bunu hazır veriyor |

**Öneri:**
1. **Aşama 1 (Plesk yeterli):** Her yazma işlemi aynı SQL işleminde `rt_events`'e
   `(kanal, tur, ref_id)` satırı ekler. Açık ekranlar `GET /v1/rt/poll?k=sohbet:X,agency:Y&since=N`
   çağırır: mesajlaşmada 4 sn, haritada 15 sn, diğer ekranlarda 30 sn. Gelen olay "yenile" sinyalidir;
   asıl veri ilgili REST ucundan çekilir. Uygulama arka plandayken yoklama durur. Önemli olaylar
   (yeni mesaj, SOS, duyuru) zaten push ile gelir ve push uygulamayı uyandırır.
2. **Aşama 2:** Centrifugo eklenir. PHP, `rt_events` yazdığı yerde Centrifugo'ya `publish` eder.
   Gerekirse `pg_notify` köprüsü kullanılır. İstemci `POST /v1/rt/token` ile bağlantı jetonu ve
   kanal abonelik jetonları alır. Kanal yetkisi PHP'de verilir. Centrifugo erişilemezse istemci
   kendiliğinden yoklamaya döner. Aynı `RealtimeHub` arayüzünün iki uygulaması olur.

---

## 3. Kimlik

### 3.1 Roller (kurallardan çıkarıldı)

| `user_type` | Kapsam | Kim açar |
|---|---|---|
| `super_admin` | Her şey. Acente ekle/sil, dükkan/esnaf, muhasebe yazma. Kök hesap: config `root_uid` | Kök / süper admin |
| `yonetici` | Tüm acentelerin verisi. Dükkan/esnaf ve acente ekle/sil yok | Süper admin |
| `acente_admin` | Yalnız kendi acentesi | Süper admin, yönetici |
| `rehber` | Yalnız atandığı seferler (`trip_managers`) ve atandığı hacılar (`rehber_uid`, `guide_assignments`) | Süper admin, yönetici, acente admini (kendi acentesi) |
| `misafir` (umreci) | Kendisi ve acentesinin verisi | Aynı + bireysel kendisi (Google/Apple) |
| `esnaf` | Yalnız kendi dükkanı (`shop_id`) | Süper admin |
| `destek` | Acente/kişi okuma, merkez mesajları, risk, lead | Süper admin |
| `muhasebe` | Esnaf işlemleri, hak ediş, puan, kupon okuma, muhasebe | Süper admin |

`account_kind`: `standart` ya da `bireysel` (Google/Apple ile kendi açtığı hesap). Bireyselin rolü her
zaman `misafir`. Acente bağı yalnız onaylı katılımla (`agency_link_requests`) kurulur. Şemada CHECK
ile zorlanır (`users_bireysel_misafir`).

Firestore kurallarındaki "sosyal token personel yetkisi açamaz" koruması (hesap bağlama saldırısı)
yeni modelde yapısal olarak sağlanır. Google/Apple kimliği (`auth_identities`) yalnız Google/Apple
akışının açtığı bireysel hesaba bağlanır. Aynı e-postalı personel hesabına **asla otomatik
bağlanmaz**. JWT'de `amr` (`pin`, `password`, `google`, `apple`) taşınır. `amr` google/apple ise
Policy rolü `misafir` sayar.

### 3.2 Giriş yöntemleri

| Uç | Gövde | Kim | Not |
|---|---|---|---|
| `POST /v1/auth/login` | `{login_id, secret}` | Hacı (6 haneli PIN), personel (şifre) | Mevcut akış aynen. `RateLimiter` (global, IP, ID), `Lockout` (hesap+ağ), `burn()` ile sabit süre, tek hata mesajı |
| `POST /v1/auth/google` | `{id_token}` | Bireysel | Google sertifikası, `aud` = Android/iOS/Web OAuth istemci kimlikleri, `iss` = accounts.google.com, `email_verified`. İlk girişte bireysel hesap ve `auth_identities` açılır, KVKK onayı gövdede istenir |
| `POST /v1/auth/apple` | `{identity_token, nonce, name?}` | Bireysel | Apple JWKS, `aud` = bundle id, nonce SHA-256 karşılaştırması |
| `POST /v1/auth/merchant` | `{merchant_code, pin}` | Esnaf | Bugün Firebase e-posta/şifre (kod+PIN). Aynı Lockout altyapısı kullanılır |
| `POST /v1/auth/refresh` | `{refresh_token}` | Herkes | Dönüşümlü jeton (aşağıda) |
| `POST /v1/auth/logout` | `{refresh_token, all?}` | Herkes | Aileyi ya da tüm oturumları iptal eder |
| `POST /v1/auth/change-secret` | `{old_secret, new_secret}` | Herkes (PIN/şifre) | Mevcut. Ek olarak `token_gen++` ve tüm yenileme jetonları iptal |
| Misafir (girişsiz) | – | Herkes | Girişsiz açık uçlar: `/v1/public/*` (paketler, rehber mekanları, ezan vakitleri, `platform_settings/app`, açık dükkan vitrini). Girişsiz kullanım için anonim hesap açılmaz |

### 3.3 Jeton tasarımı

- **Erişim jetonu:** JWT, **ES256** (ya da mevcut `Jwt.php` ile RS256). Özel anahtar gizli klasörde,
  `kid` ile döndürülebilir. Ömrü **15 dk**. İddialar: `iss=umre-api`, `aud=rihven-app`, `sub=<uid>`,
  `amr`, `gen=<token_gen>`, `iat`, `exp`, `jti`. Rol ve acente JWT'ye **konmaz**. API her istekte
  `users` satırını PK ile okur, Firestore kurallarındaki `me()` gibi. Böylece rol değişikliği anında
  etkili olur. `gen < auth_user_state.token_gen` ise 401 döner.
- **Yenileme jetonu:** 32 bayt rastgele değer, base64url, opak. DB'de yalnız SHA-256'sı saklanır
  (`auth_refresh_tokens`). Ömür 60 gün, kayan. Her kullanımda yenisi verilir (`replaced_by`).
  Kullanılmış bir jeton tekrar gelirse (çalınma işareti) **tüm aile** iptal edilir. Cihazda
  `flutter_secure_storage` içinde tutulur.
- **Yönetim uçları** oturum yaşı ister. Mevcut `admin_max_auth_age` (12 sa) ve
  `migrate_max_auth_age` (15 dk) aynen korunur. Bunun için `auth_time` iddiası eklenir; ilk girişin
  zamanıdır, yenilemede değişmez.
- **Kök hesap:** `config.php` içinde `root_uid`. `bin/root_password.php` mevcut.

### 3.4 Gizli bilgi özeti

- **Mevcut:** `bcrypt(base64(HMAC-SHA256(pepper, gizli)))`, maliyet 11. `auth_secrets` (Firestore)
  satır satır **olduğu gibi** taşınır (`algo='bcrypt_hmac'`).
- **Yeni özetler:** PHP derlemesi destekliyorsa **argon2id** (`PASSWORD_ARGON2ID`, aynı HMAC
  biberiyle; `algo='argon2id_hmac'`, `memory_cost` 64 MB, `time_cost` 3). Girişte
  `password_needs_rehash` ile kademeli yükseltilir. Desteklemiyorsa bcrypt-HMAC kalır; o da yeterli.
- 6 haneli PIN'in entropisi düşüktür (10⁶). Asıl koruma çevrimiçi sınırlardır (RateLimiter, Lockout,
  zayıf PIN reddi). Biber de DB sızıntısında çevrimdışı denemeyi engeller.

---

## 4. Yetki: `firestore.rules` → API

**Öneri: yetki API katmanında.** PHP-FPM ve kısa ömürlü PDO bağlantılarıyla RLS mümkün ama her
istekte `SET LOCAL app.uid/app.role/app.agency` gerektirir. Hata ayıklaması da zorlaşır. İlk sürümde
her modülün bir `Policy` sınıfı olur; kurallardaki fonksiyonlar birebir PHP'ye çevrilir. İkinci adımda
acente kapsamlı tablolara (`trips`, `hotels`, `rooms`, `events`, `currencies`, `notifications`,
`sos_alerts`) derinlemesine savunma için RLS eklenebilir. Uygulama rolü tablo sahibi olmayan ayrı bir
DB kullanıcısı olur, migrate'i ayrı bir sahip kullanıcı yapar.

### 4.1 Ortak bağlam (`src/Auth/Ctx.php`)

Her istekte `Ctx { uid, role, agency, kind, amr, shop, isRoot }` oluşur. Kurallardaki fonksiyonların
karşılığı:

| Kural fonksiyonu | PHP karşılığı |
|---|---|
| `signedIn()` | `$ctx !== null` |
| `isSocial()` | `in_array($ctx->amr, ['google','apple'])` |
| `role()` | `isSocial ? 'misafir' : users.user_type`, kökte `super_admin` |
| `agency()` | sosyalse yalnız `account_kind='bireysel'` iken `users.agency_id`, değilse `users.agency_id` |
| `isGlobal()` / `isAdmin()` / `isHq()` / `isStaff()` | Aynı adlı yöntemler |
| `sameAgency(d)` | `isGlobal \|\| (acente_admin && d.agency_id === agency)`: yazma |
| `myAgency(d)` | `agency !== null && d.agency_id === agency`: okuma |
| `tripOf(t)` | `EXISTS (SELECT 1 FROM trip_managers WHERE trip_id=$t AND user_id=$uid AND agency_id=$agency)` |
| `rehberSeesUser(d)` | `tripOf(d.mekke_seferi_id) OR tripOf(d.medine_seferi_id) OR d.rehber_uid=$uid` (aynı acente) |
| `rehberTripDoc(d)` | `role=rehber AND d.agency_id=agency AND tripOf(d.trip_id)` |
| `paidBireysel()` / `paidAile()` | `entitlements` satırı: `status='active' AND paid_until>now()` ve paket kümesi |
| `request.time` | `now()`: istemci zamanı **hiçbir zaman** kabul edilmez |
| `changed().hasOnly([...])` | Her uç yalnız izinli alanları kabul eder (beyaz liste DTO). Bilinmeyen alan → 400 |
| `existsAfter/getAfter` batch doğrulamaları | Tek SQL işlemi (`BEGIN … COMMIT`) + `FOR UPDATE` |

Liste sorgularında yetki **SQL WHERE'ine gömülür**. Örneğin misafir için
`WHERE agency_id = :agency` eklenir; istemcinin filtresine güvenilmez. Kurallardaki "sorgu şu filtreyi
içermeli" notları böylece kendiliğinden sağlanır.

### 4.2 Koleksiyon bazında eşleme

| Firestore kuralı | Tablo | Okuma | Yazma | SQL/API notu |
|---|---|---|---|---|
| `users/{uid}` | users | kendisi; global+destek+muhasebe; acente admini kendi acentesi; misafir kendi acentesindeki personeli **tek tek** (listeleme yok); rehber atandığı hacılar | create: süper her tür; yönetici misafir/acente_admin/rehber (acenteli); acente admini kendi acentesine misafir/rehber; bireysel kendini (Google akışı). update: kendisi yalnız `fcm_token`→artık `push_devices`, `user_location`, `last_active_at`; bireysel ek olarak `user_name`, `location_consent`; kimse kendi rolünü/acentesini/dükkanını değiştiremez; `account_kind` yalnız süper; `login_id`/`auth_migrated` hiç kimse (yalnız kimlik servisi). delete: bireysel kendisi; süper; yönetici yönettiği roller; acente admini (bireysel olmayan) | Misafirin gördüğü personel kaydı **alan süzgeçli** DTO ile döner (`user_tc`, `login_id` yok). Firestore'da yapılamıyordu, artık yapılır |
| `agency_codes` | agency_codes | tek kod: oturumlu herkes; liste: sameAgency | create: sameAgency, ≤7 gün; delete: sameAgency ya da talep işleminde | Talep + kod silme **tek işlem** |
| `agency_link_requests` | agency_link_requests | kendisi, sameAgency | create: bireysel, acentesiz, geçerli kod; onay: acente admini → `users.agency_id`; ayrılma: kendisi ya da acente admini (atamalar NULL) | `approve` tek işlemde `users` günceller ve talebi siler |
| `login_ids`, `auth_secrets`, `auth_attempts`, `system` | users.login_id (UNIQUE), auth_secrets, auth_attempts, system_kv | yok | yalnız servis | "Ara mod" istisnaları **kalkar** |
| `ilk_sifreler` | ilk_sifreler | global; acente admini kendi acentesinin misafir/rehberi | yalnız hesap açılırken servis yazar | Artık şifreli + 30 gün süreli |
| `agencies` | agencies | global, destek, muhasebe, kendi acentesi | süper | |
| `acente_girisleri` | acente_girisleri | herkes (public uç) | global | logo → files |
| `trips, hotels, rooms, events, currencies, notifications, trip_managers` | aynı adlar | global; kendi acentesi (rehber hariç); rehber `rehberReads` | sameAgency; rehber `events` CRUD ve `notifications` create (atandığı sefer) | Rehber görünümü: `JOIN trip_managers` |
| `telsiz`, `talk_requests` | telsiz_broadcasts, telsiz_talk_requests | global, kendi acentesi | sameAgency, rehberTripDoc; misafir yalnız kendi sözünü bırakır, canlı yayına söz ister | id tutarlılığı CHECK + API |
| `shops` | shops | `agency_id NULL` (all) herkes, public; aksi kendi acentesi, süper, muhasebe, esnaf kendi | süper; esnaf vitrin alanları; görüntülenme sayacı `POST /v1/shops/{id}/view` (`view_count+1`, IP+kullanıcı sınırlı) | |
| `shop_tokens` | shop_tokens | misafir kendi; esnaf tek kod | misafir (acenteli ya da paketli bireysel) create; esnaf yalnız işlemle birlikte "kullanıldı" | |
| `shop_transactions` | shop_transactions | misafir kendi, esnaf kendi dükkanı, süper, muhasebe | **Sunucu hesaplar**: indirim, komisyon, net, puan dükkandan ve kupondan alınır, istemci tutarı yalnız `amount_gross`. Kod 3 dk, kullanılmamış. Kupon ve `coupon_redemptions` aynı işlemde. İptal: esnaf 24 sa, süper her zaman | Kurallardaki karmaşık `couponOk` tek `FOR UPDATE` işlemine dönüşür |
| `coupons`, `coupon_redemptions`, `point_adjustments`, `shop_reviews`, `settlements` | aynı | kurallardaki gibi | süper (muhasebe hak ediş) | `v_puan_bakiye` görünümü |
| `audit_logs` | audit_logs | süper | personel kendi adına (API yazar) | Tetikleyici: yalnız ekleme ve `started→ok/failed` |
| `platform_settings` | platform_settings | `app` herkes, `eposta` HQ, diğerleri süper+muhasebe | süper | |
| `entitlements`, `purchases` | aynı | kendisi, süper, muhasebe | sunucu (mağaza doğrulama); bireysel yalnız Full talebi | Worker `/purchase` buraya taşınır |
| `reports` | reports | süper | oturumlu herkes | |
| `deletion_requests` | deletion_requests | kendisi, global, destek | kendisi (sosyal değil) | |
| `tracking_links`, `views` | tracking_links, tracking_link_views | sahibi, süper | sahibi (paketli bireysel ya da acente misafiri), ≤30 gün | RTDB `tracking_public` → `pub_*` sütunları |
| `sos_alerts` | sos_alerts | sahibi, sameAgency, sosRehberOk, aracı | create: acente misafiri kendi adına; aracı personel (mesh); update: sahibi konum/kapatma, personel gördüm/çözüldü, aracı konum | Kişi başına tek aktif uyarı (kısmi UNIQUE) |
| `agency_secrets` | agency_secrets | kendi acentesi, süper | ilk açan (INSERT … ON CONFLICT DO NOTHING) | |
| `risk_reviews`, `agency_messages` | aynı | kurallardaki gibi | kurallardaki gibi | |
| `hatim_*` | hatim_groups, hatim_members, hatim_parts | açık, aynı acente, üye, global, destek | oluşturma 60 sn sınırı (`owner_uid, created_at` indeksi); al/bırak/bitir/yeni tur **tek işlem**; parça PK'si çift almayı engeller; bitirme ≥60 sn | `hatim_rate` tablosu gereksiz |
| `mekke/medine_prayer_times`, `content`, `cami_*`, `site_icerik`, `rehber_*`, `paketler` | prayer_times, content_docs, cami_*, site_icerik, rehber_*, paketler | çoğu herkese açık | global / süper | |
| `leads`, `olaylar`, `email_outbox`, `site_sayac` | leads, lead_olaylar, email_outbox | HQ | web formu (mevcut PHP), HQ | `site_sayac` → `RateLimiter` |
| `acente_ucretleri`, `muhasebe_hareketleri` | aynı | `webMuhasebe()` (süper/muhasebe, devre dışı değil); acente admini kendi borç/tahsilatı | süper/muhasebe | Dönem borcu kimliği kuralı API'de |
| `arkadas_kodlari`, `arkadasliklar` | aynı | sahibi; çiftin üyeleri | anonim olmayan, esnaf olmayan herkes; istek kodla, kabul karşı taraf | `id = fr_<a>_<b>` CHECK |
| `sohbetler`, `mesajlar` | sohbetler, sohbet_uyeleri, mesajlar | grup: aynı acente (esnaf değil); dm: üye ve aynı acente; arkadas: üye ve arkadaşlık `kabul` | mesaj: okuyabilen + (arkadaş sohbetinde arkadaşlık sürüyorsa); silme: kendi mesajı, grupta acente admini | `son_mesaj` ve `guncellendi` mesajla aynı işlemde sunucu yazar |
| RTDB `roles` | (kalkar) | – | – | Rol tek kaynak: `users` |
| RTDB `locations`, `personal_locations`, `guide_assignments` | user_locations, location_history, guide_assignments | kendisi; acente admini/global acente geneli; misafir acentesindeki personelin konumu; rehber atandığı hacılar | yalnız kendisi (acente eşleşmeli) | |
| RTDB `friend_*`, `sos_relay`, `sos_pubs` | friend_*, sos_relay, sos_pubs | kurallardaki gibi (posta kutusu) | kurallardaki gibi | Sunucu yalnız opak paket saklar |

---

## 5. REST uçları

Ortak: önek `/v1`, JSON, `Authorization: Bearer <erişim jetonu>`. Sayfalama `?limit=&cursor=`
(opak imleç, `(created_at,id)` sıralı). Hata biçimi mevcut sözleşmedeki gibi:
`{error, message}`. Kısaltmalar: **S** süper admin, **G** global (süper+yönetici), **AA** acente
admini, **R** rehber, **M** misafir, **B** bireysel, **E** esnaf, **D** destek, **Mu** muhasebe,
**O** oturumlu herkes, **H** herkes (girişsiz).

### Kimlik ve profil
| Metot | Yol | Kim |
|---|---|---|
| POST | `/auth/login`, `/auth/google`, `/auth/apple`, `/auth/merchant`, `/auth/refresh` | H (sınırlı) |
| POST | `/auth/logout`, `/auth/change-secret` | O |
| GET | `/me` (kullanıcı + rol + acente + atamalar) | O |
| GET | `/me/bootstrap`: kullanıcı, mekke/medine sefer-otel-oda, bugünün ezan vakitleri, döviz, son 20 duyuru, `platform_settings/app`, paket hakkı. `SessionLoader` tek çağrıda doldurur | O |
| PATCH | `/me` (`user_name`, `location_consent`, `last_active_at`) | O (alanlar role göre) |
| DELETE | `/me` | B |
| POST/DELETE | `/me/deletion-request` | O (sosyal değil) |
| POST | `/me/leave-agency` | B |

### Kullanıcı ve acente yönetimi
| Metot | Yol | Kim |
|---|---|---|
| GET | `/users?agency_id=&type=&trip_id=&rehber_uid=&q=` | G, D, Mu, AA (kendi), R (atanan) |
| GET | `/users/{id}` | 4. bölümdeki kural, alan süzgeçli |
| POST | `/admin/accounts` (mevcut: `{user_type, agency_id, ...profil}` → `{uid, login_id, secret}`) | S, G, AA |
| PATCH / DELETE | `/users/{id}` | S, G, AA (kurallara göre) |
| POST | `/admin/reset-secret` (mevcut) | S, G, AA, R? (açık soru) |
| GET / DELETE | `/ilk-sifreler?agency_id=`, `/ilk-sifreler/{uid}` | G, AA |
| GET/POST/PATCH/DELETE | `/agencies`, `/agencies/{id}` | okuma kurala göre; yazma S |
| PUT / GET | `/agencies/{id}/giris`; `/public/acente/{slug}` | G; H |
| POST/GET/DELETE | `/agencies/{id}/codes` | G, AA |
| GET | `/agency-codes/{code}` (önizleme) | O |
| POST | `/link-requests` | B |
| GET | `/agencies/{id}/link-requests` | G, AA |
| POST / DELETE | `/link-requests/{uid}/approve`, `/link-requests/{uid}` | G, AA; kendisi |
| POST | `/users/{id}/unlink` | AA |
| PATCH | `/admin/staff/{uid}` (rol değişimi → `staff_changes`, `token_gen++`) | S |

### Acente verisi
| Metot | Yol | Kim |
|---|---|---|
| GET/POST | `/trips?agency_id=`; PATCH/DELETE `/trips/{id}` | okuma: G, AA, M (kendi acentesi), R (atanan); yazma: G, AA |
| GET/POST/PATCH/DELETE | `/hotels?trip_id=`, `/rooms?hotel_id=` | aynı |
| GET/POST/PATCH/DELETE | `/events?trip_id=&from=&to=` | aynı + R (atandığı sefer) yazar |
| GET/POST/PATCH/DELETE | `/currencies?agency_id=` | okuma M, R; yazma G, AA |
| GET | `/notifications?agency_id=&trip_id=&cursor=` | M, R, AA, G |
| POST | `/notifications`: kayıt + `push_outbox` + `rt_events` tek işlemde | G, AA, R (atandığı sefer) |
| DELETE | `/notifications/{id}` | G, AA |
| GET/POST/DELETE | `/trip-managers?trip_id=\|user_id=` | G, AA; R kendi |
| GET/PUT/DELETE | `/guide-assignments/{rehberUid}[/{haciUid}]` | G, AA (kendi acentesi); R okur |

### İçerik (çoğu açık, önbelleklenebilir: `ETag`, `Cache-Control: max-age=300`)
| Metot | Yol | Kim |
|---|---|---|
| GET | `/public/prayer-times?city=&from=&to=` | H |
| PUT | `/admin/prayer-times` (toplu) | S |
| GET / PUT | `/content/{path}` (cuma, canli …) | O / S |
| GET | `/public/paketler`, `/public/rehber-mekanlar`, `/public/site-icerik/{sayfa}`, `/public/settings/app` | H |
| PUT/DELETE | `/admin/paketler/{id}`, `/admin/rehber-mekanlar/{id}`, `/admin/site-icerik/{sayfa}`, `/admin/rehber-notlari/{id}`, `/admin/rehber-ai-istekleri` | S / G |
| GET / PUT / DELETE | `/cami/{id}` | H / G |
| POST / GET | `/cami/{id}/oneriler` | O / G |
| POST / GET | `/files` (multipart) / `/files/{id}` | yetkili / kurala göre |

### Telsiz
| Metot | Yol | Kim |
|---|---|---|
| GET | `/telsiz?agency_id=` | kendi acentesi, G |
| PUT / DELETE | `/telsiz/{id}` | G, AA, R (atandığı sefer) |
| POST / DELETE | `/telsiz/{id}/talk-requests` | M (yayın canlı) / kendisi, yönetici |
| POST | `/telsiz/{id}/release` (söz bırak) | konuşan M |
| POST | `/telsiz/token`: LiveKit oda jetonu (Worker `/token` buraya taşınır; HS256, PHP'de basit) | yetkili |

### Esnaf, kupon, puan, finans
| Metot | Yol | Kim |
|---|---|---|
| GET | `/public/shops` (all) · `/shops?agency_id=` | H · O |
| POST/PATCH/DELETE | `/shops/{id}` | S; E vitrin alanları |
| POST | `/shops/{id}/view` | O |
| POST / DELETE | `/shop-tokens` / `/shop-tokens/{id}` | M (acenteli), B (paketli) |
| GET | `/shop-tokens/{id}` | E |
| POST | `/shop-transactions` `{token_id, amount_gross, payment_method, points_spent}`: hesap sunucuda | E |
| POST | `/shop-transactions/{id}/cancel` | E (24 sa), S |
| GET | `/shop-transactions?shop_id=\|guest_uid=\|status=&from=&to=` | E kendi, M kendi, S, Mu |
| GET | `/me/wallet` (bakiye + hareketler) | M |
| CRUD | `/coupons`, `/point-adjustments` (+ `/revert`), `/settlements` | S (Mu okur ve hak ediş yazar) |
| POST / GET | `/shop-reviews` / `?shop_id=` | M (kendi işlemi) / E, S, Mu |
| GET/PATCH | `/admin/risk-reviews` | S, D |
| GET/POST/PATCH | `/agency-messages?agency_id=` | HQ, AA |
| CRUD | `/muhasebe/hareketler`, `/muhasebe/acente-ucretleri/{agencyId}` | S, Mu; AA kendi okur |
| GET | `/admin/analytics/*` (SQL toplamları; `cc_analytics_data` istemci hesaplarının yerine) | S, G, Mu |
| GET / DELETE | `/admin/audit-logs?action=&from=`, `/admin/reports`, `/admin/deletion-requests` | S; G, D |
| GET/PUT | `/admin/settings/{id}` | S (Mu: finance) |

### Paketler ve mağaza
| Metot | Yol | Kim |
|---|---|---|
| POST | `/purchases/verify` `{platform, product_id, purchase_token}` (Worker `/purchase` taşınır) | B |
| POST / DELETE | `/entitlements/full-request` | B |
| GET | `/me/entitlement` | O |
| PATCH | `/admin/entitlements/{uid}` (onay, plan) | S |

### Aile Takibi, konum, SOS
| Metot | Yol | Kim |
|---|---|---|
| GET/POST/PATCH/DELETE | `/tracking-links[/{hash}]` | sahibi (paketli B, acente M) |
| PUT | `/tracking-links/{hash}/position` | sahibi |
| GET | `/tracking-links/{hash}/views` | sahibi |
| POST | `/track` (mevcut, web) | H (`web_origins`) |
| PUT | `/locations/me`: tek nokta ya da en çok 20 noktalık toplu gönderim (arka plan). Son konum UPSERT, isteğe bağlı geçmiş. Kullanıcı başına 10 sn/istek sınırı | O (konum izni) |
| DELETE | `/locations/me` | O |
| GET | `/locations?agency_id=&trip_id=&since=` | AA, G (acente); R (atandığı); M (acentesindeki personel) |
| POST | `/sos` | M (acenteli) |
| PATCH | `/sos/{id}` (konum, pil, kapat: found/cancelled) | sahibi |
| POST | `/sos/{id}/ack`, `/sos/{id}/resolve` | AA, G, R |
| POST / PATCH | `/sos/relay` (mesh; `sos_<mesh_id>` UPSERT) | AA, R |
| GET | `/sos?agency_id=&status=&trip_id=` | AA, G, R; M kendi |
| GET / POST | `/agency-secrets/{agencyId}` | kendi acentesi; ilk açan |
| GET/PUT/DELETE | `/sos-relay/{tag}[/{pid}]` | O |
| PUT / GET | `/me/sos-pub`, `/sos-pubs/{uid}` | O |

### Toplu Hatim
| Metot | Yol | Kim |
|---|---|---|
| GET | `/hatim?scope=public\|agency\|mine&cursor=` | O |
| POST / PATCH / DELETE | `/hatim`, `/hatim/{id}` | O (60 sn sınırı); sahip; sahip, G, AA |
| POST | `/hatim/{id}/join`, `/leave`, `/kick/{uid}`, `/new-round` | üye; sahip |
| GET | `/hatim/{id}/parts?round=` | okuyabilen |
| POST | `/hatim/{id}/parts/{n}/take`, `/release`, `/done` | üye (kota: cüz 3, sayfa 20) |
| POST | `/reports` | O |

### Arkadaşlık ve mesajlaşma
| Metot | Yol | Kim |
|---|---|---|
| POST / GET / DELETE | `/arkadas-kodlari` (kendi kodu) | O (esnaf değil) |
| GET | `/arkadas-kodlari/{kod}` | O |
| POST | `/arkadasliklar` `{kod}` → `fr_<a>_<b>` bekliyor | O |
| POST / DELETE | `/arkadasliklar/{id}/kabul`, `/arkadasliklar/{id}` | karşı taraf; üyeler |
| GET | `/arkadasliklar` | O |
| GET | `/sohbetler` (son mesaj, okunmamış sayısı) | O |
| POST | `/sohbetler` `{tur:'dm'\|'arkadas', karsi_uid}` (varsa döner) · grup `ag_<acente>` ilk erişimde oluşur | aynı acente / arkadaş |
| GET | `/sohbetler/{id}/mesajlar?after_seq=&before_seq=&limit=` | okuyabilen |
| POST | `/sohbetler/{id}/mesajlar` `{tur, metin, lat?, lng?, istemci_id}` (istemci_id ile tekrar gönderim güvenli) | yazabilen |
| DELETE | `/sohbetler/{id}/mesajlar/{mid}` | kendi; grupta AA |
| POST | `/sohbetler/{id}/okundu` `{seq}` | üye |
| * | `/friend/invites`, `/friend/codes/{code}`, `/friend/requests`, `/friend/links`, `/friend/keys`, `/friend/fixes/{uid}`, `/friend/msgs` (E2E posta kutusu; RTDB kurallarının birebir karşılığı) | O |

### Push ve gerçek zaman
| Metot | Yol | Kim |
|---|---|---|
| POST | `/push/devices` `{provider, platform, token, app_version, locale}` (UPSERT; aynı jeton başka kullanıcıdaysa devralınır) | O (ya da girişsiz cihaz) |
| DELETE | `/push/devices/{id}` | sahibi (çıkışta) |
| GET | `/rt/poll?k=<kanal,…>&since=<seq>`: en çok 200 olay, yetkisiz kanal sessizce düşer | O |
| POST | `/rt/token` (Centrifugo bağlantı ve abonelik jetonları; 2. aşama) | O |

Web uçları (`/v1/web/lead`, `/v1/web/deletion-request`, `/v1/admin/site/publish`,
`/v1/admin/lead-file`) aynen kalır, yalnız depolama PostgreSQL'e geçer.

---

## 6. Veri taşıma

### 6.1 Döküm ve içe aktarma

PHP servisi zaten Firestore ve RTDB'yi servis hesabıyla (kuralları atlayarak) okuyabiliyor
(`FirestoreRest`, `RtdbRest`). Bu yüzden taşıma betikleri de PHP CLI olarak, aynı gizli klasörle çalışır:

1. **`bin/fs_export.php`:** Koleksiyonları ve alt koleksiyonları (`hatim_groups/*/parts`,
   `sohbetler/*/mesajlar`, `telsiz/*/talk_requests`, `tracking_links/*/views`, `leads/*/olaylar`)
   sayfalı `runQuery` ile `private/export/<tarih>/<koleksiyon>.ndjson` dosyalarına döker. RTDB için
   `RtdbRest` ile `locations`, `personal_locations`, `guide_assignments`, `tracking_public`,
   `friend_*`, `sos_relay`, `sos_pubs` dökülür (`shallow=true` ile sayfalanır). `roles` dökülmez,
   çünkü users'ta zaten var.
2. **`bin/pg_import.php`:** FK sırasına göre içe aktarır: agencies, files, shops, users (sefer
   FK'leri ikinci geçişte), auth_*, trips, hotels, rooms, users güncelleme, sonra diğerleri.
   - `INSERT … ON CONFLICT (pk) DO UPDATE`: yeniden çalıştırılabilir.
   - Dönüşümler: `''` → NULL; `'all'` → NULL (shops, coupons); `Timestamp` → timestamptz;
     `*_base64` → `files` + diske yazma; `members[]` + `holds{}` → `hatim_members`;
     `uyeler[]`, `adlar{}`, `okundu{}` → `sohbet_uyeleri`; `son_mesaj{}` → iki sütun;
     `arkadasliklar.uyeler[0..1]` → `uye_a`/`uye_b`; `entitlements` plan alanları → `plan` JSONB;
     `mekke_prayer_times` + `medine_prayer_times` → `prayer_times`;
     `users.fcm_token` → `push_devices(provider='fcm')`; `locations/{ag}/{uid}` → `user_locations`.
   - Bozuk kayıt durmaz: `private/export/<tarih>/hatalar.ndjson`'a yazılır, rapor sonunda sayılır.
3. **`bin/pg_verify.php`:** Koleksiyon başına sayım karşılaştırması, örneklem alan eşitliği, FK
   yetimleri (silinmiş sefere bağlı kullanıcı vb.).

**Kesme (cutover) sırası:**
1. `platform_settings/app.maintenance_mode=true`. Yeni sürüm hazırsa `min_build` yükseltilir.
2. Son döküm.
3. İçe aktarma.
4. Doğrulama.
5. API'de PG modu açılır.
6. Yeni APK/IPA yayınlanır.
7. Bakım kapatılır.

Beklenen veri küçük (tek acente, demo ve ilk kullanıcılar); kesme 30 dk'nın altında kalmalı.

### 6.2 Hesapların taşınması

| Hesap türü | Bugün | Taşıma |
|---|---|---|
| Kullanıcı ID + PIN/şifre (PHP kimlik modu, `auth_secrets` var) | bcrypt-HMAC özeti Firestore'da | **Olduğu gibi kopyalanır** (`algo='bcrypt_hmac'`). Biber aynı kaldığı için herkes eski PIN'iyle girer. En temiz yol |
| Firebase kimlik modu (`id<ID>@umrerehberim.app`, rastgele şifre; `auth_secrets` yok) | Özet yalnız Firebase Auth'ta (scrypt) | **Tembel taşıma:** geçiş penceresinde (ör. 60 gün) yerel özeti olmayan kullanıcı girdiğinde API, Firebase Identity Toolkit `signInWithPassword` ile doğrular (`IdentityToolkit` sınıfı var). Başarılıysa özeti yerelde yazar. Pencere bitince kalanların PIN'i personel tarafından sıfırlanır (`/admin/reset-secret`). Alternatif: `firebase auth:export` ile scrypt parametreleri ve `firebase_scrypt` algosu (şemada yer ayrıldı). Ancak PHP'de değiştirilmiş scrypt için düşük düzey scrypt gerekir (`sodium` ext. bunu doğrudan sunmuyor); önerilmez |
| Eski TC = şifre hesapları (`<tc>@umrerehberim.app`) | Firebase Auth | TC'yi bildiğimiz için yeniden özetlemek **teknik olarak mümkün ama yapılmamalı.** TC gizli değildir; zayıf ve kişisel veriden türeyen bir şifre taşınmış olur. Bunun yerine yeni PIN üretilir ve acente üzerinden dağıtılır (`ilk_sifreler`). Bu hesaplar kalmışsa sayısı `bin/pg_verify.php` raporunda çıkar |
| Google / Apple (bireysel) | Firebase Auth sağlayıcısı | `firebase auth:export --format=json` içindeki `providerUserInfo[].rawId` (= Google/Apple `sub`) → `auth_identities(provider, subject, user_id=<eski uid>)`. Kullanıcı bir şey yapmaz; ilk `/auth/google` çağrısında `sub` eşleşir |
| Esnaf (kod + PIN, Firebase e-posta/şifre) | Firebase Auth | Tembel taşıma (yukarıdaki gibi) ya da yeni PIN. Esnaf sayısı az; **yeni PIN önerilir** |
| Kök süper admin | e-posta bootstrap | `bin/root_password.php` ile yeni şifre, `config.php` içinde `root_uid` |

Kullanıcı kimlikleri (uid) korunur: yeni sistemde `users.id` = eski Firebase uid. Böylece
`fr_<a>_<b>`, `dm_<a>_<b>`, `<sefer>_<uid>` gibi bileşik kimlikler ve cihazdaki önbellekler bozulmaz.

---

## 7. Flutter tarafı

### 7.1 Veri katmanını soyutlama

Kodda iyi örnekler var. **Örnek desen:** `mesajlar/data/arkadas_backend.dart` (abstract
`ArkadasBackend`) + `firestore_arkadas_backend.dart`: arkadaş kodu, arkadaşlık ve arkadaş sohbeti.
P4'te yalnız `api_arkadas_backend.dart` eklenir, ekranlar değişmez. Benzerleri:
`arkadas_takibi/data/friend_backend.dart` + `firebase_friend_backend.dart` ve
`sos/mesh/sos_relay_backend.dart`. Aynı desen her özelliğe uygulanır:

```
lib/core/backend/
  backend_config.dart      // BACKEND=firebase|api (AUTH_API'nin genellemesi; dart-define)
  api_client.dart          // dio + AuthInterceptor (401 → /auth/refresh → tekrar), hata eşleme
  session_store.dart       // erişim jetonu bellekte, yenileme jetonu flutter_secure_storage
  realtime_hub.dart        // abstract: watch(kanal) → Stream<RtEvent>; PollingHub, CentrifugoHub
lib/features/<x>/data/
  <x>_repository.dart      // abstract sınıf: Future/Stream dönen yöntemler, model nesneleri
  firebase_<x>_repository.dart  // mevcut kod buraya TAŞINIR (davranış değişmez)
  api_<x>_repository.dart       // yeni
```

- **Akış (stream) taklidi:** `snapshots()` yerine `Stream` döndüren yöntemler,
  `RealtimeHub.watch('agency:<id>')` olaylarında yeniden `GET` yapar. Bu, `StreamController` ve
  `distinct()` ile sarılmış bir "yenile ve yay" döngüsüdür. Ekranlar değişmez, provider'lar aynı
  `Stream`'i dinler.
- **Seçim:** `Provider<XRepository>` kökte `BackendConfig.isApi ? ApiX() : FirebaseX()` ile verilir.
  Aşamalı geçiş özellik özellik yapılır: `BACKEND_API_FEATURES=auth,trips,…` ile karışık mod
  mümkündür. Ancak kimlik API'ye geçtiğinde Firebase okumaları için hâlâ custom token gerekir. Bu
  yüzden **ara dönemde** `/auth/login` hem kendi JWT'sini hem Firebase custom token'ını döner
  (mevcut `CustomTokenMinter`). Özellikler teker teker API'ye taşınır. Sonunda custom token kalkar.
- `firestore_service.dart` ortak dosyası parçalanır: kullanıcılar, seferler, oteller vb. ayrı
  repository'lere ayrılır. Bu adım (P0'da tek elden) paralel çalışmanın önündeki en büyük çakışma
  kaynağını kaldırır.
- `core/utils/firestore_utils.dart` (`Timestamp` dönüşümü) → `core/utils/json_utils.dart` (ISO-8601).

### 7.2 Çevrimdışı önbellek

SharedPreferences anahtarları **aynen korunur**: `cached_user`, `cached_mekke_trip`,
`cached_mekke_hotel`, `cached_mekke_oda`, `cached_mekke_prayer`, `cached_medine_*`,
`cached_currencies`, `cached_notifications`, `last_data_update`. `LocalCacheService` değişmez; bunları
`/me/bootstrap` yanıtından doldurur. Firestore'un kendi çevrimdışı kalıcılığı kaybolur. Bu yüzden:
- Mesaj gönderimi için yerel giden kutusu kurulur (`istemci_id`; tekrar gönderimde sunucu aynı kaydı
  döner).
- Konum noktaları çevrimdışında biriktirilip toplu gönderilir (en çok 20).
- SOS zaten mesh ve relay yoluyla çevrimdışı çalışıyor; yalnız arka uç değişir.

### 7.3 Paketler

| Kalkar | Gelir / kalır |
|---|---|
| `cloud_firestore`, `firebase_auth`, `firebase_database`, `cloud_functions` | `dio` (yakalayıcı, iptal, yeniden deneme). `http` zaten var ama yenileme yakalayıcısı için dio daha az kod ister |
| `firebase_crashlytics` (Firebase'e bağımlı; açık soru) | Kalabilir (FCM projesi duruyor) ya da Sentry/GlitchTip ile değiştirilir |
| | `flutter_secure_storage` (yenileme jetonu) |
| | `centrifuge` (2. aşama) |
| | `firebase_core` + `firebase_messaging` **kalır** (yalnız push) |
| | `google_sign_in` kalır (yalnız `idToken` alınır), `sign_in_with_apple` (iOS) |
| | `livekit_client` kalır (jeton PHP'den) |

`android/app/google-services.json` kalır (FCM için). `firebase_options.dart` sadeleşir.

---

## 8. Aşamalar ve iş paketleri

Her paket kendi dosya kümesine yazar. Ortak dosyalar (`Router.php`, `Db.php`, `api_client.dart`,
`realtime_hub.dart`, `backend_config.dart`, `main.dart`) **yalnız P0'da** ve tek elden yazılır.
Sonraki paketler yeni uç eklemek için `src/Modules/<X>/routes.php` dosyası açar; Router bunları glob
ile bulur. Flutter'da provider kaydı her özelliğin kendi `features/<x>/<x>_providers.dart`
dosyasındadır; `main.dart` bunları tek bir `featureProviders` listesiyle toplar. Bu liste P0'da tüm
özellikler için önceden yazılır. Böylece kimse `main.dart`'a dokunmaz.

Test altyapısı (P0): `tests/run.php` korunur. PG testleri için `UMRE_TEST_DSN` ortam değişkeniyle
gerçek bir PostgreSQL kullanılır (yerel kurulum, Docker ya da GitHub Actions `services: postgres`).
Her test kendi işleminde çalışır ve `ROLLBACK` ile geri alınır. Şema dumanı Node PGlite ile de
çalıştırılabilir (`npx @electric-sql/pglite` betiği, bu belgedeki doğrulama).

| Paket | Kapsam | Sunucu dosyaları | Flutter dosyaları | Kabul ölçütü ve test |
|---|---|---|---|---|
| **P0a: Şema ve DB çekirdeği** (tek ajan, önce) | `001_sema.sql`, `bin/migrate.php`, `src/Db.php`, `src/Http/Router.php` (glob yüklemeli), `config.example.php` DB anahtarları, `Api.php` → Router'a taşıma (mevcut uçlar aynı davranır) | `sql/`, `src/Db.php`, `src/Http/*`, `bin/migrate.php` | – | `migrate.php` boş DB'de iki kez çalışır, ikincisi işlem yapmaz. Mevcut `tests/run.php` geçer. `GET /v1/health` DB'ye ping atar |
| **P0b: Kimlik** (P0a'dan sonra) | `/auth/*`, JWT (ES256), yenileme dönüşümü, `Ctx` + `Policy` temeli, `Lockout` / `Audit` / `Accounts` PG'ye, Google/Apple doğrulama, esnaf girişi, tembel taşıma (`signInWithPassword`), `/me`, `/me/bootstrap` | `src/Auth/*`, `src/Modules/Me/*` | `lib/core/backend/*`, `features/auth/data/*`, `features/splash/*`, `common/services/auth_api_service.dart`, `core/services/session_loader.dart` | Yanlış PIN 5 kez → kilit; başka ağdan giriş açık. Yenileme jetonu tekrar kullanılınca aile iptal. Rol değişince sonraki istek yeni rolle. Google `sub` eşleşmesi. Testler: kilit, yarış (paralel 20 istek), jeton yeniden kullanımı |
| **P0c: Flutter iskelet** (P0b ile paralel) | Repository arayüzleri (tüm özellikler için boş arayüz ve Firebase uygulaması, mevcut kod taşınır), `featureProviders`, `RealtimeHub` + `PollingHub`, `firestore_service.dart`'ın parçalanması | – | `lib/core/backend/realtime_hub.dart`, `features/*/data/*_repository.dart`, `firebase_*_repository.dart`, `main.dart` | `BACKEND=firebase` ile uygulama **bugünkünden farksız** çalışır. `flutter analyze` temiz |
| **P1: Acente çekirdeği** | users yönetimi, agencies, acente girişi, katılım kodları ve talepleri, trips, hotels, rooms, trip_managers, guide_assignments, ilk_sifreler | `src/Modules/{Users,Agencies,Trips,Hotels,Rooms,Katilim}/` | `features/admin/data/api_*`, `features/acente_katilim/data/api_*`, `common/services/auth_account_service.dart`, `guide_assignment_service.dart` | firestore.rules'taki her kullanıcı kuralı için bir Policy testi (rol × işlem matrisi). Rehber yalnız atandığı seferi görür. Misafir personelin `user_tc`/`login_id`'sini görmez |
| **P2: Duyuru ve içerik** | notifications (push kuyruğuna yazma dahil, gönderim P6'da), events, currencies, prayer_times, content, cami, paketler, rehber_mekanlar, site_icerik, platform_settings, files | `src/Modules/{Notifications,Events,Currencies,Content,Cami,Files,Settings}/` | `features/home/data/*`, `features/cami/*`, `features/cuma/*`, `features/haremeyn_canli/*`, `features/rehber/*`, `features/paketler/providers/paket_fiyat_provider.dart` | Ana sayfa (geri sayım, ezan, döviz, duyurular) API ile çalışır, çevrimdışında önbellekten açılır. Açık uçlarda `ETag` ve 304 |
| **P3: Esnaf, finans, kontrol merkezi** | shops, shop_tokens, shop_transactions (sunucuda hesap), coupons, redemptions, point_adjustments, reviews, settlements, risk, agency_messages, audit okuma, reports, deletion_requests, muhasebe, analytics, staff, leads/email_outbox PG'ye | `src/Modules/{Shops,Esnaf,Coupons,Finance,ControlCenter,Muhasebe}/`, `LeadService`, `MailQueue` | `features/esnaf/*`, `features/shops/*`, `features/cuzdan/*`, `features/control_center/**/` | Aynı QR kodu iki kez kullanılamaz (paralel test). Kupon `max_uses` yarışı aşılamaz. İstemcinin gönderdiği indirim yok sayılır. Esnaf 24 saatten sonra iptal edemez |
| **P4: Hatim, mesajlaşma, arkadaşlık** | hatim (al/bırak/bitir/tur işlemleri), sohbetler/mesajlar/okundu, arkadas_kodlari/arkadasliklar, E2E `friend_*` posta kutusu, `rt_events` yazımı | `src/Modules/{Hatim,Sohbet,Arkadas,FriendE2E}/` | `features/hatim/data/*`, `features/mesajlar/data/*`, `features/arkadas_takibi/data/api_friend_backend.dart` | Parça iki kişiye verilemez, bitmiş parça iki kez sayılmaz (paralel test). Mesaj 4 sn içinde karşı ekranda (polling). Arkadaşlık bitince arkadaş sohbetine yazılamaz |
| **P5: Konum, SOS, Aile Takibi, Telsiz, gerçek zaman** | user_locations/history, SOS (relay, pubs, secrets), tracking_links + pub konum, telsiz + LiveKit jetonu PHP'ye, `/rt/poll`, sonra Centrifugo (`/rt/token`, publish) | `src/Modules/{Location,Sos,Tracking,Telsiz,Realtime}/`, `Tracking.php` | `common/services/background_location_service.dart`, `location_firebase_service.dart` → `location_api_service.dart`, `features/sos/data/*`, `features/sos/mesh/api_sos_relay_backend.dart`, `features/aile_takibi/*`, `features/telsiz/*`, `common/services/telsiz_*`, `admin/providers/location_tracking_provider.dart` | Arka plan konumu 15 sn aralıkla ve pil dostu (toplu gönderim). Haritada personel 30 sn içinde görür. SOS açılınca personele push 5 sn içinde. Aynı kişide ikinci aktif SOS yok |
| **P6: Push** | `push_devices`, `/push/devices`, `bin/push_gonder.php` (FCM v1 + `curl_multi`, geçersiz jeton → `disabled_at`), alıcı kümesi SQL'i (`NotificationTopicService.topicsFor` mantığı sunucuda), geçiş döneminde topic'e çift gönderim, iOS APNs anahtarı | `src/Push/*`, `bin/push_gonder.php` | `common/services/firebase_messaging_service.dart`, `notification_topic_service.dart`, `notification_watcher.dart` | Duyuru → misafir telefonu kapalı uygulamada bildirim alır. Çıkış yapınca bildirim gelmez. `UNREGISTERED` jeton otomatik devre dışı |
| **P7: Taşıma ve Firebase kapatma** | `fs_export.php`, `pg_import.php`, `pg_verify.php`, kesme provası (staging), Worker `/token` ve `/purchase` taşınması, `tool/seed.js` → `bin/seed.php`, Firestore/RTDB kuralları `deny all`, Firebase Auth kapatma (tembel taşıma penceresi bitince), web panellerinin API'ye geçişi (ayrı depo) | `bin/fs_export.php`, `bin/pg_*.php`, `bin/seed.php` | `pubspec.yaml` paket temizliği, Firebase repository uygulamalarının silinmesi | Prova: dökümden doğrulamaya kadar hatasız. Sayımlar eşit. Demo hesaplarıyla tüm P0 ekranları geçer. Eski APK bakım ekranı gösterir |

Bağımlılık: P0a → P0b → (P1 ∥ P2 ∥ P3 ∥ P4). P0c, P0b ile paralel yürür. P5, P0b ve P6 iskeletinden
sonra gelir. P6, P2'den sonra başlayabilir. P7 en sonda. P1-P4 en çok 4 ajanla paralel yürüyebilir;
dosya kümeleri çakışmaz.

Kaba süre tahmini (tek kişi, ajan destekli): P0 1 hafta, P1-P4 paralel 1-1,5 hafta, P5-P6 1 hafta,
P7 ve provalar 3-4 gün.

---

## 9. Riskler ve açık sorular

### Riskler
1. **Plesk süreç sınırı:** PHP-FPM işçi sayısı düşükse yoğun polling sunucuyu yorar. Önlemler:
   aralıklar uyarlanır (arka planda sıfır), `/rt/poll` tek indeksli sorgu, yanıt 304 benzeri boş
   döner. Gerçek çözüm Centrifugo.
2. **PostgreSQL bağlantı sayısı:** Her FPM isteği yeni bir bağlantı açar. Plesk paylaşımlı PG'de
   `max_connections` düşük olabilir. Gerekirse PgBouncer (transaction modu) kurulur; yönetilen
   hizmetlerde (Neon, Supabase, Aiven) dahili olarak gelir.
3. **Gerçek zamanlı davranışın kaybı:** Firestore anlık dinlemeye alışmış ekranlarda (mesaj, hatim,
   SOS) gecikme görünür hâle gelir. Push ile uyandırma ve Centrifugo bunu kapatır.
4. **Çevrimdışı yazma:** Firestore'un otomatik kuyruğu kalkar. Mesaj ve konum için yerel giden kutusu
   şart (P4, P5).
5. **Eski sürümler:** Mağazadaki eski APK Firestore'a yazmaya devam eder. `min_build` zorunlu
   güncelleme ve bakım bayrağı kesmeden **önce** yayında olmalı.
6. **Kimlik taşıması:** Firebase kimlik modunda açılmış hesaplar tembel taşıma penceresinde
   girmezse PIN sıfırlama gerekir. Acentelere bilgi verilmeli.
7. **Hatim ve esnaf bütünlüğü:** Kurallardaki karmaşık batch doğrulamaları SQL işlemine taşınırken
   kenar durumlar kaçabilir. Firestore kural testlerinin (`tool/rules-test`) senaryoları PHP testine
   çevrilmeli.
8. **KVKK:** Konum ve TC verisi Türkiye dışında barınırsa (yönetilen PG) yurt dışı aktarım şartları
   devreye girer. Barındırma yerinin seçimi bunu etkiler.
9. **Yedekleme:** Firestore'un yönetilen dayanıklılığı kalkar. Günlük `pg_dump` (şifreli, saha dışı)
   ve WAL/PITR (yönetilen hizmette hazır) gerekir.

### Kullanıcıya sorulacaklar
1. **PostgreSQL nerede?** Plesk sunucusunda yerel PG mi (sürümü? `pdo_pgsql` açık mı?), yoksa
   yönetilen hizmet mi (Neon/Supabase/Aiven; bölge: KVKK için Türkiye ya da AB)?
2. **Alan adı:** API için `api.<alanadi>` alt alan adı ve TLS hazır mı? Şu an `AUTH_API` hangi
   adreste?
3. **Plesk'te SSH ve cron** var mı? Zamanlanmış görev dakikalık çalışabiliyor mu?
4. **Uzun süre çalışan süreç:** Plesk'te Docker eklentisi ya da Node.js eklentisi var mı? Yoksa
   Centrifugo için ayrı küçük bir VPS kabul edilir mi?
5. **PHP sürümü ve eklentiler:** 8.1+, `pdo_pgsql`, `sodium`, argon2 desteği (`PASSWORD_ARGON2ID`),
   `curl` HTTP/2.
6. **iOS planı:** App Store yayını ne zaman? APNs anahtarı (`.p8`) hazır mı? FCM üzerinden mi,
   doğrudan APNs mi?
7. **Huawei (GMS'siz) cihaz** desteği isteniyor mu? İstenirse HMS Push Kit ya da UnifiedPush eklenir.
8. **Crashlytics** kalsın mı (FCM projesi zaten duruyor), yoksa Sentry/GlitchTip mi?
9. **Web panelleri** (`umrerehberim-web`) aynı geçişte mi taşınacak? Panel, aynı API'yi
   `panel_origins` CORS ile kullanmalı.
10. **Telsiz Worker'ı:** `/token` ve `/purchase` PHP'ye taşınsın mı (öneri), yoksa Worker kalıp yeni
    JWT'yi mi doğrulasın?
11. **Esnaf girişi:** Kod + PIN ile mi sürsün, yoksa esnafa da Kullanıcı ID mi verilsin? Mevcut
    esnaf hesaplarına yeni PIN dağıtmak kabul mü?
12. **Rehber PIN sıfırlama:** Rehber kendi hacısının PIN'ini sıfırlayabilsin mi?
13. **Konum geçmişi** tutulsun mu, ne kadar süre (öneri 7 gün)?
14. **Tembel taşıma penceresi** ne kadar olsun (öneri 60 gün)? Sonunda Firebase Auth tamamen
    kapatılacak.
