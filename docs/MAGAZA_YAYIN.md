# Mağaza yayını: Google Play ve App Store

Paket kimliği iki mağazada aynı: `com.hekzapot.umrerehberim`.
Sürüm `pubspec.yaml` (`version: 1.0.0+N`) ve `kAppBuildNumber` ile birlikte yönetilir:
her yüklemeden önce `.\tool\surum_artir.ps1` çalıştırılır.
Mağaza paketleri `MAGAZA=true` ile derlenir (`magaza_derle.ps1`, `codemagic.yaml`): uygulamanın
içindeki yarım özellikler gizlenir (`lib/core/config/magaza_config.dart`). Test APK'ları (`derle.ps1`) etkilenmez.

## Hazır olanlar (kodda)

| Konu | Durum |
|---|---|
| Android yükleme anahtarı | `C:\dev\umrerehberim-gizli\umrerehberim-upload.jks` (git dışında). Şifre `android/key.properties` ve aynı klasördeki `key.properties.yedek` dosyasında. **Klasörü şifreli bir yere yedekleyin.** |
| Google ile giriş (Android) | Yükleme anahtarının SHA-1/SHA-256 değerleri Firebase'e eklendi, `google-services.json` güncellendi. |
| Apple ile giriş (iOS, kural 4.8) | Giriş ekranında Google'ın üstünde. Kurallarda Google ile aynı muamele (`isSocial`). Hesap silmede Apple belirteci iptal edilir. |
| Mağaza içi satın alma (kural 3.1.1) | Umre (`umre_paketi_30g`, 454,99 TL) ve Aile (`aile_paketi_30g`, 1.039,99 TL): App Store / Google Play ödemesi, sunucuda doğrulama (`/purchase`), geri yükleme. Demo ödeme ve PayTR kaldırıldı. Full Umre mağazadan satılmaz (fiziksel hizmet): talep + yönetici iletişimi. |
| Girişsiz kullanım (kural 5.1.1) | Dualar, Kur'an, zikirmatik, kıble, bilgi ekranları giriş istemez. |
| Kullanıcı içeriği (kural 1.2) | Toplu Hatim: şikayet et, kişiyi engelle, içerik kuralı notu; şikayetler Kontrol Merkezi › Toplu Hatim Moderasyonu'nda. |
| Hesap silme (kural 5.1.1(v)) | Bireysel: anında silme. Acente hesapları: silme talebi → Kontrol Merkezi › Hesap Silme Talepleri (30 gün içinde). |
| Yarım içerik (kural 2.1) | Mağaza sürümünde Kıble AR, "acente eşleşme", hazır olmayan diller, E-SIM kutusu gizli. "Çok Yakında" duyuru bölümü kalır. |
| iOS | iPhone'a özel (iPad kapalı), iOS 15+, izin metinleri, arka plan modları, push + Apple girişi yetkileri, gizlilik bildirimi (`PrivacyInfo.xcprivacy`). |
| Firebase iOS | iOS uygulaması kayıtlı, `firebase_options.dart` iOS değerleri var. |
| Derleme | Android: `.\magaza_derle.ps1` ya da Codemagic `android-play`. iOS: Mac + Xcode (`docs/IOS_MAC_KURULUM.md`) ya da Codemagic `ios-appstore` → TestFlight. |
| Telsiz anahtarı | Mağaza paketine LiveKit gizli anahtarı **giremez** (derleme betikleri durdurur). Token: `server/telsiz-token-worker` |

## Sizin yapacaklarınız

### 1. Sunucu (Cloudflare Worker): telsiz token + satın alma doğrulama
`server/telsiz-token-worker/README.md`. Çıkan adres `magaza.env.json`'a yazılır
(`TELSIZ_TOKEN_ENDPOINT`, `UMRE_WORKER_URL`). Satın alma doğrulaması için 5 gizli anahtar
gerekir (README'de nereden alınacağı yazılı).

### 2. Gizlilik ve hesap silme sayfaları
Web sitesinde hazır: `/yasal/gizlilik/`, `/yasal/kvkk/`, `/yasal/kullanim-kosullari/`, `/hesap-silme/`.
Site henüz yayında değil (`umrerehberim-web/site/src/config.ts` → `ALAN`). Yayınlanınca bu adresler
iki mağazanın formlarına girilir. **Gizlilik politikasına** şunlar eklenmeli: Apple ile giriş,
mağaza satın alma kayıtları, Toplu Hatim şikayetleri.

### 3. Firebase Console
1. **Authentication → Sign-in method → Apple → Etkinleştir.** (iOS yerel giriş için yeterli.)
2. Hesap silmede Apple belirteci iptali için aynı ekranda "OAuth code flow configuration":
   Apple Developer'da bir **Services ID** ve **Sign in with Apple** anahtarı (.p8) oluşturup
   Team ID, Key ID ve özel anahtar girilir. Girilmezse silme yine çalışır, yalnız iptal atlanır.

### 4. Google Play Console
1. **Uygulama oluştur**: ad "Umre Rehberim", paket `com.hekzapot.umrerehberim`.
2. **Ödeme profili** açılıp banka hesabı bağlanır (ücretli ürün için şart).
3. **Para kazanma → Ürünler → Uygulama içi ürünler** (tek seferlik, tüketilebilir):
   - `umre_paketi_30g`: "Umre Paketi (30 gün)", 454,99 TL
   - `aile_paketi_30g`: "Aile/Arkadaş Paketi (30 gün)", 1.039,99 TL
   Ürünler etkin olmalı. Diğer ülkelerin fiyatını Play kurla önerir.
4. **Play App Signing** açık kalsın. İlk AAB yüklenince *Kurulum → Uygulama imzalama*
   sayfasındaki **uygulama imzalama anahtarı SHA-1/SHA-256**'yı bana verin, Firebase'e
   ekleyeyim (yoksa mağazadan inen uygulamada Google ile giriş çalışmaz).
5. **Beyanlar** (Uygulama içeriği):
   - *Arka planda konum*: Aile takibi ve rehberin grubu bulması. Kısa bir ekran videosu isteniyor.
   - *Ön plan hizmeti türleri*: mikrofon (telsiz yayını), medya oynatma (telsiz dinleme, Kur'an),
     konum (konum paylaşımı).
   - *Veri güvenliği*: aşağıdaki "Play veri güvenliği formu" bölümüne göre doldurulur.
   - *Hedef kitle*: 18+. *Reklam*: yok.
6. **Hizmet hesabı** (Codemagic yüklemesi + sunucunun satın alma doğrulaması, aynı hesap olabilir):
   Google Cloud'da hizmet hesabı açılır, JSON anahtarı indirilir; Play Console → *Kullanıcılar ve
   izinler*'de bu hesaba "Sürüm yöneticisi" + "Finansal verileri görüntüle / siparişleri yönet"
   verilir. JSON: Codemagic `google_play` grubu ve Worker `PLAY_SA_JSON`.
7. İlk yükleme **iç test** kanalına (Codemagic taslak olarak gönderir). Satın almayı denemek
   için Play Console → *Lisans testi*'ne test hesabı eklenir (para çekilmez).

### 5. Apple
1. **Agreements, Tax, and Banking → Paid Apps** sözleşmesi imzalanır, banka ve vergi bilgisi girilir
   (imzalanmadan satın alma çalışmaz).
2. **Certificates, Identifiers & Profiles → App ID** `com.hekzapot.umrerehberim`:
   yetenekler **Push Notifications**, **Sign in with Apple**, **In-App Purchase** açık.
3. **App Store Connect → Uygulamalar → Yeni**. Sonra **Uygulama İçi Satın Almalar**
   (tür: **Yenilenmeyen Abonelik / Non-Renewing Subscription**):
   - `umre_paketi_30g`: Umre Paketi (30 gün), 454,99 TL'ye en yakın fiyat noktası
   - `aile_paketi_30g`: Aile/Arkadaş Paketi (30 gün), 1.039,99 TL'ye en yakın fiyat noktası
   Her ürüne açıklama + inceleme ekran görüntüsü (sepet ekranı) eklenir; ilk sürümle birlikte incelemeye gönderilir.
4. **APNs anahtarı** (bildirimler): Developer → Keys → "+" → Apple Push Notifications service.
   `.p8` Firebase Console → Proje ayarları → Cloud Messaging → Apple uygulamasına yüklenir.
5. **App Store Connect API anahtarı** (Codemagic): Users and Access → Integrations →
   App Store Connect API → "+" (rol: App Manager).
6. **Uygulama İçi Satın Alma anahtarı** (sunucunun doğrulaması): Users and Access → Integrations →
   **In-App Purchase** → "+". `.p8`, Key ID ve Issuer ID Worker'a girilir (`ASC_*`).
7. **App Privacy** formu `ios/Runner/PrivacyInfo.xcprivacy` ile aynı doldurulur (izleme yok).
8. **İnceleme notu ve demo hesaplar**: `docs/APP_REVIEW_NOTLARI.md`.

### 6. Codemagic (codemagic.com, GitHub ile giriş)
1. `Muhammed2940/rihven-app` deposunu ekleyin; yapılandırma `codemagic.yaml`'dan okunur.
2. Team settings:
   - *Integrations → App Store Connect*: adı **umre_asc**, 5.5'teki API anahtarı.
   - *Code signing identities → iOS*: "Generate certificate" ile dağıtım sertifikası. Profiller otomatik.
   - *Code signing identities → Android keystores*: `umrerehberim-upload.jks`, referans adı
     **umre_upload_key**, şifreler `key.properties.yedek`'ten.
   - *Global variables*: grup **magaza_ortak** → `MAGAZA_ENV_JSON` = `magaza.env.json` içeriği;
     grup **google_play** → `GCLOUD_SERVICE_ACCOUNT_CREDENTIALS`.
3. Yayın: `git tag v1.0.0 && git push origin v1.0.0` → iki akış çalışır
   (ya da Codemagic'te elle "Start new build").

## Bilinen sınırlar / sonraki işler
- **Ekran görüntüleri ve mağaza metinleri**: telefon (Play: en az 2; App Store: 6.9" ve 6.5")
  + kısa/uzun açıklama (TR, EN, AR).
- **Hotspot modu iOS**: iPhone misafir uygulama içinden Wi-Fi'a katılamaz (QR'dan bilgi gösterilir),
  ayarlardan bağlanır.
- İlk iOS derlemesi Codemagic'te denenmeden iOS'un derlendiği **doğrulanmış değildir**
  (bu bilgisayarda Mac yok). Hata çıkarsa kaydı (log) bana verin.
- Satın alma akışı gerçek mağazada **denenmedi** (ürünler henüz tanımlı değil). Sunucu tarafı
  Apple/Google/Firestore taklidiyle 20 testle doğrulandı.

## Play veri güvenliği formu (koda göre, 31 Aralık 2026)

Genel cevaplar: veri toplanıyor **evet**; aktarımda şifreleme **evet** (internet trafiği HTTPS/TLS;
yerel ağ/Bluetooth modlarını ayrıca teyit edin); silme talebi **evet** (bireysel: uygulama içinde anında;
acente hesabı: silme talebi, 30 gün) + web sayfası; reklam ve izleme **yok**; veri satışı yok.

"Paylaşılıyor" sütunu Play tanımına göredir: Firebase (Google), LiveKit ve Cloudflare hizmet sağlayıcıdır,
kullanıcının kendi başlattığı gönderimler de "paylaşım" sayılmaz. Acente ve rehberin kendi kafilesinin
verisini görmesi uygulamanın beklenen işlevi olarak "hayır" yazıldı (**hukuken teyit edilmeli**).

| Play veri türü | Uygulamadaki karşılığı | Toplanıyor | Paylaşılıyor | Zorunlu / isteğe bağlı | Amaç |
|---|---|---|---|---|---|
| Ad | `users.user_name` | Evet | Hayır | Zorunlu (hesap açılırsa) | Hesap, uygulama işlevi |
| E-posta | Google/Apple ile giriş | Evet | Hayır | Bireyselde zorunlu | Hesap |
| Telefon | `users.user_tel`, konaklama telefonu | Evet | Hayır | İsteğe bağlı | Uygulama işlevi (iletişim) |
| Kullanıcı kimlikleri | Auth uid, kullanıcı ID (`login_id`) | Evet | Hayır | Zorunlu (hesap açılırsa) | Hesap |
| Diğer bilgiler: **TC kimlik no** | `users.user_tc` (acente/yönetim hesabı açarken girer) | Evet | Hayır | Acente hesabında zorunlu; bireyselde yok | Hesap yönetimi, kimlik eşleme |
| Diğer bilgiler: **doğum tarihi** | `users.dogum_tarihi` | Evet | Hayır | İsteğe bağlı | Kafile yönetimi |
| Diğer bilgiler: **cinsiyet** | `users.cinsiyet` | Evet | Hayır | İsteğe bağlı | Kafile yönetimi (oda atama) |
| Diğer bilgiler: **acil durum kişisi, konaklama** | `users/{uid}/konaklama/bilgi` (şehir/ülke, acil kişi adı ve telefonu, seyahat tarihleri, otel, oda); süper admin ve destek görür | Evet | Hayır | İsteğe bağlı | Uygulama işlevi, destek |
| Kesin / yaklaşık konum | Kafile konum paylaşımı, Aile Takibi (bağlantıyı alan görür), Arkadaş Takibi (uçtan uca şifreli), SOS, sohbette konum, cami araması (koordinat OpenStreetMap Overpass'a gider) | Evet (arka planda da) | Hayır (kullanıcı başlatır) | İsteğe bağlı (aşağıdaki KARAR notu) | Uygulama işlevi, güvenlik |
| Ses kayıtları | Telsiz: canlı aktarım (LiveKit ya da yerel ağ), **saklanmaz**. Konuşma tanıma (tercüman, ayet dinleme) cihazın ses tanıma hizmetini kullanır | Evet (geçici işlenir) | Hayır | İsteğe bağlı | Uygulama işlevi |
| Diğer uygulama içi mesajlar | `sohbetler/*/mesajlar`, acente-merkez mesajları, internetsiz (Bluetooth/yerel ağ) mesaj | Evet | Hayır | İsteğe bağlı | Uygulama işlevi |
| Kullanıcı içeriği | Toplu Hatim adı/niyeti, şikayetler, dükkan değerlendirmesi | Evet | Hayır | İsteğe bağlı | Uygulama işlevi, moderasyon |
| Fotoğraflar | Dükkan logosu (yalnız esnaf/yönetim seçer). QR tarama kamerası görüntü kaydetmez | Evet | Hayır (logo uygulamada herkese görünür) | İsteğe bağlı | Uygulama işlevi |
| Uygulama etkinliği | `users.last_active_at` (son etkinlik zamanı), mağaza görüntülenme sayacı (kişiye bağlı değil) | Evet | Hayır | Zorunlu | Analiz |
| Cihaz veya diğer kimlikler | FCM bildirim jetonu (`users.fcm_token`) | Evet | Hayır | Bildirim açıksa | Bildirim gönderme |
| Kilitlenme kayıtları, teşhis | Firebase Crashlytics | Evet | Hayır | Zorunlu | Uygulama kararlılığı |
| Satın alma geçmişi | `purchases`, `entitlements`, dükkan alışveriş ve puan kayıtları | Evet | Hayır | İsteğe bağlı (mağaza sürümünde paket satışı kapalı) | Uygulama işlevi |

Cihazda kalan, forma girmeyen veriler: adım sayısı (etkinlik tanıma izni), seçilen ezan sesi dosyası.

**KARAR GEREKİYOR (konum varsayılanı):** kodda acente kullanıcısının kafile konum paylaşımı
**varsayılan açık** (`background_location_service.dart`, `isSharingEnabled` → `?? true`; konum izni
verilince kendiliğinden başlar). Aile paylaşımı varsayılan kapalı. Mağaza metinlerindeki "yalnız siz
açtığınızda" / "off by default" ifadeleriyle uyuşmuyor. Ya kod kapalıya çekilmeli ya da metinler ve
belirgin açıklama "açık gelir, kapatılabilir" diye düzeltilmeli. Play'e gönderilmeden karar verin.

## Play Console durumu (25 Aralık 2026)
- Uygulama "Rıhven" oluşturuldu (şahsi geliştirici hesabı Hekzapot Software). Paket `com.hekzapot.umrerehberim`, varsayılan dil tr-TR, ücretsiz.
- Dahili test: 1.0.0 (1) yayında, test listesi "Umrem Demo Tester" (17 kişi). Katılma: https://play.google.com/apps/internaltest/4700084867590577253
- Play Uygulama İmzalama açık. İmzalama anahtarı SHA-1 `96:7E:32:EE:BB:BC:8E:D2:3D:FC:E1:63:D2:74:94:A8:D9:A5:75:47`, SHA-256 `46:35:83:78:66:91:FC:F4:55:28:37:76:05:62:2E:7E:EA:EC:99:1C:6D:B3:29:D7:3E:3C:00:A3:98:5F:D1:B6`; ikisi de Firebase Android uygulamasına eklendi. Yükleme anahtarı SHA-1 `38:0D:…:AF:32` (zaten kayıtlıydı).
- Mağaza sürümünde paket satışı kapalı (`PAKET_SATISI`).
- Sırada: mağaza girişi (metin, simge, ekran görüntüleri), Uygulama içeriği beyanları (gizlilik politikası, veri güvenliği, içerik derecelendirme, hedef kitle, reklam yok, uygulama erişimi için demo hesap), kapalı test (12+ kişi, 14 gün), sonra üretim başvurusu.
