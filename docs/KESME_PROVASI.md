# Kesme (cutover): Firebase → kendi sunucumuz

Sunucu: AlmaLinux 9 VPS, uygulama `/var/www/umre-api`, API `https://api.rihven.com`, PHP 8.3 + PostgreSQL 16.
Kurulum: `docs/VPS_KURULUM.md`. Plan: `docs/POSTGRES_GECIS.md` §6. Kapsam: `docs/gecis/VERI_KAPSAM.md`.
Bütün komutlar sunucuda, `/var/www/umre-api` klasöründe çalışır.

**Temel ilke:** Kesme bitene ve yeni sürüm herkese ulaşana kadar Firebase'deki veri silinmez. Döküm
araçları Firebase'den yalnız okur. Bir şey ters giderse eski sürüm Firebase ile çalışmaya devam eder.

---

## 0. Ön koşullar

| Ne | Nasıl doğrulanır |
|---|---|
| `GET https://api.rihven.com/v1/health` → `db: ok` | curl |
| `private/config.php`: `db_dsn`, `db_user`, `db_pass`, `pepper`, `jwt_keys`, `root_uid`, `auth_mode=pg` | `sudo -u nginx php bin/migrate.php --status` |
| `private/service-account.json` (döküm ve FCM) | `sudo -u nginx php bin/fs_kapsam.php` → `KAPSAM TAM` |
| `src/Auth/PgAccounts.php` `firebase_scrypt` doğruluyor | `grep FirebaseScrypt src/Auth/PgAccounts.php` |
| Cron: `push_gonder`, `cleanup`, gece `pg_dump` | `/etc/cron.d/umre-api` |

Auth dökümü için `firebase` CLI **gerekmez**: `bin/fs_export.php` hesapları, şifre özetlerini ve özet
parametrelerini servis hesabıyla kendisi alır. `private/` (döküm, anahtarlar, `config.php`) git'e ve pakete
girmez. Döküm kişisel veri ve şifre özeti içerir; sunucudan dışarı çıkarılmaz.

---

## 1. Prova (canlı `umre` veritabanına dokunmaz)

```sh
bash bin/kesme.sh prova
```

Sırayla: kapsam denetimi → döküm → `umre_prova` silinip kurulur → göç → içe aktarma → doğrulama → yeni PIN
alacakların listesi. `--dsn` verilen aktarımda görseller döküm klasörünün içine yazılır, canlının `files/`
deposuna ve `firebase_scrypt.json`'a dokunulmaz.

1 Ocak 2027 provası: döküm ≈100 sn, içe aktarma + doğrulama ≈30 sn, kapsam denetimi birkaç dakika.
İçe aktarma 0 hata, `DOĞRULAMA GEÇTİ`, atlanan alan 0, yeni PIN alacak hesap 0.

Giden kuyruklar: taşınan bekleyen e-postalar `hata` durumunda arşive girer, push kuyruğuna hiç satır
yazılmaz (`VERI_KAPSAM.md` › Giden kuyruklar). Aktarımdan sonra denetim (ikisi de 0 olmalı; `uzerine`
modunda yeni sistemde oluşan gerçek bekleyenler görünebilir):
```sh
sudo -u postgres psql -d umre -Atc "select (select count(*) from email_outbox where durum='bekliyor'), (select count(*) from push_outbox where status in ('bekliyor','hata'))"
```

Prova raporunda bakılacaklar:
- `import_rapor.json` › `tables`: her tabloda `error` 0. Hatalar `hatalar.ndjson`'da kaynak belgesiyle durur.
- `skipped_fields`: boş olmalı. Doluysa `src/Migration/Plan.php` eşlemesine eklenir, prova tekrarlanır.
- `warnings` › `yetim_atlandi:*` ve `yetim_referans:*`: silinmiş kayıtlara bağlı veri
  (`VERI_KAPSAM.md` ile karşılaştırın).
- Uygulama provası: giriş, ana sayfa, duyuru, SOS, Aile Takibi, Telsiz, Kontrol Merkezi.

---

## 2. Kesme günü

Önceden: yeni sürümün derleme numarası artırılmış ve mağazaya incelemeye gönderilmiş olur
(`BACKEND=api`, `API_BASE=https://api.rihven.com`).

| # | Adım | Komut / yer | Not |
|---|---|---|---|
| 1 | **Bakım aç (Firebase)** | Eski sürümde Kontrol Merkezi › Platform Ayarları › Bakım modu | Eski uygulamalar yazmayı bırakır; döküm tutarlı olur |
| 2-5 | **Tek komut** | `bash bin/kesme.sh sifirla` | Döküm, prova, `KESME` onayı, canlı yedek, `umre` sıfırlanıp yeniden kurulur, aktarım, doğrulama |
| 6 | PIN gerekiyorsa | `sudo -u nginx php bin/pin_uret.php --yaz` | Liste boşsa gerekmez |
| 7 | Bakım (yeni sistem) kapalı | Yeni sürümün Kontrol Merkezi | |
| 8 | Duman testi | Kök hesabın **eski şifresiyle** giriş, Google ile giriş, duyuru → push, SOS, Telsiz, Aile Takibi | Kök şifresi çalışmazsa: `sudo -u nginx php bin/sifre_belirle.php` |
| 9 | Yeni sürüm yayında | Mağazada "yayınla" | |
| 10 | **Eski sürümü zorunlu güncelle (Firebase)** | `platform_settings/app`: `min_build`, `update_url`, bakım kapalı | Duman testinden **sonra** |
| 11 | Hukuki metinler | Veritabanı yeri: kendi sunucumuz (Bursa) | `docs/HUKUKI_INCELEME.md` |
| 12 | Döküm temizliği | `private/export/kesme-*` şifreli arşive alınır ya da silinir | Kişisel veri |

**`sifirla` mı `uzerine` mi?** Canlı `umre` şu an daha önceki bir prova aktarımının verisini içeriyor (o
sırada `pg_import --dsn`'i yok sayıyordu). `sifirla` temiz başlar. `umre`de kesmeden önce gerçek kullanıcı
verisi oluştuysa `bash bin/kesme.sh uzerine` kullanılır: upsert yapar, ama Firebase'de sonradan silinmiş
kayıtlar kalır. İki modda da önce `/var/lib/pgsql/yedek/kesme-oncesi-*.dump` alınır.

Yedekten geri dönmek:
```sh
sudo -u postgres dropdb --force umre && sudo -u postgres createdb -O umre -E UTF8 -T template0 umre
sudo -u postgres pg_restore -d umre /var/lib/pgsql/yedek/kesme-oncesi-<damga>.dump
```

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
bash bin/kesme.sh prova|sifirla|uzerine
sudo -u nginx php bin/fs_kapsam.php [--json=DOSYA]
sudo -u nginx php bin/fs_export.php [--out=DIR]
sudo -u nginx php bin/migrate.php [--status] [--dsn=...]
sudo -u nginx php bin/pg_import.php --dir=DIR [--dry-run] [--dsn=...]
sudo -u nginx php bin/pg_verify.php --dir=DIR [--dsn=...]
sudo -u nginx php bin/pin_uret.php [--yaz] [--acente=ID] [--dsn=...]
```

Seçenekler `--ad=deger` biçimindedir; tanınmayan seçenek verilirse betik hiçbir şey yapmadan durur.
