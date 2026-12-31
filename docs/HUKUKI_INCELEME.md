# Hukuki metinler incelemesi (KVKK, gizlilik, koşullar)

Tarih: 25 Aralık 2026. Hazırlayan: geliştirme ekibi (Claude ile). **Bu bir avukat görüşü değildir.**
Amacı, metinlerin uygulamanın gerçekte yaptığıyla örtüşüp örtüşmediğini kodu tarayarak göstermek ve
avukatın karar vermesi gereken konuları listelemektir. Son metinler avukat onayından sonra yayımlanmalı.

İncelenen metinler:
- Site: `umrerehberim-web/site/src/content/yasal/{tr,en}/` → gizlilik, kvkk (aydınlatma), acik-riza, kullanim-kosullari; ayrıca hesap silme sayfası ve site formlarındaki KVKK onay kutusu.
- Uygulama: giriş ekranındaki "KVKK Aydınlatma Metni" penceresi (`lib/l10n/parts/auth.json`, `authKvkk*`) ve onay kutusu; arka plan konum açıklaması (`core.json`); konum rızası (`bireysel.json`).

Önem dereceleri: **K** = kritik (yayından önce düzeltilmeli), **Ö** = önemli, **İ** = iyileştirme.

---

## A. Uygulama içindeki KVKK penceresi (en acil)

Giriş ekranında kullanıcıya gösterilen metin eski ve uygulamanın bugünkü haliyle **çelişiyor**. Mağaza
incelemesinde ve olası bir şikâyette en çok bu metne bakılır.

| # | Metinde yazan | Gerçek durum | Derece |
|---|---|---|---|
| A1 | "Konum uygulama aktifken takip edilir, **arka planda veya çıkıldığında izleme yapılmaz**." | Arka plan konum servisi var (Aile Takibi, rehber haritası, Arkadaş Takibi). | **K** |
| A2 | "**Üçüncü kişilerle paylaşılmaz.** Hacktapot Software'in güvenli veri merkezlerinde saklanır." | Veriler Google Firebase'de (ABD, `nam5`), ses LiveKit'te, bildirim FCM'de; acente görüyor. | **K** |
| A3 | Veri sorumlusu: "**Hacktapot** Software" | Site "**Hekzapot** Software" diyor. Unvan her yerde birebir aynı ve tam (ör. "… Ltd. Şti.") olmalı. | **K** |
| A4 | Hukuki sebep: "kullanıcının **açık rızasına** dayanarak" (tümü) | Hesap/hizmet için doğru sebep sözleşmenin ifasıdır (md. 5/2-c). Her şeyi rızaya bağlamak, rıza geri alınınca hizmetin hukuki dayanağını da kaldırır. | **K** |
| A5 | "Konum … **zorunludur**" + aynı metinde açık rıza | Zorunlu tutulan şey "özgür irade" ile verilmiş rıza sayılmaz. | **K** |
| A6 | Onay kutusu: "Aydınlatma Metnini okudum ve **onaylıyorum**", "Reddet / Onaylıyorum" | Aydınlatma bilgilendirmedir, onaylanmaz. Kurul, aydınlatma ile açık rızanın aynı kutuda alınmasını kabul etmiyor. | **K** |
| A7 | Başvuru adresi `support@rihven.com` | Site `kvkk@umrerehberim.com` ve `destek@umrerehberim.com` diyor. Tek ve çalışan bir adres olmalı. | **K** |
| A8 | Yurt dışı: "Google Firebase ve **Cloudflare**" | Site metninde Cloudflare yok, LiveKit adı yok. Liste her yerde aynı olmalı. | Ö |
| A9 | Veriler: T.C. kimlik no, telefon, cinsiyet, yaş | Doğru, ama site metninde cinsiyet ve doğum tarihi yok. | Ö |

**Öneri:** Pencere metni sitedeki aydınlatma metninin kısa özeti olsun, "tamamı için" bağlantısı versin.
Onay kutusu kaldırılıp yerine "Devam ederek aydınlatma metnini okuduğunuzu kabul edersiniz" bilgisi
konsun. Açık rıza gereken işler (aşağıda C) **ayrı** pencerelerde, ilgili özellik ilk açıldığında sorulsun.

## B. Metinlerde hiç geçmeyen veri işlemeleri

Kod taramasında bulundu; hiçbiri aydınlatma veya gizlilik metninde yok.

| # | İşleme | Nerede | Derece |
|---|---|---|---|
| B1 | **SOS:** basınca konum, acenteye ve yakın arkadaşlara bildirim; internetsizken yakındaki telefonlar üzerinden aktarılır (`sos_relay`) | `features/sos` | **K** |
| B2 | **Arkadaş Takibi:** konumun arkadaşlarla paylaşımı; internetsiz modda Bluetooth (BLE) ve yerel ağ | `features/arkadas_takibi` (uçtan uca şifreli, bu yazılmalı) | **K** |
| B3 | **Mesajlaşma:** sohbet ve mesaj içerikleri sunucuda saklanıyor (uçtan uca şifreli **değil**) | `features/mesajlar`, Firestore `sohbetler` | **K** |
| B3a | **İnternetsiz mesajlaşma (26 Aralık 2026):** internet yokken mesaj (yazı, konum, gönderen adı ve kimliği) Bluetooth ve yerel ağ üzerinden yakındaki Rıhven telefonlarına şifreli gider ve 24 saate kadar onlarda aktarılmak üzere bekler. İçeriği yalnız alıcı açabilir (grup: acentenin ortak anahtarı; birebir: iki kişinin anahtarı). Açık anahtarlar sunucuda (`chat_pubs`, `sos_pubs`). Gelen mesajlar telefonda şifreli depoda 7 gün tutulur; gönderen internete çıkınca mesaj sunucuya yazılır. Metne "yakındaki telefonlar üzerinden şifreli aktarım" ve saklama süreleri eklenmeli | `features/mesajlar/mesh` | **K** |
| B4 | **Konuşma tanıma:** Tercüman ve "Ayet dinle" mikrofonla konuşmayı yazıya çeviriyor; Android'de Google'ın, iPhone'da Apple'ın konuşma servisi sesi işleyebilir | `speech_to_text` | **K** |
| B5 | **Crashlytics:** çökme kayıtları Google'a | `firebase_crashlytics` | Ö (genel "hata kayıtları" diye geçiyor; sağlayıcı adı yazılmalı) |
| B6 | **En yakın cami:** kullanıcının konumu OpenStreetMap Overpass sunucularına (AB) gönderiliyor. Rusya'daki yedek sunucu bu incelemede **koddan çıkarıldı** | `features/cami` | Ö |
| B7 | Harita karoları: OpenStreetMap (IP ve bakılan bölge) | `flutter_map` | İ |
| B8 | Hava durumu **MET Norway** (`api.met.no`; yalnız Mekke/Medine koordinatı ve IP gider, CC BY 4.0, atıf zorunlu). Döviz **ExchangeRate-API** (`open.er-api.com`), yedek **fawazahmed0 exchange-api** (jsDelivr ve Cloudflare Pages üzerinden); kişisel veri gönderilmez, yalnız IP. Cuma bilgisi thegatetoharamain; dua kitabı görselleri uygulama paketinde (dış sunucu yok). Tercüman çevirisi cihazda (**Google ML Kit**): metin cihazdan çıkmaz, dil modeli Google'dan iner (ML Kit'in teşhis/kullanım ölçümleri ayrıca teyit edilmeli); çevrimiçi Google çeviri ucu kaldırıldı | çeşitli | İ (kişisel veri gitmiyor; "konum gönderilmez, yalnız IP" diye yazılabilir) |
| B9 | **Esnaf:** QR ile indirim, sadakat puanı, harcama geçmişi (cüzdan), kupon, işletme değerlendirmeleri | `features/esnaf`, `cuzdan`, `shops` | **K** |
| B10 | **Risk incelemesi:** şüpheli işlemlerin otomatik alarmla işaretlenmesi | Kontrol Merkezi › Risk | Ö (md. 11/1-g, "otomatik analiz" hakkı; alarm sonrası insan kararı verildiği yazılmalı) |
| B11 | **Toplu Hatim:** grup adı/niyet, üyeler; şikâyet ve engelleme | `features/hatim` | Ö |
| B12 | **Rehber hesabı ve rehber başvurusu** (sitede belge yükleme, 10 MB) | site formları, `features/rehber` | Ö |
| B13 | Site formları (acente demo, esnaf başvurusu, rehber başvurusu) Firestore'a yazılıyor (ABD) | `site/src/lib/form.ts` | Ö |
| B14 | Apple ile giriş | giriş ekranı | Ö |
| B15 | Telsiz **internetsiz modu**: bir telefonun Wi-Fi ağı üzerinden cihazdan cihaza ses | `features/telsiz/local` | İ |

## C. Hukuki dayanak ve rıza

**C1 (K) Yurt dışına aktarım artık açık rızayla yapılamıyor.** 7499 sayılı Kanunla değişen KVKK md. 9
(1 Haziran 2024'ten beri) düzenli aktarımı yeterlilik kararına ya da **uygun güvencelere** (en sık:
Kurul'un **standart sözleşmesi**) bağlıyor. Açık rıza yalnız arızi (ara sıra olan) aktarımlarda geçerli.
Firebase'e her gün yapılan aktarım düzenli aktarım. Metinlerdeki "yurt dışına aktarıma açık rıza
veriyorum" maddesi bu yüzden **dayanak olamaz**.
- Yapılacak: Google (Firebase), LiveKit ve varsa Cloudflare için KVKK standart sözleşmesi imzalanabiliyor mu bakılmalı. İmzalanırsa **5 iş günü içinde Kurum'a bildirim** yapılmalı.
- Kalıcı çözüm: kendi sunucumuza geçiş (`docs/POSTGRES_GECIS.md`). Sunucu **Türkiye'de** olursa veritabanı yurt dışı aktarımı kalkar. Kalanlar FCM (bildirim), LiveKit (ses), Google/Apple girişi ve Crashlytics. **Plesk sunucusunun konumu bu yüzden önemli.**

**C2 (K, avukata) Dini inanca ilişkin veri.** Umre yolculuğu, hatim üyeliği ve ibadet takibi kişinin dini
inancını gösterebilir. Bu **özel nitelikli kişisel veri** sayılabilir (KVKK md. 6). Ticari bir uygulama
için geçerli dayanak büyük olasılıkla açık rızadır. Konunun nasıl ele alınacağı avukatla netleşmeli.
Örneğin hesap açılışında ayrı ve açık bir rıza gerekebilir. Bu karar VERBİS'i de etkiler (C6).

**C3 (K) Aydınlatma ve açık rıza ayrı olmalı.** Site formlarındaki kutu ("aydınlatma metnini okudum;
verilerimin işlenmesini kabul ediyorum") başvurunun işlenmesi için rıza istiyor. Başvuru sözleşme
öncesi işlemdir (md. 5/2-c), rıza gerekmez. Gerekmediği yerde rıza istemek Kurul'ca yanıltıcı sayılıyor.
Kutu yerine bilgilendirme cümlesi konmalı. Açık rıza metnindeki "Aydınlatma metnini okudum ve
anladım" girişi de çıkarılmalı.

**C4 (Ö)** Her açık rıza konusu tek tek ve ayrı onayla alınmalı: konum paylaşımı (arka plan dahil),
dini inanç verisi (C2'ye göre). Adımsayar rıza gerektirmez: veri yalnız cihazda kalır, yalnız Android etkinlik izni istenir. Kodda konum rızası `location_consent` alanı
var. Diğerleri için de sürüm ve tarihle kayıt tutulmalı (ispat yükü veri sorumlusunda).

**C5 (Ö) Çocuklar.** Play beyanı 18+ olacak, metin ise "18 yaş altı veli gözetiminde, 13 yaş altından
bilerek veri toplamayız" diyor. Acente aile olarak gelen **çocukları** da kaydedebilir. Çocuk verisi için
veli onayı ve acentenin bu konuda yükümlülüğü (C7) metne ve acente sözleşmesine yazılmalı.

**C6 (Ö, avukata) VERBİS.** Kurul'un 2022 kararıyla 50'den az çalışanı ve 100 milyon TL'den az bilançosu
olanlar kayıttan muaf. Ama **asıl faaliyeti özel nitelikli veri işlemek** olanlar muaf değil. C2'deki
değerlendirmeye bağlı. Kayıt gerekiyorsa **Kişisel Veri Saklama ve İmha Politikası** da hazırlanmalı.

**C7 (Ö) Acente ile rol dağılımı.** Acentenin kendi yolcularının verisini (T.C. kimlik no, oda, konum)
Rıhven'e girmesinde acente büyük olasılıkla **veri sorumlusu**, Rıhven ise acente adına **veri işleyen**.
Acentelerle KVKK md. 12'ye uygun bir veri işleme sözleşmesi yapılmalı. Acente kendi yolcusunu kendisi
aydınlatmalı. Metinler bu ayrımı yapmıyor.

## D. Gizlilik politikasındaki diğer hatalar

| # | Konu | Derece |
|---|---|---|
| D1 | "Web ödemeleri **PayTR**": PayTR kaldırıldı. Satın alma yalnız Google Play / App Store'da. | **K** |
| D2 | Şirket unvanı, adres, vergi, MERSİS **boş** (`[ŞİRKET UNVANI]`); sayfada "TASLAK" yazıyor. | **K** |
| D3 | Saklama süresi genel ("hesap açık olduğu sürece"). Veri türüne göre süre tablosu olmalı: konum, mesaj, SOS, satın alma (vergi mevzuatı 10 yıl), giriş kayıtları, başvuru formları, çökme kayıtları. | Ö |
| D4 | "Ziyaret istatistikleri çerezsiz tutulur": sitede istatistik aracı yok. Ya araç eklenmeli ya cümle çıkarılmalı. Site `localStorage` kullanıyor (dil tercihi, acente paneli girişi). Bunlar zorunlu teknik kayıtlar diye yazılmalı. | İ |
| D5 | Sunucuya geçince "veritabanı: Hekzapot sunucuları, [ülke]" diye güncellenmeli (`docs/KESME_PROVASI.md` adımlarına eklendi). | Ö |
| D6 | **Arapça** metin yok: uygulama Arapça sunuluyor, mağaza metni de Arapça olacak. | Ö |
| D7 | Konuşmalar "sunucuda saklanmaz" (telsiz): doğru, LiveKit'te kayıt kapalı. Konuşma tanıma (B4) ayrıca yazılmalı. | İ |

## E. Kullanım koşulları ve tüketici hukuku

**E1 (K, avukata) Full Umre Paketi.** Uçak, vize, otel ve ulaşımı içeren umre paketini satmak Türkiye'de
**seyahat acentesi belgesi (TÜRSAB, A grubu)** ve umre organizasyonu için **Diyanet İşleri Başkanlığı
yetkisi** gerektiriyor (Hac ve umre organizasyonlarına ilişkin yönetmelik). Ayrıca Paket Tur Sözleşmeleri
Yönetmeliği uygulanıyor. Hekzapot Software bu belgelere sahip değilse paket, yetkili bir acentenin
ürünü olarak ve **o acentenin adıyla** satılmalı. Rıhven yalnız aracı/yönlendirici olabilir. Sitedeki
"1.500 $" fiyatı ve "Satın al" düğmesi de buna göre değişmeli. Bu konu avukatla **yayından önce**
netleşmeli.

**E2 (Ö) Cayma hakkı.** Umre ve Aile paketleri dijital hizmettir. Mesafeli Sözleşmeler Yönetmeliği
md. 15/1-ğ'deki istisna, satın alma anında tüketicinin onayıyla hemen ifaya başlandığının
gösterilmesine bağlı. Sepet ekranına "Paket hemen etkinleşir; cayma hakkı bulunmaz" bilgisi ve
koşullara bu madde eklenmeli. Mağaza iade süreci ayrıca geçerli.

**E3 (Ö)** Kullanıcı içeriği (hatim, mesaj, değerlendirme) için içerik kuralları ve kaldırma usulü,
koşullarda var ama mesaj ve değerlendirmeleri de kapsayacak şekilde genişletilmeli.

**E4 (İ)** "Sorumluluğun sınırlandırılması": tüketiciye karşı ağır kusur ve kast sorumluluğu
sınırlanamaz. "Kanunun izin verdiği ölçüde" ifadesi korunmalı.

**E5 (İ)** Esnaf ve acenteler için ayrı **iş ortaklığı sözleşmeleri** (komisyon, veri işleme,
indirim yükümlülüğü) hazırlanmalı. Bunlar kullanım koşullarının parçası değil.

## F. Yurt dışı mevzuat (bilgi için, avukata)

- **Suudi Arabistan PDPL:** Mekke-Medine esnafının (yetkili adı, telefon) ve Suudi Arabistan'da bulunan kullanıcıların verisi bu kanuna girebilir.
- **AB GDPR:** Almanya, Hollanda gibi ülkelerdeki gurbetçilere hizmet sunulursa GDPR uygulanabilir (AB temsilcisi, ayrı bilgilendirme).

## G. Mağaza formları

Play "Veri güvenliği" formu ve App Store "App Privacy" bilgisi bu metinlerle **birebir** aynı olmalı.
Mağazalar uyuşmazlığı ret sebebi sayıyor. B listesindeki her veri bu formlarda da işaretlenmeli:
konum, ad, e-posta, telefon, kullanıcı kimliği, satın alma, mesajlar, ses (konuşma tanıma), kullanıcı
içeriği, çökme kayıtları.

Play, arka plan konum izninden önce **belirgin bir açıklama** istiyor: hangi veri, uygulama kapalıyken
de toplandığı, ne için kullanıldığı, kimlerle paylaşıldığı. Uygulamadaki açıklama (`coreBackgroundLocationMessage`)
yalnız "rehberinizin sizi görebilmesi" diyor. Aile Takibi ve Arkadaş Takibi de eklenmeli.

---

## Durum (25 Aralık 2026, ikinci tur)

**Yapıldı** (site `umrerehberim-web`, uygulama `umrerehberim`):
- Şirket bilgisi: HEKZAPOT SOFTWARE, Bahçesaray Mah. Necmettin Erbakan Blv. No: 13/2, Merkez / Aksaray; Aksaray Vergi Dairesi. KVKK başvuru: `info@rihven.com`, `hekzapotsoftwaree@gmail.com`. MERSİS satırı boşsa gösterilmiyor.
- Dört metin baştan yazıldı, **TR, EN ve AR** (`site/src/content/yasal/{tr,en,ar}/`). Arapça sayfa artık Arapça metni gösteriyor. Metinler son mimariye göre yazıldı: veritabanı **Türkiye'de** (Bulutova); yurt dışı yalnız Google, Apple, LiveKit, OpenStreetMap.
- A1–A9: uygulama içi pencere yeni metinle; "Hacktapot" düzeldi; onay kutusu "okudum" oldu, düğmeler "Okudum / Kapat"; pencereden tam metne bağlantı. Metin sürümü `2026-12-v2`.
- B1–B15: tüm işlemeler aydınlatma ve gizlilik metninde.
- C1: aktarım dayanağı md. 9 güvenceleri; açık rıza maddesi kaldırıldı. C3: site formlarındaki rıza kutusu yerine aydınlatma cümlesi. C4: açık rıza konuları ayrı (konum, SOS, dini inanç); adımsayar gizlilik metninde "yalnız cihazda" diye yazıldı. C5, C7: çocuk ve acente rolü yazıldı.
- D1–D7, E1–E4: PayTR çıktı, saklama tablosu, Full Umre yetkili acente üzerinden, cayma hakkı maddesi; satın alma ekranına cayma bilgisi eklendi.
- G: profil ve misafir profiline "Gizlilik ve yasal metinler" (dört belge, dile göre); arka plan konum açıklaması Play'in istediği içerikte.

**Bekleyen:**
1. **Avukat onayı:** metinler hâlâ "TASLAK" rozetli. Özellikle E1 (Full Umre: TÜRSAB/Diyanet), C2 (dini inanç verisi), C6 (VERBİS), C1 (Google ve LiveKit ile KVKK standart sözleşmesi ve Kurum'a 5 iş günü içinde bildirim), E2 (cayma için ayrı onay kutusu gerekir mi).
2. **Dini inanç rızası ekranı:** metinde ayrı açık rıza olarak yazıldı; uygulamada ayrı rıza ekranı henüz yok. Avukat C2'yi onaylayınca eklenir (aksi hâlde metinden çıkarılır).
3. **Unvan:** vergi numarası 11 haneli (şahıs işletmesi). TTK md. 41 gereği şahıs işletmesinin ticaret unvanında işletme sahibinin adı ve soyadı bulunur; mali müşavir ile tam unvan teyit edilmeli. Vergi numarası (T.C. kimlik numarası olabileceği için) sitede gösterilmedi.
4. **Alan adı:** e-postalar ASCII `rihven.com` ile yazıldı. "rıhven" (noktasız ı) alan adı uluslararası alan adıdır (IDN); e-postada sorun çıkarabilir. `rihven.com` ve `rıhven.com` alındı (ikincisi siteye yönlenir). Uygulamadaki site adresi `https://www.rihven.com` (`lib/core/config/site_config.dart`).
5. **Mesaj saklama:** metin "hesap ya da içerik silinene kadar" diyor; sohbet silme ve hesap silmede mesajların gerçekten silindiği sunucuda kontrol edilmeli. Crashlytics saklama süresi (90 gün) Firebase konsolunda doğrulanmalı. Başvuru formları için 1 yıllık silme işi yazılmalı.
6. **Test dönemi:** şu an Firebase (ABD) yalnız test verisiyle kullanılıyor. Herkese açık yayın, sunucuya geçişten **sonra** olmalı; metinler o mimariyi anlatıyor.
7. Mağaza formları (Play Veri güvenliği, App Store App Privacy) bu metinlerle aynı içerikte doldurulacak.

## Yapılacaklar sırası (ilk tur, arşiv)

1. **Sizden bilgi:** şirketin tam unvanı, adresi, vergi dairesi/no, MERSİS; tek KVKK başvuru adresi ve
   alan adı (rihven.com mı?); sunucunun hangi ülkede olacağı.
2. **Avukat kararları:** E1 (Full Umre), C2 (dini inanç verisi), C6 (VERBİS), C1 (standart sözleşme), C7 (acente rolü).
3. **Biz yazarız** (avukata taslak olarak): aydınlatma metni, gizlilik politikası, açık rıza metinleri
   (konuya göre ayrı), kullanım koşulları; TR, EN, AR. Uygulama içi pencere, onay kutusu, arka plan
   konum açıklaması ve sepet cayma bilgisi buna göre güncellenir.
4. Avukat onayı → sitede ve uygulamada yayın → mağaza formları aynı içerikle doldurulur.
5. Sunucuya geçişte D5 ve C1 güncellemesi.

Koddan yapılan düzeltme: "En yakın cami" sorgusundaki Rusya'daki yedek sunucu (maps.mail.ru) çıkarıldı;
kullanıcının konumu artık yalnız AB'deki OpenStreetMap sunucularına gidiyor.

---

## Ek (31 Aralık 2026): bireysel konaklama ve acil durum kişisi

- **İşlenen veri:** bireysel hesapta kullanıcının kendisinin girdiği telefon, şehir/ülke, seyahat tarihleri, Mekke/Medine oteli (ad, adres, telefon, konum, oda, giriş-çıkış) ve acil durum kişisinin adı ile telefonu. Kimlik/pasaport numarası alınmaz. Tüm alanlar isteğe bağlı.
- **Saklama:** `users/{uid}/konaklama/bilgi` ve cihaz önbelleği. Okuyan: kullanıcının kendisi, süper admin, destek. Hesap silmede silinir.
- **Uygulama içi:** `authKvkkDataBody`, `authKvkkPurposeBody` güncellendi; formda ayrıca bilgilendirme var.
- **Yapılacak (site, `umrerehberim-web`):** TR/EN/AR aydınlatma ve gizlilik metinlerine aynı veri kategorileri, amaç ve saklama süresi eklenmeli; Play "Veri güvenliği" / App Privacy formu güncellenmeli. Acil durum kişisi üçüncü kişi verisidir (avukata sorulacak). Metin sürümü (`currentKvkkVersion`) yeniden onay ekranı olmadığından artırılmadı.

## Ek (31 Aralık 2026): dış servis değişiklikleri

- Hava durumu Open-Meteo yerine MET Norway; döviz Yahoo Finance yerine ExchangeRate-API ve fawazahmed0; tercüman çevirisi yalnız cihazda (ML Kit). Harita karoları OpenStreetMap'ten (IP ve görüntülenen bölge).
- **Uygulama içi:** `authKvkkAbroadBody` güncellendi (harita, döviz ve hava servisleri).
- **Yapılacak (site, `umrerehberim-web`):** TR/EN/AR gizlilik ve aydınlatma metinlerindeki yurt dışı sağlayıcı listesi aynı şekilde güncellenmeli.
