# umre-api: istemci sözleşmesi (PostgreSQL modu, P0b)

Plan: `docs/POSTGRES_GECIS.md` §3 ve §5. Bu belge Flutter istemcisinin (`lib/core/backend/*`) uyacağı
kesin biçimi verir. Burada yazmayan alan **yoktur**; istemci bilinmeyen alanları yok saymalıdır
(sunucu ileride alan ekleyebilir, çıkarmaz).

Sunucu modu `config.php` içindeki `auth_mode` ile seçilir:

| `auth_mode` | `/v1/auth/login` yanıtı | Yeni uçlar (`/auth/refresh`, `/me` …) |
|---|---|---|
| `firebase` (varsayılan, bugünkü) | `{token}`: Firebase custom token | yok (404) |
| `pg` | aşağıdaki jeton çifti (+ geçiş döneminde isteğe bağlı `firebase_token`) | var |

## 1. Genel

- Kök: `https://<api-alanı>/v1`. Yalnız HTTPS (`GET /v1/health` hariç).
- İstek gövdesi: `Content-Type: application/json` (UTF-8, JSON **nesne**). Gövde en çok 16 KB.
- Tarayıcı `Origin` başlığı taşıyan istek reddedilir (`403 forbidden_origin`). Mobil istemci Origin göndermez.
- Kimlik: `Authorization: Bearer <access_token>`.
- Zaman damgaları: ISO-8601, UTC, `Z` sonekli (`2026-12-25T10:15:00Z`). Tarih alanları `YYYY-MM-DD`.
- Kimlikler (`id`, `uid`, `agency_id` …) metindir. Eski Firebase uid'leri korunur.
- Sondaki `/` serbesttir (`/v1/me/` = `/v1/me`).

### 1.1 Hata biçimi

Her hata, 2xx olmayan durum kodu ve şu gövdeyle döner:

```json
{"error": "invalid_credentials", "message": "Kullanıcı ID veya PIN hatalı ya da çok fazla deneme yapıldı; biraz sonra tekrar deneyin."}
```

- `error`: makine kodu (aşağıdaki tablo). İstemci dallanmayı **yalnız buna** göre yapar.
- `message`: Türkçe, kullanıcıya gösterilebilir.
- Ek alanlar olabilir: `429` yanıtında `retry_after` (sn) ve `Retry-After` başlığı.

| HTTP | `error` | Anlamı / istemcinin yapacağı |
|---|---|---|
| 400 | `invalid_request` | Gövde/alan hatalı ya da bilinmeyen alan var |
| 400 | `invalid_secret`, `weak_secret` | change-secret: yeni PIN/şifre kurala uymuyor |
| 400 | `kvkk_required` | Google ile **ilk** giriş: KVKK onayı ile tekrar gönder (bkz. 2.2) |
| 401 | `invalid_credentials` | Giriş başarısız (yanlış ID/PIN, kilit, devre dışı, hepsi aynı mesaj) |
| 401 | `invalid_google_token` | Google kimlik jetonu geçersiz/süresi dolmuş/e-posta doğrulanmamış |
| 401 | `unauthorized` | Bearer yok. Giriş ekranına |
| 401 | `token_expired` | Erişim jetonu süresi doldu → **bir kez** `/auth/refresh`, sonra isteği tekrarla |
| 401 | `invalid_token` | Erişim jetonu bozuk/imza hatalı → bir kez refresh dene, olmazsa çıkış |
| 401 | `token_revoked` | Şifre değişti / tüm oturumlar kapatıldı → refresh dene (o da düşerse çıkış) |
| 401 | `invalid_refresh` | Yenileme jetonu bilinmiyor/süresi dolmuş/iptal → **yerel oturumu sil, giriş ekranı** |
| 401 | `refresh_reused` | Kullanılmış yenileme jetonu tekrar geldi; tüm oturum ailesi iptal edildi → çıkış |
| 401 | `reauth_required` | Yönetim işlemi için oturum çok eski → yeniden giriş |
| 403 | `forbidden` | Yetki yok |
| 403 | `account_disabled` | Hesap devre dışı → çıkış |
| 403 | `wrong_old_secret` | change-secret: mevcut PIN/şifre yanlış |
| 403 | `https_required`, `forbidden_origin` | Yapılandırma hatası |
| 404 | `not_found` | Adres yok |
| 405 | `method_not_allowed` | |
| 409 | `no_secret` | change-secret: hesabın PIN/şifresi yok (Google hesabı) |
| 413 | `payload_too_large` | |
| 415 | `unsupported_media_type` | Content-Type application/json değil |
| 429 | `rate_limited` | `retry_after` sn bekle |
| 500 | `server_error` | |
| 502/503 | `upstream_error`, `db_unavailable`, `not_configured` | Geçici; sonra tekrar dene |

## 2. Kimlik (`/v1/auth/*`)

### 2.0 Jeton çifti (giriş, Google, refresh ortak yanıtı)

```json
{
  "access_token": "eyJhbGciOiJFUzI1NiIs...",
  "token_type": "Bearer",
  "expires_in": 900,
  "refresh_token": "Qm9yYS1yYW5kb20tMzItYmF5dC1iYXNlNjR1cmw",
  "refresh_expires_in": 5184000
}
```

- `access_token`: JWT (ES256), ömür `expires_in` sn (15 dk). İstemci içeriğini **ayrıştırmak zorunda
  değil**; yalnız bellekte tutar. Rol/acente JWT'de yoktur (sunucu her istekte veritabanından okur;
  rol değişikliği anında geçerli).
- `refresh_token`: opak, 43 karakter base64url. **`flutter_secure_storage`**'da saklanır. Her
  `/auth/refresh` çağrısında **yenisi** döner; eskisi o anda geçersizdir. Kayan ömür 60 gün.
- **Tek uçuş (single-flight) zorunlu:** aynı anda yalnız bir refresh isteği. Aynı yenileme jetonuyla
  ikinci istek "yeniden kullanım" sayılır ve **tüm aile iptal edilir** (`refresh_reused`, çıkış).
  Yakalayıcı (interceptor) 401'leri kuyruğa alıp tek refresh'i bekletmeli.
- Yeni jeton kalıcı depoya yazılmadan eski atılmamalı; uygulama refresh yanıtını aldıktan sonra
  yazamadan kapanırsa sonraki açılışta eski jeton `refresh_reused` verir ve kullanıcı yeniden girer
  (kabul edilen kenar durum).

### 2.1 `POST /v1/auth/login`: Kullanıcı ID (ya da TC) + PIN/şifre

İstek:
```json
{"login_id": "5210116", "secret": "482913", "device": {"id": "a1b2c3", "platform": "android"}}
```
- `login_id`: 7 haneli Kullanıcı ID (`^[1-9][0-9]{6}$`) **ya da** 11 haneli TC kimlik no (yalnız
  sunucuda `login_by_tc` açıksa; varsayılan açık). Boşluk kırpma istemcide yapılır.
- `secret`: misafir için 6 haneli PIN, personel için şifre (≤128).
- `device` isteğe bağlı: `id` (`^[A-Za-z0-9_.-]{1,128}$`, kurulum başına sabit rastgele kimlik),
  `platform` ∈ `android|ios|web|diger`.

Yanıt 200: jeton çifti (2.0) + şunlar:
```json
{
  "access_token": "...", "token_type": "Bearer", "expires_in": 900,
  "refresh_token": "...", "refresh_expires_in": 5184000,
  "must_change_secret": false,
  "me": { "...": "GET /v1/me yanıtının aynısı (3.1)" },
  "firebase_token": "eyJ..."
}
```
- `firebase_token` **yalnız geçiş döneminde** ve sunucuda `pg_bridge_firebase` açıksa vardır:
  Firebase'de kalan özellikler için `signInWithCustomToken`. Yoksa alan hiç gelmez.
- Hatalar: `400 invalid_request` (alan eksik), `401 invalid_credentials` (her başarısızlık, kilit
  dahil, tek mesaj), `429 rate_limited`.
- Kilit: aynı (hesap, ağ) çiftinden 15 dk içinde 5 yanlış → o ağdan 15 dk giriş yok. Başka ağdan
  (ör. mobil veri) giriş açıktır. İstemci kilidi ayırt edemez (bilerek).

### 2.2 `POST /v1/auth/google`: bireysel hesap (Google ile giriş)

İstek:
```json
{"id_token": "<GoogleSignIn idToken>", "kvkk_accepted": true, "kvkk_version": "2025-1", "user_name": "Ali Veli", "device": {"id": "a1b2c3", "platform": "android"}}
```
- `id_token`: `google_sign_in` paketinden alınan `idToken` (sunucu `aud`'u yapılandırılmış OAuth istemci
  kimlikleriyle karşılaştırır: Android, iOS ve Web/sunucu istemci kimliği).
- İlk girişte (bu Google hesabı için kayıt yoksa) `kvkk_accepted: true` ve `kvkk_version` **zorunlu**;
  yoksa `400 kvkk_required` döner → KVKK ekranını göster, onaylanınca aynı `id_token` ile (süresi
  dolmadıysa) tekrar gönder. `user_name` isteğe bağlı (yoksa Google'daki ad, o da yoksa "Kullanıcı").
- Var olan hesapta KVKK alanları yok sayılır.
- Google hesabı **asla** aynı e-postalı personel/acente hesabına bağlanmaz; her zaman ayrı bireysel
  hesap (`account_kind=bireysel`, `user_type=misafir`) açılır ya da bulunur.

Yanıt 200: 2.1'deki gibi + `"created": true|false` (yeni hesap açıldı mı).
Hatalar: `401 invalid_google_token`, `400 kvkk_required`, `403 account_disabled` yerine de
`401 invalid_credentials` (devre dışı hesap), `429`, `503 not_configured` (sunucuda Google istemci
kimliği tanımlı değil).

### 2.3 `POST /v1/auth/refresh`

İstek: `{"refresh_token": "..."}`. Bearer **gerekmez** (süresi dolmuş erişim jetonu gönderilebilir,
yok sayılır).

Yanıt 200: yalnız jeton çifti (2.0).
Hatalar: `401 invalid_refresh` (bilinmeyen/süresi dolmuş/iptal; hesap silinmiş ya da devre dışı),
`401 refresh_reused` (aile iptal edildi), `429`.

### 2.4 `POST /v1/auth/logout`

İstek: `{"refresh_token": "...", "all": false}`.
- `all: false` (varsayılan): yalnız bu cihazın oturum ailesi iptal edilir. Bearer gerekmez.
- `all: true`: **Bearer gerekir**; kullanıcının tüm oturumları kapanır, tüm erişim jetonları
  (`token_revoked`) geçersizleşir.
Yanıt 200: `{"ok": true}` (bilinmeyen/zaten iptal jeton için de 200; çıkış her zaman başarılıdır).

### 2.5 `POST /v1/auth/change-secret`

Bearer gerekir. İstek: `{"old_secret": "...", "new_secret": "..."}`.
- PIN hesabı: yeni PIN tam 6 rakam, zayıf değil (`weak_secret`: 123456, 111111, 121212 …).
- Şifre hesabı: 8–128 karakter.
Yanıt 200: `{"ok": true, "relogin": true}`. Tüm oturumlar (bu cihaz dahil) kapanır; istemci yerel
oturumu silip giriş ekranına döner (yeni PIN'le girilir).
Hatalar: `400 invalid_secret|weak_secret`, `403 wrong_old_secret`, `409 no_secret`, `429`.

## 3. Profil (`/v1/me*`)

### 3.1 `GET /v1/me`

```json
{
  "user": {
    "id": "Xy12...", "login_id": "5210116", "user_type": "misafir", "account_kind": "standart",
    "auth_provider": "pin", "agency_id": "demo_agency_hekzapot", "shop_id": null, "rehber_uid": "R1...",
    "user_name": "Mehmet Demir", "user_tc": "30000000328", "user_tel": null, "email": null,
    "cinsiyet": "Erkek", "dogum_tarihi": null, "kvkk_version": null, "kvkk_accepted_at": null,
    "location_consent": false,
    "mekke_seferi_id": "demo_trip_mekke", "medine_seferi_id": "demo_trip_medine",
    "mekke_otel_id": "demo_hotel_mekke", "medine_otel_id": "demo_hotel_medine",
    "mekke_oda_id": "demo_room_mekke_1", "medine_oda_id": "demo_room_medine_1",
    "last_active_at": null, "created_at": "2026-11-24T21:23:11Z"
  },
  "role": "misafir",
  "amr": "pin",
  "is_root": false,
  "agency": {"id": "demo_agency_hekzapot", "name": "Hekzapot Turizm", "is_active": true},
  "trip_manager_of": [],
  "entitlement": null
}
```
- `role`: **etkin rol**. Google/Apple oturumunda (`amr` = `google`/`apple`) her zaman `misafir`; kök
  hesapta `super_admin`. İstemci yetki kararı için `user.user_type` değil **`role`** kullanır.
- `amr` ∈ `pin|password|google|apple`.
- `trip_manager_of`: rehber/personel için atandığı sefer kimlikleri (`trip_managers`).
- `entitlement`: bireysel paket hakkı ya da `null`:
  `{"paket": "aile", "status": "active", "paid_until": "2027-01-10T00:00:00Z", "active": true}`.
- Silinmiş alan yoktur; değeri olmayanlar `null`.

### 3.2 `PATCH /v1/me`

İstek (hepsi isteğe bağlı, en az biri): `{"location_consent": true, "touch": true, "user_name": "Ali"}`
- `location_consent` (bool): herkes.
- `touch: true`: `last_active_at` sunucu zamanına ayarlanır (istemci zamanı kabul edilmez).
- `user_name` (1–80): **yalnız bireysel** hesap; diğerlerinde `403 forbidden`.
- Bilinmeyen alan → `400 invalid_request`.
Yanıt 200: `GET /v1/me` ile aynı.

### 3.3 `GET /v1/me/bootstrap`

`SessionLoader` ve `LocalCacheService` tek çağrıda dolar (önbellek anahtarları aynen kalır:
`cached_user`, `cached_mekke_trip`, `cached_mekke_hotel`, `cached_mekke_oda`, `cached_mekke_prayer`,
`cached_medine_*`, `cached_currencies`, `cached_notifications`, `last_data_update`).

```json
{
  "me": { "...": "3.1 ile aynı" },
  "mekke": {
    "trip":  {"id": "demo_trip_mekke", "agency_id": "...", "name": "Aralık Umresi Mekke", "location": "mekke",
              "start_date": "2026-12-05T00:00:00Z", "end_date": "2026-12-14T00:00:00Z", "note": null},
    "hotel": {"id": "...", "trip_id": "...", "name": "Swissotel Al Maqam", "address": null, "city": "Mekke",
              "phone": null, "lat": 21.42, "lng": 39.82},
    "room":  {"id": "...", "hotel_id": "...", "room_number": "1204", "capacity": 4, "gender": null, "note": null}
  },
  "medine": {"trip": null, "hotel": null, "room": null},
  "prayer_times": {
    "mekke":  {"day": "2026-12-25", "gun": "Perşembe", "hicri": "...", "imsak": "05:21", "gunes": "06:40",
               "ogle": "12:20", "ikindi": "15:28", "aksam": "17:59", "yatsi": "19:29"},
    "medine": null
  },
  "currencies": [{"id": "...", "name": "USD", "value": 3.75, "emoji": "💵", "updated_at": "..."}],
  "notifications": [{"id": "...", "title": "...", "message": "...", "trip_id": null, "created_at": "..."}],
  "settings_app": {"maintenance_mode": false, "min_build": 0},
  "server_time": "2026-12-25T10:15:00Z"
}
```
- `mekke`/`medine` her zaman var; içindeki `trip`/`hotel`/`room` atanmamışsa `null`.
- `prayer_times`: bugünün (Mekke saatiyle, `Asia/Riyadh`) kaydı; yoksa `null` (uygulama zaten
  kendisi hesaplar, bu yalnız elle düzeltme içindir).
- `currencies`, `notifications`: kullanıcının acentesi; acentesizse `[]`. `notifications` en yeni 20,
  yeniden eskiye. Misafir yalnız acente geneli (`trip_id=null`), kendi seferleri ve kendisine yönelik
  duyuruları görür.
- `settings_app`: `platform_settings/app` belgesi (yoksa `{}`).

## 4. Diğer

- `GET /v1/health` → `200 {"ok": true, "version": "…", "db": "ok"}`; veritabanı yanıt vermezse
  `503 {"ok": false, "version": "…", "db": "down"}`. Veritabanı yapılandırılmamışsa `db` alanı yok.
- Eski uçlar (`/v1/track`, `/v1/web/*`, `/v1/admin/site/publish`, `/v1/admin/lead-file`) değişmedi.
  `pg` modunda yönetim uçları (`/admin/site/publish`, `/admin/lead-file`) bu belgedeki erişim jetonunu
  kabul eder.
- `pg` modunda `/v1/admin/accounts` ve `/v1/admin/reset-secret` §7'de (P1). `/v1/admin/migrate` pg modunda yok.

## 5. Erişim jetonu iddiaları (bilgi için; istemci doğrulamaz)

Başlık `{"alg":"ES256","typ":"JWT","kid":"<anahtar>"}`. İddialar: `iss=umre-api`, `aud=rihven-app`,
`sub=<uid>`, `amr`, `gen` (kullanıcı jeton kuşağı), `sid` (oturum ailesi), `auth_time` (ilk giriş,
refresh'te değişmez), `iat`, `exp`, `jti`.

## 6. Gerçek zaman: `GET /v1/rt/poll` (aşama 1, kısa yoklama)

Bearer gerekir. Sorgu: `?k=<kanal,kanal,…>&since=<seq>` (en çok 20 kanal).

```json
{"events": [{"seq": 12, "k": "agency:demo_agency_hekzapot", "tur": "notification.created", "ref_id": "n1"}], "next": 12}
```
- `since` yok ya da `0`: geçmiş **verilmez**; yalnız güncel imleç döner (`events: []`, `next` ≥ 1). Ekran açılınca
  önce veriyi REST'ten çekin, sonra bu imleçle yoklayın.
- `since=N`: `seq > N` olaylar, artan sırada, en çok 200. `next` = son olayın `seq`'i; olay yoksa `next = since`.
  200 olay geldiyse hemen tekrar yoklayın.
- Olay yalnız "yenile" sinyalidir; asıl veri ilgili uçtan çekilir. `tur` örnekleri: `notification.created`,
  `event.updated`, `me.changed` (modüller ekledikçe artar).
- Yetkisiz, bilinmeyen ya da bozuk kanal **sessizce düşer** (hata yok). Şu anki kanallar:
  `user:<kendi uid>`; `agency:<kendi acentesi>` (genel yönetici her acente);
  `trip:<id>` (misafir: kendi mekke/medine seferi; rehber: atandığı sefer; acente admini: kendi acentesinin
  seferleri; genel yönetici: hepsi). `sohbet:`, `hatim:`, `sos:` vb. P4/P5 modülleriyle eklenir.
- Aralık önerisi: mesajlaşma 4 sn, harita 15 sn, diğer 30 sn; uygulama arka plandayken yoklama yok.
  Kullanıcı başına dakikada 240 istek sınırı (`429`).
- Hatalar: `400 invalid_request` (since tamsayı değil, 20'den çok kanal), 401 (jeton), 429.

## P2. Duyuru ve içerik

Yetki kaynağı `firestore.rules`. Liste yanıtları `{items: [...]}`. Kısaltmalar §5 planındaki gibi (S, G, AA, R, M, H, O).
Yazmalar aynı işlemde `rt_events` olayı yazar (tür adları `<kaynak>_<fiil>`): istemci olayda ilgili GET'i yeniden çağırır.

### P2.1 Önbellek (açık okuma uçları)
`/v1/public/*`, `GET /v1/cami/{id}`, `GET /v1/content/{path}`, `GET /v1/settings/{id}`, `GET /v1/files/{id}` yanıtında
`ETag` ve `Cache-Control` (`public, max-age=300`; oturumlu içerikte `private`) vardır. İstemci `If-None-Match: <ETag>`
gönderirse ve içerik değişmediyse **304, gövdesiz** döner (önbellekteki kopyayı kullanın).

### P2.2 Duyurular
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/notifications?agency_id=&trip_id=a,b&limit=(1-100, 20)&cursor=` | G (acente süzgeci isteğe bağlı), AA/R/M kendi acentesi |
| POST | `/v1/notifications` `{agency_id, title, message, trip_id?, target_user_ids?[]}` → `201 {id, items}` | G, AA (sameAgency); R yalnız atandığı `trip_id`, kişi hedefi yok |
| DELETE | `/v1/notifications/{id}` | G, AA |
- Öğe: `{id, agency_id, trip_id, target_user_id, title, message, created_at}`; yeniden eskiye. `next_cursor` null değilse sonraki sayfa.
- Misafir: acente geneli + kendi mekke/medine seferi + kendisine yönelik. Rehber: acentenin duyuruları (başkasına yönelik kişisel hariç).
- POST tek işlemde: kayıt (hedef başına bir satır) + `push_outbox` (`topic` `agency_<id>` / `trip_<id>`, kişiye `user`) + olay
  `notification_created` (`agency:`/`trip:`/`user:` kanalı). Push gönderimi P6 (`bin/push_gonder.php`).
- Başka acentenin kaydı: okuma 403, silme 404. `trip_id` acenteye ait değilse 400. Kullanıcı başına dakikada 30 duyuru.

### P2.3 Etkinlikler
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/events?agency_id=&trip_id=a,b&from=&to=&limit=(≤1000)` | G; AA/M kendi acentesi; R atandığı seferler + acente geneli |
| POST | `/v1/events` `{agency_id, title, date, trip_id?, description?, time?, duration?}` | G, AA; R atandığı sefere |
| PATCH / DELETE | `/v1/events/{id}` (`agency_id` değişmez) | aynı (eski ve yeni kayıt için) |
- `date`, `from` (dahil), `to` (hariç): ISO-8601 (saat dilimiyle) ya da `YYYY-MM-DD` (UTC). `time` `HH:MM`, `duration` dakika (int).
- Öğe: `{id, agency_id, trip_id, title, description, date, time, duration, created_by, created_at, updated_at}`; tarih+saat sıralı.
  Olaylar `event_created|updated|deleted`.

### P2.4 Döviz
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/currencies?agency_id=` | G (süzgeçsiz: hepsi); AA/R/M kendi acentesi |
| POST | `/v1/currencies` `{agency_id, name, value, emoji?}` | G, AA |
| PATCH / DELETE | `/v1/currencies/{id}` (`name`, `value`, `emoji`) | G, AA |
- `value`: sayı ya da `"3,75"`/`"3.75"` metni (≥0, en çok 4 ondalık); yanıtta sayı. Aynı acentede aynı ad → `409 conflict`.

### P2.5 Ezan vakti düzeltmeleri
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/public/prayer-times?city=mekke\|medine&day=YYYY-MM-DD` ya da `&from=&to=` (dahil, ≤400 gün) | H |
| PUT | `/v1/admin/prayer-times` `{items: [{city, day, gun?, hicri?, imsak?, gunes?, ogle?, ikindi?, aksam?, yatsi?}]}` (≤100, upsert) | S |
| DELETE | `/v1/admin/prayer-times/{city}/{day}` (o gün yeniden otomatik hesaplanır) | S |
- Öğe: `{city, day, gun, hicri, imsak…yatsi, manual: true}`. Boş/null vakit = cihazdaki hesap kullanılır (kısmi düzeltme).
  Kanal `content:prayer_times`.

### P2.6 İçerik belgeleri, paketler, rehber, site
| Metot | Yol | Kim |
|---|---|---|
| GET / PUT | `/v1/content/{path}` (`cuma`, `canli`, … `[a-z0-9_-]`); PUT `{data: {...}, merge?: bool}` | O / S |
| GET | `/v1/public/paketler` | H |
| PUT / DELETE | `/v1/admin/paketler/{ucretsiz\|umre\|aile\|full}` (belgenin tamamı: `sira, aktif, ad{tr,en,ar}, fiyat, para(TRY\|USD), maddeler[1-12]`, isteğe bağlı `rozet, sure_metni, sure_gun, kisi, magaza_urun`) | S |
| GET | `/v1/public/rehber-mekanlar`, `/v1/public/rehber-gorseller?mekan_id=` | H |
| PUT / DELETE | `/v1/admin/rehber-mekanlar/{id}` (verilen alanlar: `veri, durum, yeni, sira, gorsel_id, gorsel_kaldir, gorsel_yazar`) | G |
| POST / DELETE | `/v1/admin/rehber-gorseller` `{id, mekan_id, file_id, en, boy}` / `/{id}` | G |
| GET / PUT / DELETE | `/v1/admin/rehber-notlari[/{id}]` `{not}` | G |
| GET / POST / DELETE | `/v1/admin/rehber-ai-istekleri[/{id}]` `{ad, ipucu}` (durum sunucuda `bekliyor`) | G |
| GET | `/v1/public/site-icerik`, `/v1/public/site-icerik/{sayfa}` | H |
| PUT | `/v1/admin/site-icerik/{sayfa}` `{tr?, en?, ar?, not?, istendi?: true}` | G |
| DELETE | `/v1/admin/site-icerik/{sayfa}` | S |
- İmza alanları (`updated_by_uid`, `updated_by_ad`, `updated_at`, `istendi_at`) sunucuda yazılır; istemci gönderirse 400.
- `content:<path>` kanalı oturumlu herkese açık (`content_updated`); paket/rehber/site değişiklikleri de `content:paketler`,
  `content:rehber_mekanlar`, `content:site_icerik` kanallarına olay yazar.

### P2.7 Cami bilgileri
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/cami/{id}` → `{cami_id, bilgi: {...}\|null, updated_by, updated_at}` | H |
| PUT / DELETE | `/v1/cami/{id}` `{cami_adi, lat, lng, vakif_adi, vakif_telefon, vakif_iban, vakif_web, otopark_bilgi, kuran_kursu_bilgi, genclik_bilgi, kutuphane_bilgi, aciklama, ozellikler{≤10}}` | G |
| POST | `/v1/cami/{id}/oneriler` (aynı alanlar; saatte 10) | O |
| GET | `/v1/cami/{id}/oneriler` → `{items: [{id, cami_id, uid, created_at, bilgi}]}` | G |
| POST / DELETE | `/v1/cami-oneriler/{id}/apply` (yayınla + sil, tek işlem) / `/v1/cami-oneriler/{id}` | G |
- Kanal `cami:<id>` (`cami_updated`, `cami_oneri_created` …).

### P2.8 Platform ayarları
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/public/settings/app` → `{id, data, updated_at}` | H |
| GET | `/v1/settings/{id}` | `app` O; `eposta` HQ (G + destek) + S + muhasebe; diğerleri S + muhasebe |
| PUT | `/v1/admin/settings/{id}` `{data, merge?}` (yakın zamanlı giriş: 15 dk) | S |

### P2.9 Dosyalar
| Metot | Yol | Kim |
|---|---|---|
| POST | `/v1/files` (multipart: `kind`, `file`; ≤10 MB) → `201 {file: {id, kind, mime, size_bytes, sha256, width, height, url}}` | `agency_logo`, `rehber_gorsel`: G; `shop_logo`: S, esnaf; `lead_belge`: HQ; `diger`: personel |
| GET | `/v1/files/{id}` (ham bayt, `ETag` = sha256) | logo ve rehber görseli H; diğerleri sahibi ya da HQ (aksi 404) |
| DELETE | `/v1/files/{id}` (kullanımdaysa 409) | sahibi, G |
- Tür sihirli baytlardan belirlenir (JPEG, PNG, WebP; belgede PDF). Diğerleri `415`.

## 7. Acente çekirdeği (P1): kullanıcılar, acenteler, katılım, seferler, oteller, odalar

Tümü `auth_mode = 'pg'`, `Authorization: Bearer` (aksi belirtilmedikçe). Yetki firestore.rules'taki
karşılığıyla aynı; başka acentenin kaydı **404** döner (varlık sızmaz), izinsiz işlem **403**. Liste yanıtları
`{items: [...]}`. Alan adları uygulamanın `toJson` adlarıyla aynı (snake_case); zamanlar ISO-8601 `Z`.
Bilinmeyen gövde alanı → `400 invalid_request`. Her yazma, aynı işlemde `rt_events`'e olay ekler (§6).

### 7.1 Kullanıcılar

Kullanıcı DTO (`user`): §3'teki alanlar + `disabled`, `updated_at`. `dogum_tarihi` **`gg.aa.yyyy`**
(gönderirken `gg.aa.yyyy` ya da `yyyy-aa-gg`). Misafirin kendi acentesinde gördüğü personel (acente_admin,
yonetici, rehber) **süzgeçli** döner: `{id, user_type, user_name, user_tel, agency_id, limited: true}`
(`user_tc`, `login_id`, e-posta yok).

| Uç | Kim | Not |
|---|---|---|
| `GET /v1/users?agency_id=&type=a,b&trip_id=&rehber_uid=&tc=&q=&limit=` | G, D, Mu (hepsi); AA (kendi acentesi, başka `agency_id` → 403); R (yalnız atandığı hacılar) | Misafir/bireysel 403. `trip_id`: mekke ya da medine seferi. `q`: ad (ILIKE) ya da login_id. `limit` ≤ 5000 (varsayılan 2000), ada göre sıralı |
| `GET /v1/users/{id}` | kendisi; G, D, Mu; AA kendi acentesi; R atandığı hacı; misafir kendi acentesindeki personel (süzgeçli) | yoksa/görmüyorsa 404 → `{user}` |
| `PATCH /v1/users/{id}` | aşağıda | → `{user}` |
| `DELETE /v1/users/{id}` | bireysel kendisi; S; G (misafir/acente_admin/rehber); AA (kendi acentesinin misafir/rehberi, bireysel hariç) | Yakın zamanlı giriş (12 sa). Yumuşak silme: oturumlar kapanır, giriş ID'si yeniden kullanılmaz |
| `POST /v1/users/{id}/unlink` | bireyselin kendisi ya da acentesinin admini (+G) | Acentesi ve tüm sefer/otel/oda/rehber atamaları temizlenir. Bireysel değilse `409 not_linked` |
| `POST /v1/me/leave-agency` | bireysel | unlink'in kendisi için kısayolu → `{user}` |

`PATCH` alanları: `user_name, user_tel, user_tc, user_type, cinsiyet, dogum_tarihi, agency_id, rehber_uid,
mekke_/medine_seferi_id, mekke_/medine_otel_id, mekke_/medine_oda_id, email, account_kind, disabled,
location_consent, last_active_at`. `null` alanı temizler.
- Kendi kaydı: herkes `last_active_at: true` (sunucu zamanı); bireysel ek olarak `user_name`, `location_consent`.
- Yönetici dalı: S her şey; G yalnız misafir/acente_admin/rehber (önce ve sonra); AA yalnız kendi acentesinin
  misafir/rehberi (önce ve sonra, acente değişemez). Kimse kendi `user_type/agency_id/account_kind`'ını
  değiştiremez (kök hariç). `account_kind`, `email`, `disabled` yalnız S. `location_consent`'i yalnız kişi verir.
  Kök hesabı yalnız kendisi düzenler.
- `login_id`, `auth_migrated`, `shop_id` yazılamaz (400). Sefer/otel/oda kişinin acentesine ait olmalı; oda,
  verilen otelin odası olmalı; `rehber_uid` aynı acentenin rehberi olmalı (400).
- Acente değişirse verilmeyen atamalar ve rehber bağı temizlenir; rol/acente değişince kişinin erişim jetonu
  geçersizleşir (`401 token_revoked` → istemci yeniler). `disabled: true` oturumları kapatır.
- Aynı TC → `409 tc_exists`.

**Hesap açma** `POST /v1/admin/accounts` (yakın zamanlı giriş, kullanıcı başına günde 200):
`{user_type, agency_id?, user_name?, user_tel?, user_tc?, cinsiyet?, dogum_tarihi?, rehber_uid?}` →
`{uid, login_id, secret, user}`. Kayıt sunucuda **tam olarak** oluşur (istemcinin ayrıca `users` yazması
gerekmez; ardından `PATCH /users/{uid}` ile alan eklemek serbest). Misafire 6 haneli PIN, diğerlerine 10
karakter şifre. Kim neyi açar: S hepsi (`super_admin, yonetici, acente_admin, rehber, misafir, destek, muhasebe`);
G `misafir, acente_admin, rehber` (acenteli); AA kendi acentesine `misafir, rehber`. `super_admin, destek,
muhasebe` acentesiz açılır (`agency_id` yok sayılır); `misafir, acente_admin, rehber` acentesiz `400`.
Esnaf burada açılmaz (P3). Acente yoksa `400 agency_not_found`. `secret` yalnız bu yanıtta döner.

**Gizli bilgi yenileme** `POST /v1/admin/reset-secret {uid}` → `{uid, login_id, secret}`. Yetki hesap açmayla
aynı; kendisi, kök ve bireysel hesap için `403`; bulunamayan da `403`. Kişinin tüm oturumları kapanır.

**İlk şifreler** (hesap açma/yenilemede yazılır, şifreli, 30 gün):
`GET /v1/ilk-sifreler?agency_id=` → `{items: [{user_id, user_name, agency_id, user_type, login_id, sifre,
created_at, expires_at}]}`; `GET /v1/ilk-sifreler/{uid}` (tek kayıt, nesne); `DELETE /v1/ilk-sifreler/{uid}`.
G hepsi; AA yalnız kendi acentesinin misafir/rehber kayıtları.

**Kişi bazlı rehber** (`users.rehber_uid` + `guide_assignments` aynası, sunucu tutar):
`GET /v1/guide-assignments/{rehberUid}` → `{rehber_uid, haci_ids}` (G, AA kendi acentesi, rehberin kendisi);
`PUT` / `DELETE /v1/guide-assignments/{rehberUid}/{haciUid}` (hacının acentesinde sameAgency) → aynı biçim.

### 7.2 Acenteler

| Uç | Kim |
|---|---|
| `GET /v1/agencies` | G, D, Mu hepsi (ada göre); diğerleri yalnız kendi acentesi (acentesizde `[]`) |
| `GET /v1/agencies/{id}` | aynı kural; değilse 404 → `{agency}` |
| `POST /v1/agencies` `{name, description?, phone?, email?, address?, is_active?}` → `201 {agency}` | S |
| `PATCH /v1/agencies/{id}` (aynı alanlar) → `{agency}` | S |
| `DELETE /v1/agencies/{id}` | S; kullanıcısı varsa `409 agency_not_empty` |
| `PUT /v1/agencies/{id}/giris` `{slug, ad, aktif?}` → `{giris}`; `DELETE …/giris` | G; slug başka acentedeyse `409 slug_taken` |
| `GET /v1/public/acente/{slug}` → `{slug, agency_id, ad, logo_file_id}` | girişsiz; pasifse 404 |

Acente DTO: `{id, name, description, phone, email, address, is_active, giris_slug, created_at, updated_at}`.

### 7.3 Acenteye katılım

| Uç | Kim | Not |
|---|---|---|
| `POST /v1/agencies/{id}/codes` `{note?, ttl_seconds?}` → `201 {code}` | sameAgency (G, kendi AA) | Süre 300 sn – 7 gün (varsayılan 24 sa) |
| `GET /v1/agencies/{id}/codes` → `{items}` | sameAgency | Süresi dolmamışlar, yeniden eskiye |
| `DELETE /v1/agencies/{id}/codes/{code}` | sameAgency | |
| `GET /v1/agency-codes/{code}` → `{code, agency_id, agency_name, note, expires_at}` | oturumlu herkes (10 dk'da 30) | Geçersiz/kullanılmış/süresi dolmuş: `404 code_invalid` |
| `POST /v1/link-requests` `{code, lang?}` → `201 {request}` | acentesiz bireysel misafir | Kod AYNI işlemde silinir (tek kullanımlık). Açık talep varsa `409 request_exists`. Profil bilgileri kullanıcı kaydından kopyalanır |
| `GET /v1/link-requests/{uid}` → `{request}` | kendisi ya da talebin acentesi (sameAgency) | yoksa 404 |
| `GET /v1/agencies/{id}/link-requests` → `{items}` | sameAgency | eskiden yeniye |
| `POST /v1/link-requests/{uid}/approve` | sameAgency | `users.agency_id` yazılır, talep silinir (tek işlem). Kullanıcı artık bağlanamazsa talep silinir ve `409 request_stale` |
| `DELETE /v1/link-requests/{uid}` | kendisi (geri çekme) ya da sameAgency (ret) | |

Kod DTO: `{code, agency_id, agency_name, note, created_at, expires_at}`. Talep DTO: `{uid, user_id, agency_id,
agency_name, code, code_note, user_name, email, phone, provider, gender, birth_date, lang, account_created,
created_at}`. Olaylar: `agency:<id>` → `agency_codes_changed`, `link_requests_changed`, `user_created`;
`user:<uid>` → `link_request_changed`, `agency_linked`.

### 7.4 Seferler, oteller, odalar, sefer yöneticileri

Okuma: G hepsi (isteğe bağlı `agency_id`); kendi acentesi (rehber hariç: misafir, AA, esnaf…); rehber yalnız
atandığı seferler, o seferlerin otelleri ve o otellerin odaları. Başka `agency_id` → 403. Yazma: sameAgency
(G her acente, AA kendi; AA `agency_id` vermezse kendi acentesi).

| Uç | Gövde / not |
|---|---|
| `GET /v1/trips?agency_id=` → `{items}` | başlangıç tarihine, sonra ada göre |
| `POST /v1/trips` → `201 {trip}` | `{agency_id?, name, location, start_date?, end_date?, note?}`; bitiş ≥ başlangıç |
| `GET/PATCH/DELETE /v1/trips/{id}` → `{trip}` | acente değişmez. Silmede kişilerin o şehirdeki sefer/otel/oda atamaları ve sefer yöneticileri kalkar |
| `GET /v1/hotels?agency_id=&trip_id=` → `{items}` | ada göre |
| `POST /v1/hotels` → `201 {hotel}` | `{agency_id?, trip_id?, name, address?, city?, phone?, capacity?, lat?, lng?}`; sefer aynı acentenin |
| `GET/PATCH/DELETE /v1/hotels/{id}` | silmede odalar ve kişilerin otel/oda atamaları kalkar |
| `GET /v1/rooms?agency_id=&hotel_id=` → `{items}` | oda numarasına göre |
| `POST /v1/rooms` → `201 {room}` | `{hotel_id, room_number, capacity?, gender?, note?}`; acente otelden gelir |
| `GET/PATCH/DELETE /v1/rooms/{id}` | `hotel_id` aynı acentenin başka oteline taşınabilir |
| `GET /v1/trip-managers?trip_id=&user_id=&agency_id=` → `{items: [{id, trip_id, user_id, agency_id, created_at}]}` | G hepsi; kendi acentesi; rehber yalnız kendi kayıtları |
| `POST /v1/trip-managers {trip_id, user_id}` → `{trip_manager}` | sameAgency; kimlik `<trip>_<user>`, varsa dokunulmaz. Atanan: aynı acentenin acente_admin/rehberi ya da yonetici/super_admin |
| `DELETE /v1/trip-managers/{tripId}/{userId}` | sameAgency |

DTO'lar: `trip {id, agency_id, name, location, start_date, end_date, note, created_at, updated_at}`,
`hotel {id, agency_id, trip_id, name, address, city, phone, capacity, lat, lng, …}`,
`room {id, agency_id, hotel_id, room_number, capacity, gender, note, …}` (`capacity` boşsa 0).
Olaylar: `agency:<id>` ve `trip:<id>` → `trip_updated`, `trip_deleted`, `trip_managers_changed`,
`hotel_updated`, `hotel_deleted`; `agency:<id>` → `room_updated`, `room_deleted`, `user_updated`,
`user_created`, `user_deleted`, `agency_unlinked`; `user:<uid>` → `user_updated`, `guide_assignments_changed`,
`trip_managers_changed`.

## P3. Esnaf, kupon, puan, hak ediş, kontrol merkezi, muhasebe

Tüm para alanları SAR, en çok 2 ondalık (sunucu kuruş tamsayısıyla hesaplar). Firestore'daki `'all'`
(tüm acenteler/dükkanlar) yanıtlarda yine `'all'` döner. Göç: `sql/030_esnaf.sql`, `sql/031_lead_pg.sql`.
Gerçek zaman kanalları: `user:<uid>` (misafirin alışverişi/iptali/değerlendirmesi), `esnaf:<shopId>`
(dükkanın işlemleri ve değerlendirmeleri; esnafın kendisi, süper admin, muhasebe), `agency:<id>` (acente mesajı).

### P3.1 Dükkanlar (`shops`)
| Uç | Kim | Not |
|---|---|---|
| `GET /v1/public/shops` | açık | aktif vitrin; IP başına 120/10 dk; gizli alanlar yok |
| `GET /v1/shops?agency_id=&active=1` | oturum | misafir/yönetici: tümüne açık + kendi acentesi (+ esnafın kendi dükkanı) SQL'de; `agency_id=all` yalnız ortak dükkanlar |
| `POST /v1/shops` | süper admin | 201 `{shop}` |
| `GET/PATCH/DELETE /v1/shops/{id}` | okuma: görebilen; yazma: süper admin, esnaf yalnız `description, working_hours, phone, whatsapp, logo_base64` | silme işlemi olan dükkanda 409 `shop_has_transactions` |
| `PUT /v1/shops/order` `{ids:[…]}` | süper admin | sıra = dizi sırası |
| `POST /v1/shops/{id}/view` | misafir | kişi+dükkan başına 10 dk'da bir sayılır |
| `POST /v1/shops/{id}/merchant-account` `{pin?}` | süper admin | 201 `{uid, merchant_code, pin}`; esnaf `users` satırı + PIN + `owner_uid` tek işlemde; hesap varsa 409 `merchant_exists`; PIN 6 hane, zayıfsa 400 |
| `POST /v1/shops/{id}/merchant-account/reset` `{pin?}` | süper admin | aynı hesap ve kod, yeni PIN; esnafın oturumları kapanır |
| `DELETE /v1/shops/{id}/merchant-account` | süper admin | hesap yumuşak silinir, PIN silinir, `owner_uid` NULL; kod dükkanda kalır |

`commission_percent`, `merchant_code`, `owner_uid` yalnız süper admin, muhasebe ve dükkanın esnafına döner.
Logo base64 ≤160000 karakter; ancak çekirdek gövde sınırı 16 KB olduğu için büyük logo şimdilik yüklenemez (açık iş).

### P3.2 QR kodu, alışveriş, cüzdan, değerlendirme
- `POST /v1/shop-tokens` `{coupon_id?, trip_name?}` → 201 `{token}`: 3 dk geçerli tek kullanımlık kod. Ad kısaltma,
  acente adı ve `points_available` sunucudan. Esnaf açamaz; bireysel hesapta paket gerekir (403). Kupon geçersizse
  409 `coupon_unavailable` + `reason` (`inactive|not_started|expired|exhausted|other_agency|other_shop|already_used`). 30/10 dk.
- `GET /v1/shop-tokens/{id}` → `{token}` (+`expired`): sahibi ve esnaf okur; diğerleri 404 `invalid_code`.
  `DELETE` yalnız sahibi ve kullanılmamışsa (409 `code_used`).
- `POST /v1/shop-transactions` (yalnız esnaf) `{token_id, amount_gross, payment_method: nakit|kart|puan, note?}`
  → 201 `{transaction}`. İndirim, kupon indirimi, net, puan, komisyon **sunucuda** hesaplanır; istemcinin gönderdiği
  bu alanlar kabul edilir ama yok sayılır. Kod satırı `FOR UPDATE` kilitlenir: aynı QR ikinci kez 409 `code_used`;
  süresi geçmiş 409 `code_expired`; başka acentenin dükkanı 403 `shop_not_allowed`; pasif dükkan 409 `shop_inactive`.
  Kupon satırı kilitlenir (`max_uses` aşılamaz) → 409 `coupon_invalid` + `reason`. Puanla ödemede bakiye misafir
  satırı kilitliyken okunur → 409 `insufficient_points`.
  Formül: indirim = brüt × % (aşağı yuvarlanır); kupon yüzdesi BRÜT üzerinden, `max_discount` tavanı, `min_spend` altı 0,
  mağaza indiriminden kalanı aşamaz; puanla ödeme: harcanan = ⌈net / 0,05⌉; diğerlerinde kazanılan = ⌊net⌋ (1 SAR = 1 puan).
- `POST /v1/shop-transactions/{id}/cancel` `{reason, alarm_id?}`: esnaf kendi dükkanında yalnız 24 saat içinde
  (sonra 403 `cancel_window_closed`), süper admin her zaman. İkinci iptal 409 `already_cancelled`. Puanlar iade olur.
- `GET /v1/shop-transactions?shop_id=&guest_uid=&guest_agency_id=&status=ok|iptal&from=&to=&before=&limit=`:
  süper admin/muhasebe süzer (≤5000); esnaf kendi dükkanı (≤1000); acente admini kendi acentesinin misafirleri (≤1000);
  diğerleri yalnız kendi alışverişleri (≤500). `GET /v1/shop-transactions/{id}`.
- `GET /v1/me/wallet` → `{balance, transactions, adjustments, reviews}`; `GET /v1/me/coupons?shop_id=` → `{items}`.
- `POST /v1/shop-reviews` `{tx_id, rating 1–5, comment ≤500, complaint}`: işlem başına bir kez (409 `already_reviewed`),
  iptal edilmiş işlemde 409 `tx_cancelled`. `GET /v1/shop-reviews?shop_id=&guest_uid=`; `DELETE /v1/shop-reviews/{txId}` süper admin.

### P3.3 Kuponlar ve puan hareketleri
- `GET/POST /v1/coupons`, `GET/PATCH/DELETE /v1/coupons/{code}` (yazma süper admin; kod büyük harfe çevrilir, tekrarı 409).
  Esnaf ve kuponun kitlesi tek kuponu okuyabilir. `GET /v1/coupon-redemptions` (süper admin/muhasebe).
- `GET /v1/point-adjustments?guest_uid=`, `POST /v1/point-adjustments` `{guest_uid, points, reason}` (süper admin, yalnız misafir),
  `POST /v1/point-adjustments/bulk` `{guest_uids:[…], points, reason}` (tek işlem, ortak `batch_id`),
  `POST /v1/point-adjustments/{id}/revert`: bir kez (ters kayıt; ikinci deneme 409 `already_reverted`).

### P3.4 Hak ediş (`/v1/settlements`, `/v1/finance/settings`)
- `GET/PUT /v1/finance/settings` `{platform_share_percent}` (yazma süper admin; varsayılan 50).
- `GET /v1/settlements?period=YYYY-MM&shop_id=&status=bekliyor|odendi`; `POST /v1/settlements/generate` `{period}`:
  dönemin (+03:00) geçerli işlemlerinden üretilir: komisyon = net × komisyon %; platform payı = komisyon × pay %.
  Ödenmiş kayıt yeniden üretimde değişmez. `POST /v1/settlements/{id}/paid` (ikinci kez 409), `/revert`.

### P3.5 Kontrol merkezi (`/v1/admin/*`, `/v1/agency-messages`, `/v1/me/deletion-request`)
- Risk: `GET /v1/admin/risk-reviews`, `PUT /v1/admin/risk-reviews/{id}` (süper admin/destek).
- Acente mesajları: `GET/POST /v1/agency-messages?agency_id=`, `POST /v1/agency-messages/broadcast` (merkez),
  `POST /v1/agency-messages/read` `{agency_id}` (her taraf yalnız karşı yönü okundu yapar), `DELETE /v1/agency-messages/{id}`.
- Şikâyetler: `GET /v1/admin/reports?target_id=`, `DELETE /v1/admin/reports?target_id=`, `DELETE /v1/admin/reports/{id}`
  (oluşturma Hatim modülündeki `POST /v1/reports`).
- Silme talebi: `GET/POST/DELETE /v1/me/deletion-request` (sosyal hesapta değil), `GET /v1/admin/deletion-requests`,
  `DELETE /v1/admin/deletion-requests/{uid}`.
- Denetim: `GET /v1/admin/audit-logs?action=&target_type=&target_id=&actor_uid=&before_id=&limit=`, `POST` (personel kendi adına).
- Analiz: `GET /v1/admin/analytics/summary?from=&to=` (süper admin/destek/muhasebe).
- Talepler (site formu): `GET /v1/admin/leads`, `GET/PATCH/DELETE /v1/admin/leads/{id}`, `POST /v1/admin/leads/{id}/olaylar`;
  e-posta kuyruğu `GET/POST /v1/admin/email-outbox` (merkez, 60/saat).
- Personel: `GET /v1/admin/staff`, `PATCH /v1/admin/staff/{uid}` `{user_type: destek|muhasebe|misafir}` (süper admin,
  son 15 dk içinde giriş, kendine değil), `GET /v1/admin/staff/{uid}/changes`.

### P3.6 Muhasebe (`/v1/muhasebe/*`)
- `GET/POST /v1/muhasebe/hareketler?tur=&agency_id=&donem=`, `PATCH/DELETE /v1/muhasebe/hareketler/{id}`:
  süper admin ve muhasebe her şeyi; acente admini yalnız kendi `acente_borcu`/`acente_tahsilati` kayıtlarını görür.
  `acente_borcu` tutarı acentenin ücret planına eşit olmalı (id `acente_<ag>_<dönem>`, tekrarı 409).
  `PATCH` ödeme: yalnız borçta, ödenen yalnız artar ve toplamı aşamaz.
- `GET /v1/muhasebe/acente-ucretleri`, `GET/PUT /v1/muhasebe/acente-ucretleri/{agencyId}` (yazma süper admin).

## P4. Toplu Hatim, mesajlaşma, arkadaşlık, Arkadaş Takibi (E2E)

Göç: `sql/040_p4_hatim_mesaj.sql`. Modüller: `src/Modules/{Hatim,Sohbet,Arkadas,FriendE2E}`. Testler:
`tests/modules/p4_hatim_test.php`, `p4_sohbet_test.php` (mesaj + arkadaşlık), `p4_friend_test.php`.
Zaman alanları ISO-8601 UTC; mesaj zamanı milisaniyeli (`2026-12-25T10:00:00.123Z`), friend davet süresi ms epoch.

### P4.1 Toplu Hatim (`/v1/hatim`)

Okuma: herkese açık grup herkese; acente grubu aynı acenteye; üyeye; genel yönetici ve destek her şeyi.
Esnaf grup açamaz/katılamaz (403). Gerçek zaman: `hatim:<gid>` (`hatim_updated`, `hatim_deleted`; okuyabilen dinler),
`user:<uid>` (`hatim_list`: kendi listem değişti).

- `GET /v1/hatim?scope=mine|public|agency&limit=` → `{items:[grup]}` (en yeni üstte, en çok 100).
- `POST /v1/hatim` `{name, niyet?, unit: cuz|sayfa, is_public, deadline?}` → 201 `{group}`. Aynı kişi 60 sn'de bir (429 `rate_limited`).
- `GET|PATCH|DELETE /v1/hatim/{id}`: düzenleme yalnız sahip (`name, niyet, is_public, deadline` (null: kaldır));
  silme sahip, genel yönetici ya da grubun acente admini.
- `POST /v1/hatim/{id}/join` (açık grup ya da aynı acente; 200 üyeden fazlası 409 `group_full`; ayrıldıktan 30 sn içinde
  409 `rejoin_too_soon`), `/leave` (sahip ayrılamaz: 403 `owner_cannot_leave`), `/kick/{uid}` (sahip ya da genel yönetici;
  üyenin bu turdaki alınmış parçaları boşalır), `/new-round` (yalnız tamamlanmışken; değilse 409 `not_completed`).
- `GET /v1/hatim/{id}/parts?round=` → `{items:[{id:"<tur>_<n>", n, round, uid, name, status: taken|done, taken_at, done_at}]}`.
- `POST /v1/hatim/{id}/parts/{n}/take|release|done`:
  - take: üye olmalı (403 `not_member`), grup etkin (409 `not_active`), kota cüzde 3 / sayfada 20 (409 `quota_exceeded`),
    parça boş (409 `part_taken`). Aynı parçaya paralel istekte yalnız biri 200 alır.
  - release: parça sahibi, grup sahibi ya da genel yönetici; bitmişse 409 `already_done`; parça yoksa 200.
  - done: yalnız parça sahibi (403 `not_yours`), alındıktan en az 60 sn sonra (409 `too_soon`), bir kez (409 `already_done`).
    Son parça grubu `completed` yapar. Bitmiş parça iki kez sayılmaz (satır kilidi + `WHERE status='taken'`).
- `POST /v1/reports` `{type:"hatim_group", target_id, target_name?, target_owner_uid?, reason: uygunsuz|taciz|yaniltici|diger, note?≤300}`
  → 201 `{id}`. Şikayet eden sunucudan; saatte 20. Okuma/kapatma: P3 `/v1/admin/reports`.

Grup: `{id, name, niyet, unit, total, is_public, agency_id, owner_uid, owner_name, members[], member_count, round,
done_count, status: active|completed, holds{uid:adet}, deadline, last_event{type, uid, name, unit, round, at}, created_at,
updated_at, completed_at}`.

### P4.2 Sohbetler (`/v1/sohbetler`)

Kimlikler: grup `ag_<acente>`, birebir `dm_<a>_<b>`, arkadaş `ar_<a>_<b>` (a < b, bayt sırası).
Grup: acentedeki herkes (esnaf hariç) okur/yazar. Birebir: iki üye, ikisi aynı acentede. Arkadaş: iki üye, kabul edilmiş
arkadaşlık; arkadaşlık bitince sohbet okunur, okundu yazılır, kendi mesajı silinir ama yeni mesaj 403 `not_friends`.
Okuyamayan için sohbet yokmuş gibi 404. Gerçek zaman: `sohbet:<id>` (`mesaj_yeni`, `mesaj_silindi`, `okundu`,
`arkadaslik`), `user:<uid>` (`sohbet_guncellendi`, `sohbet_okundu`; birebir/arkadaş listesi). İstemci açık sohbette
`sohbet:<id>` kanalını 4 sn'de bir yoklar.

- `GET /v1/sohbetler?tur=grup|dm|arkadas` → `{items:[sohbet]}` (en yeni üstte).
- `POST /v1/sohbetler` `{tur: grup}` (kendi acentem) | `{tur: dm|arkadas, karsi_uid}` → `{sohbet}` (varsa aynısı).
- `GET /v1/sohbetler/{id}` → `{sohbet}`.
- `GET /v1/sohbetler/{id}/mesajlar?after_seq=&before_seq=&limit≤200` → `{items}` (en yeni üstte).
- `POST /v1/sohbetler/{id}/mesajlar` `{metin≤2000, tur?: yazi|konum, lat?, lng?, onizleme?≤300, istemci_id?}` → 201 `{mesaj}`;
  aynı `istemci_id` yeniden gelirse 200 ve ilk mesaj (çift kayıt yok). Grup yoksa ilk mesajla oluşur. Dakikada 60.
- `DELETE /v1/sohbetler/{id}/mesajlar/{mid}`: kendi mesajı; grup/birebirde acente yetkilisi her mesajı. Düzenleme yok.
- `POST /v1/sohbetler/{id}/okundu` `{seq?}` → `{sohbet}`.

Sohbet: `{id, tur, agency_id, uyeler[], adlar{uid:ad}, son_mesaj{metin, gonderen, seq}, guncellendi, okundu{uid:zaman}
(grupta yalnız benimki), okundu_seq, okunmamis (en çok 100), yazilabilir}`.
Mesaj: `{id, seq, gonderen, gonderen_ad, tur, metin, lat?, lng?, istemci_id?, zaman}`.

### P4.3 Arkadaş kodu ve arkadaşlık (`/v1/arkadas-kodlari`, `/v1/arkadasliklar`)

Esnaf kullanamaz (403). Profilde ad yoksa 400 `name_required`. Kod 8 karakter, alfabe `ABCDEFGHJKMNPQRSTUVWXYZ23456789`.

- `GET /v1/arkadas-kodlari` → `{kod, ad}` (yoksa 404). `POST` `{yenile?}` → kodum (yoksa üretir, ad değiştiyse günceller;
  `yenile: true` eskisini iptal eder, saatte 10). `DELETE`: kodumu siler.
- `GET /v1/arkadas-kodlari/{kod}` → `{kod, uid, ad}` (10 dk'da 60 arama).
- `GET /v1/arkadasliklar` → `{items:[{id:"fr_<a>_<b>", a, b, adlar, isteyen, durum: bekliyor|kabul, olusturuldu, guncellendi}]}`.
- `POST /v1/arkadasliklar` `{kod}` → `{sonuc: gonderildi(201)|kabul_edildi|zaten_arkadas|zaten_gonderildi, arkadaslik}`.
  Karşı taraf bana zaten istek attıysa doğrudan kabul. Kendine istek 400 `self_request`.
- `POST /v1/arkadasliklar/{id}/kabul`: yalnız isteği alan. `DELETE /v1/arkadasliklar/{id}`: iki taraf da (ret, geri çekme,
  arkadaşlıktan çıkma). `DELETE /v1/arkadasliklar`: hepsi (hesap silme).
- Gerçek zaman: `user:<a>`, `user:<b>`, `sohbet:ar_<a>_<b>` kanallarında `arkadaslik`.

### P4.4 Arkadaş Takibi E2E posta kutusu (`/v1/friend/*`)

`database.rules.json` `friend_*` yollarının karşılığı. Sunucu paketleri açamaz (opak base64). Gerçek zaman: `friend:<ben>`
(yalnız kendim; `friend_request`, `friend_key`, `friend_msg`, `friend_link`), `friend_fix:<uid>` (o kişinin bana bağı varsa).

- `POST /v1/friend/invites` `{invite_id, secret(16..64), expires_at(ms, ≤24 sa), code?, name?, pub?}` → 201. Var olan davet/başkasının
  kodu 409. `DELETE /v1/friend/invites/{id}` (kodu da siler).
- `GET /v1/friend/codes/{code}` → `{code, owner, invite, name, pub, secret, expires_at}`; süresi dolmuşsa 404.
- `POST /v1/friend/requests` `{owner_uid, invite_id, secret, name, pub, key_packet}` → 201: sır doğru, süre dolmamış, davet
  kullanılmamış olmalı (yoksa 403); tek işlemde istek + davetin `used_by` + benim bağım + anahtar zarfım. Paralelde tek kullanım.
- `POST /v1/friend/requests/{uid}/accept` `{key_packet}`; `DELETE /v1/friend/requests/{uid}[?as=requester]`.
- `PUT /v1/friend/keys/{uid}` `{p≤700}`: bağımı da yazar; var olan zarfın üzerine yazmak karşılıklılık ister.
- `POST /v1/friend/msgs` `{to, p≤1400, u?}` → 201 `{id}`: benim bağım ve (onun bağı ya da bekleyen isteği ya da `u`) gerekir.
  `DELETE /v1/friend/msgs/{id}`: alıcı (ya da gönderen).
- `PUT|DELETE /v1/friend/fixes/{uid}` (yalnız kendim, `p≤400`); `GET /v1/friend/fixes/{uid}` → `{p, t}` (bağ yoksa 403, yoksa 404).
- `DELETE /v1/friend/links/{uid}`: iki yöndeki bağ ve anahtarlar.
- `GET /v1/friend/inbox` → `{requests:[{requester_uid, name, pub, invite_id, secret, created_at}], keys:[{from_uid, p, updated_at}],
  msgs:[{id, from_uid, p, u, t}]}`.

## P6. Push

Firebase projesi yalnız FCM taşıyıcısı olarak kalır. Uygulama cihaz jetonunu kaydeder; gönderimi sunucu yapar.

- `POST /v1/push/devices {provider: fcm|apns|unifiedpush, platform: android|ios|web, token, app_version?, locale?}` → `{device:{id, provider, platform, app_version, locale, created_at, last_seen_at}}`.
  Aynı `(provider, token)` varsa satır güncellenir, bu kullanıcıya devredilir ve kapalıysa açılır. Kişi başına en yeni 10 cihaz tutulur.
  Saatte 60 istek.
- `DELETE /v1/push/devices/{id}`: sahibi (ya da süper). Çıkışta çağrılır; başkasının cihazı 404.
- Kuyruk: duyuru ve SOS `push_outbox`'a yazar; `bin/push_gonder.php` (her dakika, `--loop 55` ile 2 sn'de bir) gönderir.
  Alıcılar sunucuda seçilir: `agency_<a>` acentenin bireysel olmayan herkesi, `trip_<t>` sefere kayıtlı misafir/esnaf ve
  atanmış rehber, `user` kişinin açık cihazları. Geçiş döneminde (`push.topic_fallback`, varsayılan açık) topic satırı FCM
  konusuna da gider; API kipindeki uygulama konuya abone olmaz.
- FCM mesajında `data` değerleri metindir (`tur`, `ref_id`, `agency_id`, `trip_id`); Android kanalı `tur=sos` ise
  `sos_alert_channel`, değilse `high_importance_channel`. `UNREGISTERED`/geçersiz jeton cihazı kapatır (`disabled_at`).

## P7. Paketler (bireysel paket hakkı ve mağaza satın almaları)

Hak nesnesi: `{uid, paket: umre|aile|full, status: active|pending_approval|expired|revoked, paid_until, source, active,
approved_by, approved_at, updated_at, mekke_start, mekke_end, medine_start, medine_end (YYYY-MM-DD), mekke_hotel, medine_hotel}`.
`GET /v1/me` yanıtındaki `entitlement` da aynı biçimdedir.

- `GET /v1/me/entitlement` → `{entitlement|null}`.
- `POST /v1/entitlements/full-request` (yalnız bireysel, geçerli hak yokken; 30 gün "onay bekliyor") → 201 `{entitlement}`; varsa 409 `entitlement_exists`.
- `DELETE /v1/entitlements/full-request`: yalnız onay bekleyen Full; yoksa 409 `not_pending`.
- `POST /v1/purchases/verify {platform: android|ios, product_id, purchase_token (android) | transaction_id (ios)}` (eski Worker `/purchase`):
  sunucu Google Play / App Store'a sorar. 200 `{paket, paid_until, already}`; ödeme bekliyorsa 202 `{error: pending}`;
  bulunamadı 404; hesap/ürün uyuşmazlığı 403; aynı satın alma başka hesapta 409 `used_by_other`; Full varken 409 `full_exists`;
  mağaza yapılandırılmadıysa 503. Ürünler: `umre_paketi_30g`, `aile_paketi_30g` (30 gün; süresi dolmamış hakkın üstüne eklenir, Aile Umre'yi kapsar).
  Android `obfuscatedAccountId` = sha256(uid) hex; iOS `appAccountToken` = sha256(uid)'nin ilk 16 baytından UUID v4.
- Yönetim (okuma: süper + muhasebe; yazma: süper; hepsi denetim kaydına yazılır):
  `GET /v1/admin/entitlements` → `{items}` (ad ve e-posta dahil), `GET /v1/admin/entitlements/{uid}`,
  `PUT /v1/admin/entitlements/{uid} {paket, days 1-366}` (elle atama),
  `POST /v1/admin/entitlements/{uid}/approve {mekke_start?, mekke_end?, medine_start?, medine_end?, mekke_hotel?, medine_hotel?}`
  (Full onayı; `paid_until` = son çıkış + 2 gün, geçmişse 400 `dates_past`, talep yoksa 404 `package_gone`),
  `POST /v1/admin/entitlements/{uid}/extend {days?=30}`, `DELETE /v1/admin/entitlements/{uid}`.
- Bireysel hesap kendini `DELETE /v1/users/{kendi uid}` ile siler; paket hakkı, push cihazları, Aile Takibi bağlantıları ve son konum da silinir.


## P8. Geçiş boşlukları

**Panel CORS (pg modu):** `config.panel_origins` içindeki kökenler TÜM uçları tarayıcıdan çağırabilir (ön istek 204;
izinli başlıklar `Content-Type, Authorization, If-None-Match`; okunabilir başlıklar `ETag, Retry-After,
Content-Disposition`). Yetki değişmez (Bearer). Diğer kökenler `403 forbidden_origin`.

### P8.1 Esnaf girişi
`POST /v1/auth/merchant` `{merchant_code, pin, device?}` → yanıt `/v1/auth/login` ile aynı (jeton çifti, `me`,
`must_change_secret`). Kod büyük/küçük harf duyarsız. Yanlış kod/PIN, kilit, kapalı hesap: `401 invalid_credentials`;
sınır ve kilit `/auth/login` ile aynı.

### P8.2 Genel bildirim (`genel_bildirimler`)
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/genel-bildirimler?limit=(1-100, 30)` → `{items: [{id, title, message, tur, created_at}]}` (yeni üstte) | H |
| POST | `/v1/genel-bildirimler` `{title≤80, message≤600, tur?: duyuru\|guncelleme\|degisiklik\|bakim}` → `201 {id, item}` | S |
| DELETE | `/v1/genel-bildirimler/{id}` | S |
POST aynı işlemde FCM `genel` konusuna push kuyruğa yazar (`data: {kind: "genel", genel_id, tur}`).

### P8.3 Bireysel konaklama
| Metot | Yol | Kim |
|---|---|---|
| GET | `/v1/me/konaklama` → `{konaklama: {...}\|null}` | O |
| PUT | `/v1/me/konaklama` `{konaklama: {...}}` → `{konaklama}` | O, yalnız bireysel hesap |
| DELETE | `/v1/me/konaklama` (kayıt yoksa da 200) | O |
| GET | `/v1/users/{uid}/konaklama` | kendisi, S, destek |
Alanlar: `telefon(20), sehir(60), ulke(60), acil_ad(60), acil_telefon(20), gidis, donus, mekke, medine`; şehir:
`ad(80), adres(200), telefon(20), oda(10), lat, lng, giris, cikis`. Tarih `YYYY-MM-DD` ya da boş. Eksik metin boş,
eksik konum `null` döner. Bilinmeyen alan 400. Yanıtta `updated_at` vardır.

### P8.4 Mesh sohbet açık anahtarı (RTDB `chat_pubs`)
`PUT /v1/me/chat-pub` `{pub}` (43 karakter base64url), `DELETE /v1/me/chat-pub`, `GET /v1/chat-pubs/{uid}` →
`{uid, pub|null}` (oturumlu herkes).

### P8.5 İstemci hata kaydı
`POST /v1/client-errors` `{items: [{at, fatal, reason, error, stack, app_version, platform, os, device_id}]}` (1-10 öğe,
gövde ≤128 KB) → `202 {ok: true}`. Oturum isteğe bağlı. IP başına 30/10 dk, cihaz başına 100/gün. Alanlar sunucuda
kırpılır (`error` 1000, `stack` 8000, `reason` 100). 30 gün saklanır. `GET /v1/admin/client-errors?limit=` (S).

### P8.6 Satın almalar
`GET /v1/admin/purchases?uid=&limit=` → `{items: [{id, user_id, platform, product_id, order_id, paket, purchased_at,
expires_at, created_at}]}` (S, muhasebe). Ham mağaza yanıtı dönmez.

### P8.7 Push verisi ve hesap silme
- Duyuru push `data` artık `kind: "duyuru", notification_id` de taşır; SOS push `kind: "sos", sos_id`.
- `DELETE /v1/users/{id}` kişisel kayıtları da siler (konaklama, açık anahtarlar, arkadaşlık/paylaşım, konum geçmişi);
  bireysel hesapta ad/telefon/TC/e-posta/doğum tarihi anonimleşir ve kendi mesajları silinir.

### P8.8 Acente giriş sayfası okuma
`GET /v1/agencies/{id}/giris` → `{giris: {slug, agency_id, ad, aktif, ...}|null}` (acenteyi okuyabilen herkes; başka acente 404).

### P8.9 Hesap silme kapsamı ve duyuru göndereni
- `DELETE /v1/users/{id}`: sahip olunan hatim grupları silinir; diğerlerinde üyelik ve alınmış parçalar düşer, bitmiş
  parça ve akış satırında ad `Silinmiş kullanıcı` olur. Acente mesajı, SOS görevlisi, sohbet ve esnaf kayıtlarındaki ad
  da aynı şekilde kaldırılır; kişinin sohbet mesajları ve kişiye özel duyuruları silinir.
- `GET /v1/notifications` yöneticilere her öğede `created_by_ad` (metin ya da null) da döner.
