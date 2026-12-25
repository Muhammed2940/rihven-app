# Kesme (cutover) provası: Firebase → kendi sunucumuz

Bu belge, Plesk sunucusu alındığında Firebase'den PHP API + PostgreSQL'e geçişin adım adım
uygulamasıdır. Plan: `docs/POSTGRES_GECIS.md` §6. Sunucu kurulumu: `server/umre-api/PLESK_KURULUM.md`.
Durum listesi: `docs/YAYINA_HAZIRLIK.md`.

**Temel ilke:** Kesme bitene ve yeni sürüm herkese ulaşana kadar Firebase'e dokunulmaz. Kurallar, Auth
ve veriler olduğu gibi kalır. Bir şey ters giderse eski sürüm Firebase ile çalışmaya devam eder (bkz. "Geri dönüş").

---

## 0. Ön koşullar (bir kez)

| Ne | Nasıl doğrulanır |
|---|---|
| Plesk'te `api.<alan-adi>`, SSL, PHP 8.1+ (`pdo_pgsql`, `openssl`, `sodium`, `mbstring`, `curl`) | `GET https://api.<alan-adi>/umre-api/v1/health` → `{"ok":true}` |
| PostgreSQL 14+ ve `config.php`: `db_dsn`, `db_user`, `db_pass`, `pepper`, `jwt_keys` | `php bin/migrate.php --status` |
| Firebase servis hesabı `private/service-account.json` (döküm ve FCM için) | `php bin/fs_export.php --out=private/export/deneme` hatasız biter |
| `config.php` → `'push' => ['fcm_project' => 'umrerehberim-cc99e']` | `php bin/push_gonder.php` hata vermez |
| Zamanlanmış görevler: `bin/push_gonder.php --loop 55` her dakika, `bin/cleanup.php` saatlik | Plesk › Zamanlanmış Görevler |
| Mağaza doğrulaması (isteğe bağlı): `config.php` → `store` (Play hizmet hesabı, App Store anahtarı) | `POST /v1/purchases/verify` 503 dönmez |
| Firebase Auth dökümü için `firebase` CLI ve proje yetkisi | `firebase projects:list` |

`private/` klasörü (döküm, anahtarlar, `config.php`) **git'e ve pakete girmez.** Döküm kişisel veri içerir;
kesme bitince sunucudan silinir ya da şifreli arşive alınır.

---

## 1. Prova (kesmeden önce en az bir kez; canlı veriye dokunmaz)

Boş bir prova veritabanında (`umre_prova`) yapılır. Komutlar `server/umre-api` klasöründe çalışır.

```sh
php bin/migrate.php --dsn="pgsql:host=...;dbname=umre_prova" --user=...
php bin/fs_export.php --out=private/export/prova
firebase auth:export private/export/prova/firebase_auth.json --format=json --project umrerehberim-cc99e
php bin/pg_import.php --dir=private/export/prova --dry-run   # her şeyi dener, geri alır
php bin/pg_import.php --dir=private/export/prova
php bin/pg_verify.php --dir=private/export/prova
php bin/pin_uret.php                                         # yalnız listeler
```

Prova raporunda bakılacaklar:
- `import_rapor.json` › `tables`: her tabloda `error` 0 olmalı. Hatalar `hatalar.ndjson`'da kaynak belgesiyle durur.
- `skipped_fields`: Firestore'da olup PostgreSQL'de sütunu olmayan alanlar. Önemli bir alan atlanıyorsa
  (ör. ad, tarih) `src/Migration/Plan.php` eşlemesine eklenir, prova tekrarlanır.
- `warnings` › `yetim_referans:*`: silinmiş sefer, otel ya da kullanıcıya bağlı kayıtlar. Bu bağlantılar boşaltıldı.
  Sayılar makulse sorun yok.
- `pg_verify` çıktısı `DOĞRULAMA GEÇTİ` olmalı. `şifresi taşınmayan hesap` sayısı, kesmede yeni PIN alacak
  kişi sayısıdır.
- Uygulama provası: `sunucu.env.json` prova sunucusunu göstersin, `.\derle.ps1 -Sunucu` ile APK derlenip
  bir test telefonuna kurulur (`adb install -r`). Giriş, ana sayfa, duyuru, SOS, Aile Takibi, Telsiz ve
  Kontrol Merkezi tek tek denenir.

Prova bitince süresi ölçülür. Beklenen veri küçük olduğundan kesmenin 30 dakikanın altında kalması gerekir.

---

## 2. Kesme günü

Önceden: yeni sürümün derleme numarası (`pubspec.yaml` `+N` ve `kAppBuildNumber`) bir artırılmış ve
mağazaya **incelemeye** gönderilmiş olur. Mağaza derlemesinde `MAGAZA_ENV_JSON` içinde
`"BACKEND": "api"` ve `"API_BASE": "https://api.<alan-adi>/umre-api"` bulunur. Codemagic bunu kontrol eder.

| # | Adım | Komut / yer | Not |
|---|---|---|---|
| 1 | **Bakım aç (Firebase)** | Eski sürümün Kontrol Merkezi › Platform Ayarları › Bakım modu: açık, mesaj yazılır | Eski uygulamalar yazmayı bırakır; döküm tutarlı olur |
| 2 | Son döküm | `php bin/fs_export.php --out=private/export/kesme` + `firebase auth:export …/kesme/firebase_auth.json --format=json` | |
| 3 | İçe aktarma | `php bin/migrate.php` → `php bin/pg_import.php --dir=private/export/kesme` | Çıkış kodu 0 olmalı (3 = satır hatası, rapora bak) |
| 4 | Doğrulama | `php bin/pg_verify.php --dir=private/export/kesme` | `DOĞRULAMA GEÇTİ` |
| 4b | Yeni PIN'ler | `php bin/pin_uret.php --yaz` | PIN'ler şifreli `ilk_sifreler`'de. Acente admini uygulamada **Yönetici Paneli › İlk Şifreler** ekranından görür, kişiye iletir, "İletildi" ile kaldırır (merkez: Kontrol Merkezi › İlk Şifreler). İlk girişte değiştirmek zorunlu |
| 5 | PG modunu aç | `config.php`: `'auth_mode' => 'pg'`, `'root_uid' => '<kök users.id>'` | `GET /v1/health` → `db: ok` |
| 6 | Bakım (yeni sistem) kapalı | `PUT /v1/admin/settings/app` ya da yeni sürümün Kontrol Merkezi | Yeni uygulama `/v1/public/settings/app` okur |
| 7 | Yeni sürüm yayında | Mağazada "yayınla"; APK dağıtımı için `.\derle.ps1 -Sunucu` | |
| 8 | **Eski sürümü zorunlu güncelle (Firebase)** | Firebase'deki `platform_settings/app`: `min_build` = yeni derleme numarası, `update_url` = mağaza bağlantısı, bakım kapalı | Eski uygulama "Güncelleme gerekli" ekranında kalır, kimse eski veriye yazamaz |
| 9 | Duman testi | Giriş (PIN, Google), duyuru gönder → push gelir, SOS → acente bildirimi, Telsiz, Aile Takibi bağlantısı | |
| 10 | Hukuki metinler | Gizlilik politikası ve aydınlatma metninde veritabanı yeri "Hekzapot sunucuları, [ülke]" olarak güncellenir; yurt dışı aktarım listesinden Firebase veritabanı çıkar (FCM, LiveKit, Google/Apple girişi, Crashlytics kalır). Mağaza veri formları da aynı | `docs/HUKUKI_INCELEME.md` C1, D5 |

Adım 8'den sonra Firebase'e yazan istemci kalmaz. Firebase verisi o anki haliyle arşivdir.

---

## 3. Geri dönüş (adım 7'den önce)

Yeni sistemde ciddi bir sorun çıkarsa:
1. Firebase'deki `platform_settings/app` bakım modunu kapatın (adım 1'i geri alın).
2. Eski sürüm Firebase ile kaldığı yerden çalışır, veri kaybı olmaz (kesme sırasında bakım açıktı).
3. Mağazadaki yeni sürüm yayınlanmaz. Sorun giderilince kesme baştan yapılır
   (`pg_import` yeniden çalıştırılabilir, `migrate.php` iki kez zararsızdır).

Adım 8'den sonra geri dönüş, `min_build` değerini eski numaraya çekmektir. Ama o arada yeni sistemde
oluşan veri Firebase'e geri taşınmaz. Bu yüzden duman testi adım 8'den **önce** yapılır.

---

## 4. Firebase'in kapatılması (EN SON, ayrı gün)

Yeni sürüm herkese ulaşıp en az 2 hafta sorunsuz çalıştıktan sonra:
1. Firestore ve RTDB kuralları `allow read, write: if false;` (veri arşiv olarak kalır; silinmez).
2. Firebase Auth: e-posta/şifre girişi kapatılır. Google/Apple girişi artık sunucuda (`/v1/auth/google`).
3. **FCM kalır:** push bildirimleri Firebase Cloud Messaging ile gider (`push.fcm_project`). Proje silinmez.
4. Kod temizliği (ayrı sürüm): `cloud_firestore`, `firebase_database`, `firebase_auth` bağımlılıkları ve
   `firebase_*`/`firestore_*` uygulamaları kaldırılır. `firebase_core` ve `firebase_messaging` kalır.
   Önce `test/p7_api_firebase_tarama_test.dart` izinli listesi boşaltılır.

---

## Komut özeti

```sh
php bin/migrate.php [--status]
php bin/fs_export.php [--out=DIR]
php bin/pg_import.php --dir=DIR [--dry-run]
php bin/pg_verify.php --dir=DIR
php bin/pin_uret.php [--yaz] [--acente=ID]
php bin/seed.php [--reset]            # yalnız demo/prova veritabanında
```
