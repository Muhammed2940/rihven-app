# iOS: Mac'te kurulum ve ilk TestFlight yüklemesi

Bu belge Mac geldiğinde sırayla izlenir. Codemagic gerekmez; derleme Mac'teki Xcode'da yapılır.
Uygulama: **Rıhven**, paket kimliği `com.hekzapot.umrerehberim`, iOS 15+, yalnız iPhone.

> iOS sürümü bugüne kadar **hiç derlenmedi**. İlk derlemede hata çıkarsa mesajı olduğu gibi
> kopyalayıp Claude'a verin.

---

## 1. Apple Developer hesabı (1-2 gün sürebilir, ilk iş bu)

1. Mac'te App Store'dan **Apple Developer** uygulamasını kurun, Apple kimliğinizle girin.
2. *Hesap › Şimdi kaydolun*. Kimlik doğrulaması istenir, yıllık ücret **99 $**.
3. **Şahsi mi şirket mi?** Önce buna karar verin, sonradan değiştirmek zor.
   - *Şahsi (Individual)*: hemen açılır; mağazada satıcı olarak **kendi adınız** görünür.
   - *Şirket (Organization)*: satıcı adı şirket olur; **D-U-N-S numarası** ister (ücretsiz, 1-2 hafta).
   - Play hesabı şahsi açıldığı için mağazada kuruluşa özel kısıtlarla karşılaşıldı
     (`docs/MAGAZA_YAYIN.md`). Uzun vadede şirket hesabı daha sorunsuzdur.
4. Hesap etkinleşince e-posta gelir. O zamana kadar 2. ve 3. bölümleri yapabilirsiniz.

## 2. Mac'e araçların kurulumu (yaklaşık 1 saat, çoğu indirme)

Terminal'i açın (Uygulamalar › İzlenceler › Terminal) ve sırayla çalıştırın:

```bash
# 1) Xcode: App Store'dan "Xcode" kurun (~10 GB). Kurulunca bir kez açın, bileşenleri kurdurun. Sonra:
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept
xcodebuild -downloadPlatform iOS

# 2) Homebrew (paket yöneticisi)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
# Kurulumun sonunda yazan iki "eval ..." satırını da çalıştırın.

# 3) Git, CocoaPods
brew install git cocoapods

# 4) Flutter: Windows'takiyle aynı sürüm (3.44.8)
mkdir -p ~/dev && cd ~/dev
git clone https://github.com/flutter/flutter.git -b 3.44.8 --depth 1
echo 'export PATH="$HOME/dev/flutter/bin:$PATH"' >> ~/.zshrc && source ~/.zshrc
flutter config --enable-swift-package-manager   # çeviri eklentisi (ML Kit) bunu ister
flutter doctor    # Xcode ve CocoaPods yeşil olmalı; Android satırı önemli değil
```

## 3. Projeyi Mac'e almak

```bash
cd ~/dev
git clone https://github.com/Muhammed2940/rihven-app.git umrerehberim
cd umrerehberim
```

**Git'te olmayan iki dosyayı** Windows'tan Mac'e kopyalayın (USB bellek ya da AirDrop; e-postayla
ya da bulut paylaşım bağlantısıyla göndermeyin, içinde anahtar var):

| Windows | Mac |
|---|---|
| `C:\dev\umrerehberim\magaza.env.json` | `~/dev/umrerehberim/magaza.env.json` |
| `C:\dev\umrerehberim\telsiz.env.json` (varsa) | `~/dev/umrerehberim/telsiz.env.json` |

Android yükleme anahtarı (`.jks`) Mac'e **gerekmez**.

```bash
flutter pub get
cd ios && pod install --repo-update && cd ..
```

## 4. Apple tarafında kayıtlar (hesap etkinleşince)

**developer.apple.com › Account › Certificates, Identifiers & Profiles**

1. **Identifiers › "+" › App IDs › App**
   - Açıklama: `Rihven`, Bundle ID (Explicit): `com.hekzapot.umrerehberim`
   - Yetenekler: **Push Notifications**, **Sign In with Apple**, **In-App Purchase** (genelde varsayılan)
2. **Keys › "+"**: ad `Rihven APNs`, **Apple Push Notifications service (APNs)** işaretli.
   `.p8` dosyasını indirin; **yalnız bir kez** indirilebilir. Key ID'yi not edin, dosyayı
   Windows'ta `C:\dev\umrerehberim-gizli\` klasörüne koyun. Firebase'e yüklemeyi Claude yapar
   (Firebase › Proje ayarları › Cloud Messaging › Apple uygulaması › APNs kimlik doğrulama anahtarı).
   Bu yapılmazsa iPhone'a hiçbir bildirim gelmez.

Sertifika ve imzalama profillerini elle oluşturmaya gerek yok; Xcode 5. adımda otomatik yapar.

**appstoreconnect.apple.com**

3. **Uygulamalar › "+" › Yeni Uygulama**: Platform iOS, Ad **Rıhven** (alınmışsa
   "Rıhven: Umre Rehberi"), birincil dil Türkçe, Paket kimliği yukarıdaki, SKU `rihven`, tam erişim.
4. Paket satışı mağaza sürümünde kapalı olduğu için **uygulama içi satın alma ürünleri ve
   Paid Apps sözleşmesi şimdilik gerekmez**.

**Firebase konsolu** (Claude yapabilir)

5. Authentication › Sign-in method › **Apple** etkin olmalı.

## 5. Xcode'da imzalama (bir kez)

```bash
open ios/Runner.xcworkspace      # .xcodeproj değil, .xcworkspace
```

1. Xcode › Settings › Accounts › "+" › Apple ID ile giriş.
2. Soldan **Runner** projesi › TARGETS **Runner** › **Signing & Capabilities**:
   - **Automatically manage signing** işaretli
   - Team: Apple Developer hesabınız
   - Bundle Identifier: `com.hekzapot.umrerehberim`
   - Capabilities'de *Push Notifications*, *Sign in with Apple* ve *Background Modes* görünmeli
     (projede hazır). Kırmızı hata kalmamalı.
3. Xcode'u kapatabilirsiniz.

## 6. Derleme ve TestFlight'a yükleme

```bash
cd ~/dev/umrerehberim
git pull
flutter build ipa --release --dart-define-from-file=magaza.env.json --dart-define=MAGAZA=true
```

- Başarılıysa çıktı `build/ios/ipa/` altında olur ve Xcode Organizer'da da görünür.
- Yükleme: `open build/ios/archive/Runner.xcarchive` › **Distribute App** › *App Store Connect*
  › *Upload*. Ya da App Store'daki **Transporter** uygulamasına `build/ios/ipa/*.ipa`'yı sürükleyin.
- Her yeni yüklemede derleme numarası artmalı: `pubspec.yaml`'da `version: 1.0.0+1` → `+2`
  (ve `kAppBuildNumber`, `lib/features/control_center/settings/platform_settings_service.dart`).
  Bu değişikliği Claude yapar.

## 7. TestFlight ile iPhone'a kurulum

1. Yükleme 10-30 dk "işleniyor" bekler. App Store Connect › Rıhven › **TestFlight**.
2. *Export Compliance* sorulursa: şifreleme yalnız standart (Info.plist'te
   `ITSAppUsesNonExemptEncryption = false` hazır).
3. **Dahili test**: *Internal Testing › "+"* grup, kendinizi ekleyin. İnceleme gerekmez, hemen gelir.
4. **Harici test** (Play'deki 18 kişi gibi): *External Testing* grubu. İlk sürüm Apple'ın
   kısa beta incelemesinden geçer (genelde 1 gün). Açık bağlantı (public link) oluşturulabilir.
5. iPhone'da App Store'dan **TestFlight** uygulamasını kurun, davetle Rıhven'i yükleyin.

## 8. iPhone'da ilk denemede bakılacaklar

- Giriş: TC ile, **Apple ile giriş**. Google girişi iOS'ta bilerek gizli.
- Bildirim izni geliyor mu? Yönetici panelinden bir duyuru gönderip uygulama kapalıyken gelmesini bekleyin.
- Konum, harita, Kur'an/dua indirme, tercüman (ilk açılışta dil modeli iner), zikirmatik.
- **Ezan hatırlatıcısı (iOS'a özel yol, yerel bildirim):**
  - Bildirimde ezan sesi çalıyor mu? Sesler `ios/Runner/ezan_*.wav`, Xcode'da Runner › Build Phases › Copy Bundle Resources içinde görünmeli.
  - "Vaktinde" bildirimine dokununca tam ezan okunuyor mu? Uygulama açık, arka planda ve kapalıyken ayrı ayrı deneyin.
  - Telefonun sessiz anahtarı açıkken uygulama içinde çalan ezan duyulmayabilir.
  - Odak (Focus) modunda bildirim susabilir. Time Sensitive yetkisi eklenmedi; gerekirse App ID'de açılır.
- **Konum:** uygulama arka plandayken ve telefon kilitliyken 10 dakikadan uzun süre konum gelmeye devam ediyor mu? Uygulama tamamen kapatılırsa iOS konumu durdurur, bu beklenen davranış.
- **Açılış:** konsolda `flutter_background_service` / BGTaskScheduler hatası ya da çökme var mı?
- **İnternetsiz telsiz (hotspot):** iOS'ta UDP yayını kapalı (multicast yetkisi yok). Ağ geçidi yedeğiyle bağlanıyor mu?
- **iOS'ta olmayanlar:** ayet duvarı (gizli), yerel ağ üzerinden arkadaş bulma (kapalı; Apple'dan `com.apple.developer.networking.multicast` yetkisi istenirse açılır), internetsiz telsizde hotspot kurma. Mağaza açıklamasında iOS için bunlar vaat edilmemeli.
- **App Store Connect gizlilik formu** `ios/Runner/PrivacyInfo.xcprivacy` ile eşleşmeli.
- SOS: bkz. aşağıdaki not.

## 9. App Store incelemesi öncesi (TestFlight yeterli olunca)

- Ekran görüntüleri: 6.9" (1320×2868) ve 6.5" (1284×2778). Mağaza metinleri `docs/MAGAZA_METINLERI.md`.
- **App Privacy** formu `ios/Runner/PrivacyInfo.xcprivacy` ile aynı (izleme yok).
- Gizlilik politikası ve hesap silme sayfası adresleri **yayında** olmalı.
- İnceleme notu ve demo hesaplar: `docs/APP_REVIEW_NOTLARI.md`.
- **SOS butonu**: Apple, acil durum işlevinin söylediğini yapmasını bekler (kural 2.1 ve 1.4.1).
  Butonun kime ve nasıl ulaştığı netleşmeden incelemeye gönderilmemeli.

## Sık hatalar

| Hata | Çözüm |
|---|---|
| `CocoaPods not installed` / `pod: command not found` | `brew install cocoapods`, terminali yeniden açın |
| `No profiles for 'com.hekzapot.umrerehberim'` | 5. adım: Xcode'da Team seçin, "Automatically manage signing" |
| `Swift Package Manager ... google_mlkit` | `flutter config --enable-swift-package-manager`, sonra `flutter clean && flutter pub get` |
| `minimum deployment target` uyarısı | Önemsiz; hata değilse geçin. Hataysa mesajı Claude'a verin |
| Yüklemede `Invalid Bundle ... version` | Derleme numarasını artırın (6. adım) |
