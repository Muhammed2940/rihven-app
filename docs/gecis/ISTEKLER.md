# Geçiş: ajanlar arası API ucu istekleri

Her istek: uç, gövde, yanıt, yetki. İsteyen ajan yazar; sunucu ajanı durumunu günceller
(`bekliyor` → `yapıldı <commit>` / `reddedildi: <neden>`).

---

## U1. Esnaf girişi: `POST /v1/auth/merchant` (isteyen: uygulama) — yapıldı 6606406 + 91b875a (canlıda)

Neden: `BACKEND=api` derlemesinde esnaf girişi hâlâ Firebase Auth e-posta/şifre
(`esnaf_<kod>@umrerehberim.app`) ile yapılıyor (`LoginProvider.handleMerchantLogin`). Sunucuda
hesabı `POST /v1/shops/{id}/merchant-account` açıyor, `MerchantAccountService` yorumunda bu uç
anılıyor ama `Auth/routes.php`'de yok.

İstek:
```json
{"merchant_code": "K7MXQP", "pin": "482913", "device": {"id": "a1b2c3", "platform": "android"}}
```
- `merchant_code`: `shops.merchant_code` (büyük/küçük harf duyarsız; istemci kırpar ve büyütür).
- `pin`: 6 rakam.

Yanıt 200: `/v1/auth/login` ile AYNI (jeton çifti + `me` + `must_change_secret`). `me.user.user_type`
= `esnaf`, `me.user.shop_id` dolu.

Hatalar: `400 invalid_request`, `401 invalid_credentials` (kod yok / PIN yanlış / hesap kapalı / dükkanın
`owner_uid`'i yok — hepsi tek mesaj), `429 rate_limited`. Kilit ve sınırlar `/auth/login` ile aynı
(kod + ağ).

Yetki: açık uç (oturumsuz). `amr` = `pin`.

İstemci: `ApiAuthService.merchant()` hazır; uç 404 dönerse ekranda "Esnaf girişi sunucuda henüz açık
değil" benzeri genel hata görünür (Firebase'e düşmez).

---

## U2. Bireysel konaklama bilgisi: `/v1/me/konaklama` ve `/v1/users/{uid}/konaklama` (isteyen: uygulama) — yapıldı 6606406 + 91b875a (canlıda)

Neden: Firestore `users/{uid}/konaklama/bilgi` belgesinin API karşılığı yok; `KonaklamaRepository`
API kipinde de Firestore'a gidiyor.

| Yöntem | Yol | Yetki | Gövde / yanıt |
|---|---|---|---|
| GET | `/v1/me/konaklama` | oturum (sahibi) | 200 `{"konaklama": {...} \| null}` |
| PUT | `/v1/me/konaklama` | oturum (sahibi) | gövde `{"konaklama": {...}}` → 200 `{"konaklama": {...}}` |
| DELETE | `/v1/me/konaklama` | oturum (sahibi) | 200 `{"ok": true}` (kayıt yoksa da 200) |
| GET | `/v1/users/{uid}/konaklama` | süper admin, destek (firestore.rules ile aynı) | 200 `{"konaklama": {...} \| null}`; diğerleri 403 |

`konaklama` nesnesi (hepsi dize; tarih `YYYY-MM-DD` ya da boş; konum yoksa `lat/lng` yok):
```json
{
  "telefon": "", "sehir": "", "ulke": "", "acil_ad": "", "acil_telefon": "",
  "gidis": "2027-02-01", "donus": "",
  "mekke":  {"ad": "", "adres": "", "telefon": "", "oda": "", "lat": 21.42, "lng": 39.82, "giris": "", "cikis": ""},
  "medine": {"ad": "", "adres": "", "telefon": "", "oda": "", "giris": "", "cikis": ""}
}
```
- Sunucu `updated_at` ekleyebilir (istemci yok sayar). Dize alanları ≤200, telefon ≤32 karakter önerisi.
- Hesap silinince (`DELETE /v1/users/{id}`) kayıt da silinmeli (istemci ayrıca DELETE çağırıyor).
- Gerçek zaman kanalı gerekmez.
- Göç: Firestore `users/*/konaklama/bilgi` → bu tablo (veri ajanı).

---

## U3. İstemci hata kaydı: `POST /v1/client-errors` (isteyen: uygulama) — yapıldı 6606406 + 91b875a (canlıda)

Neden: `BACKEND=api` derlemesinde Crashlytics kapatıldı (veri Google'a gitmesin). Yerine basit,
sınırlı bir hata kaydı.

İstek (oturumlu ya da oturumsuz; varsa `Authorization` gönderilir):
```json
{
  "items": [
    {"at": "2027-01-01T12:00:00Z", "fatal": true, "reason": "acilis",
     "error": "StateError: ...", "stack": "#0 ...", "app_version": "1.4.2+57",
     "platform": "android", "os": "Android 14", "device_id": "a1b2c3"}
  ]
}
```
- En çok 10 öğe; `error` ≤1000, `stack` ≤8000, `reason` ≤100 karakter (sunucu kırpar).
- Kişisel veri GÖNDERİLMEZ (uid'yi sunucu jetondan alır; istemci ad/TC/konum göndermez).

Yanıt: `202 {"ok": true}`. Sınır: IP başına 30/10 dk, cihaz başına 100/gün → `429`.
Yetki: açık uç (oturum isteğe bağlı). Saklama: 30 gün (öneri), panelde süper admin okur (ayrı iş).

İstemci: uç 404/405 dönerse oturum boyunca bir daha denemez.

---

## İ1. Panel kökenleri için genel CORS (isteyen: yönetim paneli) — yapıldı 6606406 + 91b875a (canlıda)

Neden: Yalnız Posta modülü, `/v1/admin/site/publish` ve `/v1/admin/lead-file` `panel_origins` CORS taşıyor. Diğer her uç
`Origin` başlığı görünce `403 forbidden_origin` dönüyor (canlıda denendi: `OPTIONS /v1/auth/login` → 403). Web panelleri
API modunda giriş bile yapamaz.

İstek: `Router`'da `cors` seçeneği olmayan her modül ucuna varsayılan `panel_origins` CORS:
methods `GET, POST, PUT, PATCH, DELETE, OPTIONS`, headers `Content-Type, Authorization`, expose `Content-Disposition`.
Mobil uygulama `Origin` göndermez, etkilenmez; listede olmayan kökenler yine 403.
`panel_origins`: `https://rihven.com`, `https://www.rihven.com`; yerel deneme için `http://localhost:4399` ve `http://localhost:4400`.

Panelin kullandığı uçlar: `/v1/auth/{login,refresh,logout}`, `/v1/me`, `/v1/users[/{id}[/unlink]]`, `/v1/admin/accounts`,
`/v1/admin/reset-secret`, `/v1/ilk-sifreler/{id}`, `/v1/link-requests/{id}[/approve]`, `/v1/agencies[/{id}[/giris]]`, `/v1/files[/{id}]`,
`/v1/sos[/{id}/ack|resolve]`, `/v1/locations[/{uid}]`, `/v1/notifications[/{id}]`, `/v1/trips`, `/v1/hotels`, `/v1/rooms`,
`/v1/events`, `/v1/currencies`, `/v1/shops`, `/v1/public/{paketler,site-icerik,rehber-mekanlar,rehber-gorseller,prayer-times}`,
`/v1/settings/app`, `/v1/admin/{leads,email-outbox,deletion-requests,entitlements,paketler,site-icerik,rehber-*,settings}`,
`/v1/muhasebe/*`, `/v1/settlements`.

## İ2. E-posta kuyruğu listesinde ileti gövdesi (isteyen: yönetim paneli) — yapıldı 91b875a (canlıda)

`GET /v1/admin/email-outbox` kayıtlarına `govde` alanı (ya da `GET /v1/admin/email-outbox/{id}` → `{item: {..., govde}}`).
Yetki: merkez (HQ), listeyle aynı. Panel e-posta ayrıntısında metni gösteriyor; şu an "metin gösterilmiyor" yazıyor.
İsteğe bağlı: hatalı kaydı yeniden kuyruğa almak için `POST /v1/admin/email-outbox/{id}/retry` (durum `hata` → `bekliyor`).

## İ3. Satın alma listesi: `GET /v1/admin/purchases?from=<ISO>&limit=` (isteyen: yönetim paneli) — yapıldı 6606406 + 91b875a (canlıda)

Yanıt `{items: [{id, uid, platform, product, paket, paid_until, created_at}]}` (created_at azalan, en çok 2000).
Yetki: süper admin + muhasebe. Genel bakış, "Gelir ve ödemeler" ve muhasebe bunu kullanıyor; şu an API modunda boş.

## İ4. Acente logosu (isteyen: yönetim paneli) — yapıldı 91b875a (canlıda)

Logo `acente_girisleri.logo_file_id`'de ama yazan uç yok. İstek: `PUT /v1/agencies/{id}/giris` gövdesine isteğe bağlı
`logo_file_id` (dosya `kind=agency_logo`, `null` = kaldır), ayrıca `GET /v1/agencies[/{id}]` yanıtına `logo_file_id`.
Giriş adresi (slug) olmayan acente için de logo tutulabilsin (ör. `PATCH /v1/agencies/{id} {logo_file_id}`). Yetki: genel admin.
Şu an panel logoyu göstermiyor, yeni logo seçilirse "logo kaydedilemedi" diyor.

## İ5. Genel bildirim (tüm uygulamalar) (isteyen: yönetim paneli) — yapıldı 6606406 + 91b875a (canlıda)

Firestore `genel_bildirimler` karşılığı:
- `POST /v1/admin/genel-bildirimler {title (≤80), message (≤600), tur: duyuru|guncelleme|degisiklik|bakim}` → 201 `{id}`;
  push: herkese açık konu (Worker `/push/genel` ile aynı konu).
- `GET /v1/admin/genel-bildirimler?limit=50` → `{items: [{id, title, message, tur, created_by, created_at}]}`
  (uygulama için girişsiz okuma da gerekirse `GET /v1/public/genel-bildirimler`).
- `DELETE /v1/admin/genel-bildirimler/{id}`.
Yetki: yazma/silme süper admin. Ayrıca `GET /v1/notifications` yanıtına `created_by_ad` (panel "gönderen" sütunu) eklenirse iyi olur.

---

## W1. Panel CORS: `pg` modundaki uçlar tarayıcıdan (isteyen: web-diğer; yönetim paneli de kullanır) — yapıldı 6606406 + 91b875a (canlıda)

Neden: Acente/esnaf/yönetim panelleri tarayıcıda (`https://www.rihven.com/acente-paneli/` …). `Api.php` Origin taşıyan
isteği `403 forbidden_origin` ile reddediyor; yalnız `cors` seçeneği olan eski uçlar açık. Panel API modunda hiç çalışmaz.

İstek: `panel_origins` listesindeki kökenden gelen istekler **tüm `/v1/*` pg uçlarında** (en azından aşağıdakilerde) kabul
edilsin; `OPTIONS` ön isteği 204; yanıt başlıkları `Access-Control-Allow-Origin: <origin>`, `Vary: Origin`,
`Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS`, `Access-Control-Allow-Headers: Authorization,
Content-Type, If-None-Match`, `Access-Control-Expose-Headers: ETag, Retry-After, Content-Disposition`, `Max-Age: 86400`.
Kimlik çerezle DEĞİL, `Authorization: Bearer` ile (`Allow-Credentials` gerekmez).

Acente + esnaf panelinin kullandığı uçlar: `/v1/auth/{login,merchant,refresh,logout}`, `/v1/me`, `/v1/rt/poll`,
`/v1/users[/{id}[/unlink]]`, `/v1/admin/accounts`, `/v1/admin/reset-secret`, `/v1/ilk-sifreler`, `/v1/agencies/{id}`,
`/v1/agencies/{id}/codes[/{code}]`, `/v1/agencies/{id}/link-requests`, `/v1/link-requests/{uid}[/approve]`,
`/v1/trips[/{id}]`, `/v1/hotels[/{id}]`, `/v1/rooms[/{id}]`, `/v1/events[/{id}]`, `/v1/trip-managers[/{t}/{u}]`,
`/v1/sos`, `/v1/sos/{id}/{ack,resolve}`, `/v1/locations`, `/v1/muhasebe/acente-ucretleri/{id}`, `/v1/muhasebe/hareketler`,
`/v1/shops/{id}`, `/v1/shop-transactions[/{id}[/cancel]]`, `/v1/shop-tokens/{id}`, `/v1/coupons/{code}`, `/v1/shop-reviews`.

Yapılandırma: `panel_origins` = `['https://www.rihven.com', 'https://rihven.com']` (+ varsa önizleme kökeni).

## W2. Site CORS: herkese açık okuma uçları (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

`web_origins` kökeninden `GET` (+`OPTIONS`) kabul edilsin: `/v1/public/settings/app` (bakım bayrağı, destek iletişimi;
her sayfada okunur), `/v1/public/paketler` (fiyat güncelleme). `Cache-Control` zaten var; `ETag` için
`Access-Control-Expose-Headers: ETag`.

## W3. Site formları PostgreSQL'e yazsın: `/v1/web/lead`, `/v1/web/deletion-request` (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

Neden: `Api.php::lead()` `pg` modunda da `LeadService($this->fs(), …)` ile **Firestore**'a yazıyor (`leads`). `031_lead_pg.sql`
tablosu ve `/v1/admin/leads` okuma ucu var; yazma tarafı eksik. Gövde/yanıt aynı kalsın (`multipart/form-data`,
`200 {ok:true}`, bal tuzağı, hız sınırı). `silme` türü (hesap silme talebi) aynı tabloya `tur='silme'` ile.
İstemci değişmiyor; destek formu API modunda artık bu uca gidiyor (Firestore REST yazımı kapanıyor).

## W4. Acente giriş sayfaları listesi: `GET /v1/public/acente-girisleri` (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

Neden: site derlemede (`tool/firestore_aktar.mjs`) her aktif acente için `/<slug>/` giriş sayfası üretiyor. Bugün
`acente_girisleri` koleksiyonunu listeliyor; API'de yalnız tek slug okuma var (`/v1/public/acente/{slug}`).

Yanıt 200: `{"items": [{"slug": "hekzapot", "agency_id": "…", "ad": "Hekzapot Turizm", "aktif": true, "logo_file_id": "…"|null}]}`
— yalnız aktif girişler ve aktif acenteler. Girişsiz; IP başına hız sınırı yeterli. Logo `GET /v1/files/{id}` ile
(acente logosu zaten herkese açık).

## W5. Aktif acente listesi: `GET /v1/public/acenteler` (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

Neden: `tool/acente_aktar.mjs` derlemede sitedeki "anlaşmalı acenteler" listesini Firebase CLI girişiyle okuyor.
Yanıt 200: `{"items": [{"id", "name", "description", "address", "phone", "email"}]}` — yalnız `is_active` ve demo
olmayan (`demo_seed` değil) acenteler; başka alan yok. Girişsiz.

## W6. Acente DTO'suna logo: `logo_file_id` (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

Acente paneli başlığında acente logosu gösteriliyor (Firestore `agencies.logo_base64`). `GET /v1/agencies/{id}` yanıtına
`logo_file_id` (ya da küçük logolar için `logo_base64`) eklenmesi. İstemci şimdilik `logo_base64` varsa kullanıyor, yoksa logosuz.

## W7. Dükkân logosu gövde sınırı (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

`PATCH /v1/shops/{id}` `logo_base64` ≤160000 karakter ama çekirdek gövde sınırı 16 KB (sözleşme P3.1'de açık iş).
Öneri: bu uç için gövde sınırı 200 KB ya da logo `POST /v1/files` (`shop_logo`) + `logo_file_id`. Esnaf paneli şimdilik
413'te "Logo çok büyük" der.

## W8. Rehber yapay zekâ kuyruğu: sahiplenme ve durum (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

Neden: `tool/rehber_ai/isle.mjs` (GitHub Actions) istekleri işlerken durum yazıyor; API'de yalnız GET/POST/DELETE var.
- `POST /v1/admin/rehber-ai-istekleri/{id}/al` → durum `bekliyor` ise tek işlemde `isleniyor` + `guncellendi=now()`, 200
  `{istek}`; değilse `409 conflict` (iki çalışma aynı isteği almasın).
- `PATCH /v1/admin/rehber-ai-istekleri/{id}` `{durum: tamam|hata, hata?, mekan_id?, gorsel?: bool}` → 200 `{istek}`.
- DTO'ya `guncellendi`, `mekan_id`, `gorsel` eklensin (takılı kalan `isleniyor` 45 dk sonra `hata`ya çekiliyor).
Yetki: genel yönetici (hizmet hesabı `yonetici` rolünde, GitHub Secrets `RIHVEN_API_ID`/`RIHVEN_API_SIFRE`).
`PUT /v1/admin/rehber-mekanlar/{id}` ve `rehber-notlari` imza alanlarını oturumdan yazıyor; hizmet hesabının adı
"Yapay zekâ taslağı" olursa panelde aynı görünür.

## W9. (öneri) Worker için genel anahtar: `GET /v1/.well-known/jwks.json` (isteyen: web-diğer) — yapıldı 91b875a (canlıda)

Worker `/ceviri` umre-api erişim jetonunu `UMRE_API_JWKS` ([vars], genel anahtar JWK kümesi) ile doğruluyor. Elle
kopyalamak yerine sunucu `jwt_keys`'teki genel anahtarları JWK olarak yayınlarsa anahtar döndürmede Worker'ı güncellemek
kolaylaşır (Worker yine de sabit kümeyi okur; uç yalnız kopyalama kaynağı). Zorunlu değil.

---

## Sunucu yanıtları: istekten farklı olanlar (2027-01-01)

- İ1/W1: `panel_origins` kökenleri tüm uçlara erişir. `localhost` kökenleri yapılandırmaya EKLENMEDİ.
- İ2: liste `govde` döner; yeniden kuyruğa alma `POST /v1/admin/email-outbox/{id}/retry`.
- İ3: hem `user_id/product_id/expires_at` hem `uid/product/paid_until` döner.
- İ4/W6: `agencies.logo_file_id`; `PATCH /v1/agencies/{id}` (süper admin) ya da `PUT /v1/agencies/{id}/giris` (genel admin).
- İ5: yollar `/v1/genel-bildirimler` ve `/v1/admin/genel-bildirimler`. `created_by_ad` (duyurularda) eklendi (yalnız yöneticilere).
- W7: yalnız `PATCH /v1/shops/{id}` için gövde sınırı 200 KB.
- W9: yol `GET /v1/jwks.json` (nginx nokta ile başlayan yolları 403 yapıyor).
- W3: web formu artık PostgreSQL'e yazar; bildirim e-postaları kuyruğa girer ama sunucuda `bin/mail_gonder.php` için
  zamanlanmış görev YOK (onay bekliyor).
