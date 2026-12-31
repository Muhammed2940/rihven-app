# Development Status — Rıhven

Kaynak şartname: `Desktop/Kasvıa genel/KASVIA_Teknik_Gelistirme_Plani.md` (v1.0, 11 Aralık 2026).
Bu dosya şartnamenin 22. bölümündeki formata göre tutulur; her faz sonunda güncellenir.

## Depo incelemesi (K-001)
- **Inspected repo:** `C:\dev\umrerehberim` (masaüstündeki `UMRE REHBERİM` eski kopya).
- **Flutter/Dart:** Flutter stable, Material 3, `provider` (ChangeNotifier) + `get` (snackbar). Router: `MaterialApp.routes` (`lib/app/routes.dart`). Router/state değiştirilmeyecek.
- **Dil:** ARB parçaları `lib/l10n/parts/*.json` → `node tool/l10n_merge.js` → `flutter gen-l10n`. TR/EN/AR tam; diğer diller seçicide "yakında". Uzun içerik `L10nText(tr,en,ar)`.
- **Tema:** `lib/core/theme/app_theme.dart` → `AppColors` (zümrüt ana renk + Rıhven altın/bordo/antrasit/krem).
- **Firebase:** proje `umrerehberim-cc99e`, **Spark planı** (Cloud Functions yok). Firestore + RTDB kuralları depoda. Auth: e-posta/şifre (TC/kimlik) + Google/Apple. `content/*` herkese okunur, süper admin yazar.
- **Yerel depolama:** SharedPreferences (önbellekler). SQLite/Drift yok.
- **Var olan ilgili parçalar:** Tanzil Kur'an metni (offline asset, CC BY 3.0), zikirmatik, tavaf/rota simülasyonu, `flutter_tts`, `record`, `just_audio`, `image_picker`, `flutter_local_notifications`, LiveKit + yerel telsiz (hotspot), ezan vakitleri, Cuma ekranı (imam programı + hutbe), hava durumu, Otelime Götür + taksi kartı, Acil ve Önemli Yerler.

## Şartnameyle çelişen / karar bekleyen noktalar
1. **İmam programı kaynağı:** Şartname (§2.1, §14.1) izinli API doğrulanmadan otomatik toplamayı yasaklıyor; kurumsal editör girişi istiyor. Uygulama şu an kullanıcı talebiyle `thegatetoharamain.com` (resmi olmayan derleyici site) WordPress API'sinden çekiyor. Seçenekler: (a) böyle kalsın, kaynak gösterilsin; (b) editör girişi birincil, site yalnız editöre öneri; (c) PRH resmi çizelgesine geçiş (API yok, editör girer).
2. **Altyapı:** Şartname Cloud Functions, App Check, Storage paketleri, Drift varsayıyor. Proje Spark'ta; Functions ve yeni Storage kovası Blaze ister. Spark'ta kalınırsa: içerik paketleri uygulama asset'i + Firestore metadata; editör iş akışı Firestore kurallarıyla.
3. **İçerik onayı:** Sözlük (300 kelime/150 cümle), Esmaül Hüsna anlamları, hazır cümleler editör onayı ister. Claude taslak üretebilir; `reviewStatus: draft` etiketiyle, uygulamada "taslak" görünür.
4. **Canlı yayın:** İzinli HLS/radyo URL'si yok. İlk sürüm yalnız resmi kanala dış bağlantı (provider `officialLink`), yönetici açıp kapatabilir.

## Kararlar (11 Aralık 2026, kullanıcı)
- Sıra: önce Faz 1 (hızlı kazanımlar), sonra Faz 2 (Tercüman).
- İmam programı: site (thegatetoharamain) otomatik kalsın, kaynak gösterilsin; süper adminin girdiği bilgi her zaman öncelikli.
- Altyapı: Spark planında kalınır. İçerik paketleri asset + Firestore metadata; Functions/Storage yok.

## Faz planı
| Faz | İçerik | Bağımlılık | Durum |
|---|---|---|---|
| 0 | Görsel hata taraması: açma/kapama düğmeleri, onay kutusu, kaydırıcı teması | — | ✅ 11 Ara |
| 1 | **Haremeyn Canlı** (resmi bağlantılar, yönetici aç/kapa) · **Esmaül Hüsna** (offline, arama, yerel favori, TTS) · **Hicri takvim** (hesaplanmış, "±1 gün" etiketi) · **Kur'an'da metinle ayet arama** (Tanzil, hareke duyarsız) | mevcut altyapı | ✅ 11 Ara (cihaz testi bekliyor) |
| 2 | **İnternetsiz Tercüman** TR↔AR (ML Kit, model indir/sil, uçak modu testi) · **Hazır cümleler/sözlük** (kategori, okunuş, büyük yazı, TTS) · **Offline merkezi** (paket durumu) · ana sayfa kartları | `google_mlkit_translation` (+~30 MB/dil indirme) | ✅ temel (11 Ara); offline merkezi ekranı bekliyor |
| 3 | Yolcu kartı (yerel, onaylı) · tavaf/sa'y sayacı · hutbe arşivi · imam programı editör akışı (taslak→onay) · FCM revizyon bildirimleri | Faz 1–2 | bekliyor |
| 4 | Sesli konuşma (Whisper), kamera OCR (Tesseract), sesle ayet tanıma, offline harita, izinli radyo | native köprü, model lisansları, cihaz benchmark, yayın izinleri | ertelendi |

## Faz 0 — değişenler (11 Aralık 2026)
- **Hata:** Temada açık düğmenin topuzu `AppColors.primary` idi; Material 3'te açık yol da `colorScheme.primary` → topuz yolla aynı renk, düğme "topuzsuz dolu hap" görünüyordu. Ekran bazlı `activeThumbColor: primary/CcColors.mid` aynı hatayı tekrarlıyordu; şikâyet anahtarında yeşil yol üstünde kırmızı topuz vardı.
- **Düzeltme:** `switchTheme` (açık: zümrüt yol + beyaz topuz; kapalı: açık yol, gri topuz, ince kenar; pasif durumlar soluk), `checkboxTheme`, `sliderTheme` eklendi. Ekran bazlı hatalı geçersiz kılmalar kaldırıldı; şikâyet anahtarı bordo yol.
- **Dosyalar:** `lib/core/theme/app_theme.dart`, `control_center/coupons/{cc_coupons_screen,coupon_form_screen}.dart`, `shops/screens/{admin_shops_page,shop_edit_screen}.dart`, `cuzdan/widgets/review_sheet.dart`.
- **Testler:** `flutter analyze` temiz.

## Faz 1 — değişenler (11 Aralık 2026)
- **Haremeyn Canlı** (`/haremeyn-canli`, ana sayfada öne çıkan kart): KSA Qur'an TV (@SaudiQuranTv) ve Sunnah TV (@SaudiSunnahTv) resmî kanallarının `/live` adresine dış bağlantı (provider `officialLink`; video kimliği gömülmez). Kanalların resmîliği 11 Ara'da kanal sayfasından doğrulandı. Kill switch: Firestore `content/canli` `{mekke|medine: {enabled, url}}`. Radyo yok (izinli stream yok).
- **Esmaül Hüsna** (`/esma`): 99 isim (Tirmizî sırası), Arapça/okunuş/anlam araması, yerel favori (SharedPreferences `esma_favoriler`), cihaz TTS (ar-SA; ses yoksa yönlendirme). `kEsmaOnayli = false` → ekranda "editör onayı bekliyor".
- **Hicri Takvim** (`/hicri-takvim`): `hijri` 3.0.1 (BSD-2, Ümmü'l-Kurâ tablosu 1356–1500). Ay görünümü, dini günler, "±1 gün / resmî ilanı esas alın" notu; kandiller "önceki akşam".
- **Ayet Ara** (`/ayet-ara`): Tanzil metninden yerel dizin (isolate'te kurulur), hareke/elif/üst elif duyarsız; sonuçta orijinal metin; dokununca mushaf o ayette açılır.
- Dualar ekranına "Ayet Ara" kartı ve "İbadet" bölümü (Esma, Hicri).
- **Yeni dosyalar:** `lib/features/haremeyn_canli/screens/haremeyn_canli_screen.dart`, `lib/features/ibadet/{data/{esma_data,arapca_arama,hicri_data},screens/{esma_screen,hicri_takvim_screen,ayet_ara_screen}}.dart`, `lib/l10n/parts/ibadet.json`, `test/ibadet_test.dart`.
- **Değişen:** `pubspec.yaml` (+hijri), `lib/app/routes.dart`, `lib/features/home/screens/{home_screen,dualar}.dart`.

## Faz 1 düzeltmeleri + Faz 2 (11 Aralık 2026, kullanıcı geri bildirimi)
- **Kart gölgeleri:** `Ink(decoration: boxShadow)` gölgesi dıştaki `Material` sınırına kırpılıyor, yuvarlak köşelerde köşeli koyu yama bırakıyordu (ekran görüntüsüyle tespit). 9 yerde gölge, Material'ı saran `DecoratedBox`'a taşındı.
- **Haremeyn Canlı:** artık uygulama içinde (YouTube resmî IFrame oynatıcısı, WebView). Kilit: ana çerçevede yalnız kendi sayfamız; YouTube'a geçiş engellenir. Kendi tam ekran düğmemiz (yatay). Bilgi notları kaldırıldı. `content/canli` → `{enabled, videoId, channelId}`; video açılmazsa kanalın canlı yayını denenir. Kanallar gömülmeye açık (11 Ara doğrulandı).
- **Cuma:** ekran her zaman Mekke ile açılır. Hutbe "Hutbeyi oku" ile uygulama içinde (okuyucu, yazı boyutu), dış bağlantı yok; Türkçe/Arapça kullanıcıya cihazda otomatik çeviri (ML Kit, ilk seferde ~30 MB paket), "otomatik çeviri" etiketi, çeviri cihazda saklanır. Önbellek anahtarı `cached_haremeyn_program_v2`.
- **Esma sesi:** uygulama dilinde (TR: okunuş + anlam), erkek ses tercihi (adında "male" geçen ses, pes ton) + "Ses seç" ekranı. Android ses cinsiyetini bildirmediği için seçim kullanıcıya bırakıldı ve hatırlanır.
- **Ayet Ara → Dinle (Shazam):** `speech_to_text` (ar-SA) ile okuyuş yazıya çevrilir, kelime örtüşmesiyle olası ayetler canlı listelenir (iki ayete yayılan okuyuş dahil). "Kesin" iddiası yok. Not: konuşma tanıma cihazın servisidir; Arapça çevrimdışı paket yoksa ses Google'a gider (şartname §15 ile gerilim — kullanıcı onayıyla).
- **Adım Sayar** (`/adim-sayar`, Bilgi ekranı kartı): `pedometer` sensör sayacı, günlük taban + yeniden başlatma koruması, yürüme süresi, mesafe/kalori tahmini, son 7 gün grafiği, günlük hedef. `ACTIVITY_RECOGNITION` izni eklendi. Veriler yalnız cihazda.
- **İnternetsiz Tercüman** (`/tercuman`, ana sayfa kartı): TR/AR/EN, `google_mlkit_translation` (cihazda), paket indirme kartı (otomatik bulut yok), konuşarak yazdırma, kopyala, sesli oku, büyük göster; 25 hazır cümle (6 kategori, taslak etiketli). Geçmiş tutulmaz.
- **Yeni paketler:** `webview_flutter`, `webview_flutter_android`, `speech_to_text`, `google_mlkit_translation`. APK ~186 MB (ML Kit ~45 MB).

## Test öncesi tur (11 Aralık 2026)
- **Editör onayı uyarıları kaldırıldı** (Esma, hazır cümleler, Acil ve Önemli Yerler "kontrol edin" notu). İçerik yayın öncesi son kez gözden geçirilecek (kullanıcı kararı).
- **Çeviri motoru (31 Ara, eski çevrimiçi `translate.googleapis.com` ucu kaldırıldı: resmî API değildi):** sıra hazır cümle tam eşleşmesi, Worker `POST /ceviri` (yalnız `--dart-define=CEVIRI_URL` verilirse; henüz sunucu yok), cihazdaki ML Kit. Dini/umre terimleri sözlük + yer tutucuyla korunur; anlamsız sonuç gösterilmez. ML Kit sonucunda "Google ile çevrildi (cihaz içi)" atfı. Serbest çeviri için paket bir kez indirilmeli.
- **Konuşma tanıma "Arapça desteklenmiyor":** neden — Google Konuşma Hizmetleri dil listesinde yalnız çevrimdışı indirilmiş dilleri bildiriyor; uygulama listeye göre engelliyordu. Artık listede olmasa da `ar-SA` ile dinlenir (internetle tanınır); servis gerçekten dil hatası verirse kullanıcıya internet/çevrimdışı paket yönlendirmesi.
- **Ana sayfa gölgeleri:** kaydırmalı kartlarda (ezan, geri sayım) %20–35 opak, 16 bulanık gölge kaydırıcı sınırında kesilip kenarda koyu leke bırakıyordu → diğer kartlarla aynı yumuşak gölge.
- **Eksik şartname özellikleri eklendi:** Offline Merkezi (`/offline`), Tavaf ve Sa'y Sayacı (`/sayac`), Sesli konuşma (`/konusma`, iki bas-konuş, üst yarı karşıdakine ters), Acil Durum Kartı (`/acil-kart`, yalnız cihazda, Arapça başlıklı), Cümle oluşturucu (niyet × nesne, elle yazılmış tablo), hazır cümle arama + favori, hutbe arşivi.
- **Hâlâ ertelenen:** kamerayla çeviri (Arapça OCR için yerel motor), offline harita (tile lisansı), radyo (izinli yayın yok), bildirim abonelikleri (sunucu gerekir), çevrimdışı Whisper ses tanıma.

## Tests executed + results
- `flutter analyze`: temiz (11 Ara).
- `flutter test test/ibadet_test.dart test/haremeyn_service_test.dart test/konum_ayristir_test.dart test/tercuman_test.dart`: 19/19 (11 Ara).

## Source/rights blockers
- PRH imam çizelgesi: açık API doğrulanmadı.
- Mekke/Medine canlı yayın ve radyo: izinli stream yok → yalnız resmi bağlantı.
- Hutbe metin/çeviri dağıtım izni yok → yalnız özet + kaynağa bağlantı.

## Device measurements
- Test cihazı vivo V2205 (Android 14). Offline çeviri ve TTS ölçümleri Faz 2'de.

## Remaining tasks
- Faz 1'den itibaren kullanıcı onayıyla sırayla.

## Acente katılım kodu (11 Aralık 2026)
- Kod artık **tek kullanımlık ve süreli**: admin kod açarken süre (1 saat / 24 saat / 3 gün / 7 gün) ve isteğe bağlı "kimin için" notu seçer. Aynı anda birden çok açık kod olabilir; her biri kalan süresiyle listelenir, paylaşılır, kopyalanır, iptal edilir. Süresi dolanlar listeden düşer ve silinir.
- Umreci talep açınca kod aynı yazımda silinir (kural `linkCodeOk` bunu şart koşar); ikinci kişi aynı kodu kullanamaz. Eski süresiz kodlar geçersiz.
- Talep kısa profil bilgisi taşır (telefon, giriş yöntemi, cinsiyet, doğum tarihi, uygulama dili, hesap açılış tarihi, kullanılan kod ve notu). Admin kişiye dokununca ayrıntı sayfası açılır; arama, onay ve ret oradan yapılır.
- Kurallar yüklendi; `tool/rules-test/agency_link_rules.test.mjs` 52/52.

## Ezan vakitleri otomatik (11 Aralık 2026)
- Mekke ve Medine vakitleri cihazda hesaplanır (`lib/core/utils/ezan_hesap.dart`, Ümmü'l-Kurâ: sabah 18,5°, ikindi Şafii, yatsı akşam+90 dk, Ramazan'da +120). İnternet ve elle giriş gerekmez; gün Suudi tarihine göre seçilir.
- Doğrulama: `test/ezan_hesap_test.dart`, 2026'nın her günü Aladhan method=4 ile karşılaştırılır (Mekke 2031/2190, Medine 2056/2190 vakit birebir; en büyük fark 2 dk, yalnız birkaç ikindi).
- Kontrol Merkezi › Ezan Vakitleri artık "düzeltme" ekranı: hesaplanan değerler dolu gelir; kaydedilen gün `manual: true` olur ve yalnız o gün için kullanılır; "Otomatiğe dön" düzeltmeyi siler. Eski seed belgeleri (manual yok) yok sayılır.
