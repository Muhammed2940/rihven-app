# App Store / Google Play inceleme notları

App Store Connect → Sürüm → **App Review Information** ve Play Console → **Uygulama erişimi**
bölümlerine girilir. Şifreler bu dosyada TUTULMAZ: `tool/hesap_yenile_sonuc.local.md`
(git dışında) dosyasından kopyalanır. İnceleme süresince bu hesapların şifresi değiştirilmemeli.

## Demo hesaplar

| Rol | Giriş ekranında | Kullanıcı ID | Not |
|---|---|---|---|
| Hacı (acente misafiri) | "Misafir" | `3747369` (Ayşe Demir) | Yolculuk, otel/oda, telsiz dinleme, söz isteme |
| Rehber (acente admini) | "Yönetici" | `2380412` (Ahmet Yılmaz) | Kullanıcılar, duyuru, telsiz yayını, söz verme |

Bireysel kullanıcı denemesi için hesap gerekmez: "Apple ile Giriş Yap" / "Google ile devam et".
Satın alma sandbox hesabıyla denenir (Apple) / lisans testi (Google).

## İnceleme notu (İngilizce, kopyalanır)

```
Umre Rehberim is a companion app for Muslims performing Umrah (pilgrimage to Mecca).

SIGN-IN
- Prayers, Quran, tasbih counter, qibla and all information screens work WITHOUT an account:
  tap "Continue without signing in" on the first screen.
- Pilgrims travelling with a partner travel agency receive a User ID and password from their
  agency (accounts are created by the agency, there is no self sign-up for agency users).
  Demo accounts:
    Pilgrim: choose "Misafir" (Guest), User ID 3747369, password <...>
    Guide:   choose "Yönetici" (Manager), User ID 2380412, password <...>
- Individual users sign in with Sign in with Apple or Google.

IN-APP PURCHASES
- "Umre Paketi" and "Aile Paketi" are 30-day, non-renewing access passes sold with In-App
  Purchase (Profile > Packages, or Home > package card, as an individual user).
- "Full Umre Paketi" is a real-world travel service (flights, visa, hotel, meals, transfer)
  consumed outside the app; it is not sold in the app. Users only send a request and our
  team contacts them (guideline 3.1.3(e)).

ACCOUNT DELETION
- Individual users: Profile > "Delete my account" (immediate).
- Agency accounts: Profile > "Request account deletion" (processed by our team within 30 days,
  because the account was created by the travel agency).

USER-GENERATED CONTENT
- Public "Group Khatm" (Toplu Hatim) groups show a group name and intention written by users.
  Every group has "Report" and "Block this person" in its menu; reports are reviewed within
  24 hours and objectionable content is removed.

PERMISSIONS
- Location (always): lets the guide find pilgrims in crowds and lets family follow the pilgrim
  (optional, can be turned off). Microphone: walkie-talkie between guide and pilgrims.
  Local network: offline walkie-talkie over the guide's Wi-Fi hotspot. Speech recognition:
  interpreter screen and finding a Quran verse from recitation.
```

## Arka plan modları (UIBackgroundModes)

Gerekirse App Review'a yapıştırılır. `remote-notification` kaldırıldı: uygulama sessiz (content-available) push kullanmıyor.

### Türkçe

- **audio:** Kur'an tilaveti ekran kilitliyken ve uygulama arka plandayken çalmaya devam eder (kilit ekranı kontrolleriyle). Rehberin canlı telsiz anlatımı da ibadet sırasında telefon cepteyken dinlenir.
- **location:** Kullanıcı açarsa konumu, rehberinin, ailesinin ya da eklediği arkadaşlarının onu kalabalıkta bulabilmesi için arka planda paylaşılır. Paylaşım istenildiği an kapatılır; iOS konum göstergesi açık kalır.
- **bluetooth-central:** İnternet yokken Arkadaş Takibi, yakındaki arkadaşların telefonlarını Bluetooth LE ile tarar ve şifreli konum paketlerini alır.
- **bluetooth-peripheral:** Aynı özellik için telefon Bluetooth LE ile yayın yapar; böylece arkadaşlar internet olmadan bu kullanıcının konumunu alabilir.

Deneme yolu: Arkadaş Takibi ekranı (iki cihazla), Kur'an ekranında bir sure oynatıp ekranı kilitleme, ana sayfadaki konum paylaşımı anahtarı (rehberli hesapla).

### English (paste into App Review notes)

```
BACKGROUND MODES
- audio: Quran recitation keeps playing with the screen locked (with lock screen controls), and
  pilgrims listen to their guide's live walkie-talkie commentary while the phone is in their pocket.
  To test: open Quran, play a surah, lock the screen.
- location: when the user turns sharing on, their location keeps updating in the background so their
  guide, family or added friends can find them in very large crowds. It can be turned off at any time
  and the iOS background location indicator is shown.
- bluetooth-central: Friend Tracking works without internet; it scans for friends' phones over
  Bluetooth LE and receives end-to-end encrypted location packets.
- bluetooth-peripheral: for the same feature the phone advertises over Bluetooth LE so that friends
  can receive this user's encrypted location without internet. To test: two devices, Friend Tracking.

PRAYER REMINDERS
Adhan reminders are scheduled local notifications (no background execution). The notification plays a
short adhan excerpt; tapping it plays the full adhan in the app.
```
