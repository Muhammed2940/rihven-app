# Mağaza yayını: Google Play ve App Store

Paket kimliği iki mağazada aynı: `com.hekzapot.umrerehberim`.
Sürüm `pubspec.yaml` (`version: 1.0.0+N`) ve `kAppBuildNumber` ile birlikte yönetilir:
her yüklemeden önce `.\tool\surum_artir.ps1` çalıştırılır.

## Hazır olanlar (kodda)

| Konu | Durum |
|---|---|
| Android yükleme anahtarı | `C:\dev\umrerehberim-gizli\umrerehberim-upload.jks` (git dışında). Şifre `android/key.properties` ve aynı klasördeki `key.properties.yedek` dosyasında. **Klasörü şifreli bir yere yedekleyin.** |
| Google ile giriş (Android) | Yükleme anahtarının SHA-1/SHA-256 değerleri Firebase'e eklendi, `google-services.json` güncellendi. |
| Android AAB | `.\magaza_derle.ps1` (bilgisayarda) ya da Codemagic `android-play` akışı |
| iOS projesi | `ios/` oluşturuldu: iOS 15+, izin metinleri, arka plan modları (ses, konum, bildirim), push yetkisi, Google girişi URL şeması, `permission_handler` izin ayarları (`Podfile`) |
| Firebase iOS | iOS uygulaması Firebase'e kaydedildi, `firebase_options.dart` iOS değerleri eklendi |
| iOS derleme | Codemagic `ios-appstore` akışı (Mac gerekmez), TestFlight'a yükler |
| Telsiz anahtarı | Mağaza paketine LiveKit gizli anahtarı **giremez** (derleme betikleri durdurur). Token sunucusu: `server/telsiz-token-worker` |
| Apple kuralı 4.8 | iOS'ta Google ile giriş şimdilik gizli. "Apple ile giriş" eklenince açılacak. |

## Sizin yapacaklarınız

### 1. Telsiz token sunucusu (iki mağaza için gerekli)
`server/telsiz-token-worker/README.md`. Cloudflare hesabı + 4 komut. Çıkan adres `magaza.env.json`'a yazılır.

### 2. Gizlilik ve hesap silme sayfaları (iki mağaza zorunlu tutuyor)
Web sitesinde hazır: `/yasal/gizlilik/`, `/yasal/kvkk/`, `/hesap-silme/`. Site henüz yayında değil
(`umrerehberim-web/site/src/config.ts` → `ALAN`). Alan adı bağlanıp site yayınlanınca bu
adresler mağaza formlarına girilir.

### 3. Google Play Console
1. **Uygulama oluştur**: ad "Umre Rehberim", paket `com.hekzapot.umrerehberim`.
2. **Play App Signing** açık kalsın (varsayılan). İlk AAB yüklenince *Kurulum → Uygulama imzalama*
   sayfasındaki **uygulama imzalama anahtarı SHA-1/SHA-256** Firebase'e eklenmeli, yoksa
   mağazadan inen uygulamada Google ile giriş çalışmaz:
   `firebase apps:android:sha:create 1:1067107936961:android:30ece9897e1fd7918e0240 <SHA>`
   (bana SHA'yı verin, ekleyeyim).
3. **Beyanlar** (Uygulama içeriği):
   - *Arka planda konum*: Aile takibi ve rehberin grubu bulması. Kısa bir ekran videosu isteniyor.
   - *Ön plan hizmeti türleri*: mikrofon (telsiz yayını), medya oynatma (telsiz dinleme, Kur'an),
     konum (konum paylaşımı).
   - *Veri güvenliği*: konum, ad, telefon, kullanıcı kimliği; şifreli aktarım; hesap silme var.
   - *Hedef kitle*: 18+. *Reklam*: yok.
4. İlk yükleme **iç test** kanalına (Codemagic taslak olarak gönderir).
5. Codemagic'in yükleyebilmesi için: Google Cloud'da bir hizmet hesabı açılır, JSON anahtarı
   indirilir. Play Console → *Kullanıcılar ve izinler*'de bu hesaba "Sürüm yöneticisi" verilir.
   JSON, Codemagic'te `google_play` grubuna `GCLOUD_SERVICE_ACCOUNT_CREDENTIALS` olarak girilir.

### 4. Apple
1. **App Store Connect → Uygulamalar → Yeni**: paket `com.hekzapot.umrerehberim`
   (Certificates, Identifiers & Profiles'ta App ID yoksa önce orada oluşturulur).
   App ID yetenekleri: **Push Notifications** açık.
2. **APNs anahtarı** (bildirimler için): Developer → Keys → "+" → Apple Push Notifications
   service. `.p8` dosyası Firebase Console → Proje ayarları → Cloud Messaging → Apple uygulaması
   bölümüne yüklenir. (Key ID ve Team ID istenir.)
3. **App Store Connect API anahtarı** (Codemagic için): Users and Access → Integrations →
   App Store Connect API → "+" (rol: App Manager). `.p8`, Key ID ve Issuer ID Codemagic'e girilir.

### 5. Codemagic (codemagic.com, GitHub ile giriş)
1. `Muhammed2940/umrerehberim` deposunu ekleyin; yapılandırma `codemagic.yaml`'dan okunur.
2. Team settings:
   - *Integrations → App Store Connect*: adı **umre_asc**, 4. adımdaki API anahtarı.
   - *Code signing identities → iOS*: "Generate certificate" ile dağıtım sertifikası
     (Codemagic API anahtarıyla kendisi üretir). Profiller otomatik alınır.
   - *Code signing identities → Android keystores*: `umrerehberim-upload.jks`, referans adı
     **umre_upload_key**, şifreler `key.properties.yedek`'ten.
   - *Global variables*: grup **magaza_ortak** → `MAGAZA_ENV_JSON` = `magaza.env.json` içeriği;
     grup **google_play** → `GCLOUD_SERVICE_ACCOUNT_CREDENTIALS`.
3. Yayın: `git tag v1.0.0 && git push origin v1.0.0` → iki akış çalışır
   (ya da Codemagic'te elle "Start new build").

## Mağaza öncesi açık işler
- **Apple ile giriş**: iOS'ta bireysel (Google) kullanıcı kaydı için gerekli. firebase_auth'un
  `AppleAuthProvider`'ı ile; kurallarda `apple.com` sağlayıcısı Google gibi ele alınmalı.
- **Ekran görüntüleri ve mağaza metinleri**: telefon (Play: en az 2; App Store: 6.7" ve 6.5")
  + kısa/uzun açıklama (TR, EN, AR).
- **Hotspot modu iOS**: iPhone misafir uygulama içinden Wi-Fi'a katılamaz (QR'dan bilgi gösterilir),
  ayarlardan bağlanır. NEHotspotConfiguration yetkisi sonra eklenebilir.
- İlk iOS derlemesi Codemagic'te denenmeden iOS'un derlendiği **doğrulanmış değildir**
  (bu bilgisayarda Mac yok). Hata çıkarsa kayıt (log) bana verilir.
