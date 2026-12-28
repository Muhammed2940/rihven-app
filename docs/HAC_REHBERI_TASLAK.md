# Hac Rehberi – içerik taslağı (onay için)

Hükümler Hanefî mezhebine göredir, Şâfiî farkları "Şâfiî:" notuyla verilir.
Kaynak satırı (ilmihal ile aynı üslup): Diyanet İşleri Başkanlığı, *Hac ve Umre İlmihali*; *İlmihal I*; Mevsılî, *el-İhtiyâr*; Nevevî, *Minhâc*. Diyanet Fetva Hattı: 190.
Bölümler `assets/hac/hac_tr.json` içinde ilmihal JSON düzeninde olacak: `konular[].bloklar[]` (p, baslik, liste, not, tablo, dua).

---

## 1. Hac nedir, kimlere farzdır?
- Haccın tanımı. Ömürde bir kez farzdır (Âl-i İmrân 3/97).
- Şartları: Müslüman, akıllı, ergen, hür ve sağlıklı olmak; yol ve geçim imkânı bulmak.
- Kadın için mahrem/güvenli yol şartı Diyanet'in güncel görüşüne göre yazılacak.
- Farzları: ihram (şart), Arafat vakfesi, ziyaret (ifâda) tavafı.
- Vacipleri: Müzdelife vakfesi, sa'y, cemreler, tıraş, veda tavafı, temettu/kıran haccında kurban.
- Şâfiî: rükünler ihram, vakfe, tavaf, sa'y ve tıraştır. Mina'da ve Müzdelife'de gecelemek vaciptir.

## 2. Hac türleri
- **İfrad:** Yalnız hac için ihrama girilir, kurban gerekmez.
- **Temettu:** Önce umre yapılır, ihramdan çıkılır, 8 Zilhicce'de hac için yeniden ihrama girilir, şükür kurbanı vaciptir. Türk hacılarının çoğu bu türü yapar.
- **Kıran:** Umre ve hac tek ihramla yapılır, kurban vaciptir.
- Karşılaştırma tablosu: niyet, ihram sayısı, kurban, tavaf/sa'y sayısı.

## 3. Mikat ve ihram
- Mikat yerleri:
  - Zülhuleyfe (Âbâr-ı Ali): Medine'den gelenler
  - Cuhfe/Râbiğ: Türkiye'den doğrudan Cidde'ye uçanlar (uçakta ihrama girilir)
  - Karnü'l-menâzil, Yelemlem, Zâtü ırk
- İhrama giriş adımları mevcut **İhrama Girme** ekranına bağlanacak (`/ihrama-girme`).
- Hac niyeti ve Telbiye (Arapça, okunuş, anlam).
- İhram yasakları kısa özet + mevcut ekrana bağlantı.

## 4. Gün gün hac (zaman çizelgesi kartları)
- **7 Zilhicce:** Hazırlık. Mekke'de hutbe dinlenir, Mina için çanta hazırlanır.
- **8 Zilhicce (Terviye):**
  - Temettu yapanlar Mekke'de hac için ihrama girer, Mina'ya gidilir.
  - Mina'da kalmak sünnettir. Türk kafilesi çoğunlukla doğrudan Arafat'a geçer, bu not edilecek.
- **9 Zilhicce (Arefe):**
  - Öğleden sonra Arafat vakfesi yapılır (haccın en önemli farzı). Vakfenin vakti zevalden bayram sabahı fecre kadardır.
  - Öğle ve ikindi cem-i takdim ile kılınır (Hanefî'de şartlarıyla).
  - Akşamdan sonra Müzdelife'ye geçilir.
- **Müzdelife (bayram gecesi):**
  - Akşam ve yatsı cem-i tehir ile kılınır, gece orada geçirilir.
  - Fecirden sonra vakfe yapılır (vacip). Cemre taşları toplanır (nohut büyüklüğünde, 49 veya 70).
- **10 Zilhicce (Bayramın 1. günü):**
  - Büyük (Akabe) cemreye 7 taş atılır, ilk taşla telbiye kesilir.
  - Temettu/kıran yapan kurban keser.
  - Tıraş olunur, ilk tahallül (eşle ilgili yasak dışındaki yasaklar kalkar).
  - Ziyaret tavafı yapılır, ardından sa'y.
  - Sıra: Hanefî'de cemre → kurban → tıraş (temettu/kıran için vacip sıra).
- **11–12 Zilhicce:**
  - Zevalden sonra küçük, orta ve büyük cemreye 7'şer taş atılır.
  - 12'sinde gün batmadan Mina'dan ayrılmak caizdir. 13'üne kalan o gün de atar.
- **Veda tavafı:** Mekke'den ayrılırken yapılır. Âdetli kadından düşer.

## 5. Mekânlar
- Mina, Arafat (Cebel-i Rahme, Nemire Camii), Müzdelife (Meş'ar-i Haram), Cemerât köprüsü, Muhassir vadisi (hızlı geçilir).
- Her mekânda kısa tarihçe, ne yapılır, sınır uyarısı ("Arafat sınırının dışında vakfe geçersizdir" vb.).
- Varsa çevrimdışı harita ve rota simülasyonuna bağlantı verilecek (`/cevrimdisi-haritalar`, `/rota-simulasyonu`).

## 6. Dualar (Arapça + okunuş + anlam + kaynak)
- Telbiye (Buhârî, Hac 26)
- Arafat duası: "Lâ ilâhe illallâhu vahdehû lâ şerîke leh…" (Tirmizî, Deavât 122)
- Müzdelife'de Meş'ar-i Haram'da zikir (Bakara 2/198) ve "Rabbenâ âtinâ…" (Bakara 2/201)
- Cemre atarken: "Bismillâhi Allâhu ekber"
- Kurban keserken: "Bismillâhi Allâhu ekber" ve "Allâhümme minke ve leke"
- Zemzem içerken ve veda tavafında okunacak dualar
- Dua bölümü mevcut dualar ekranının bileşenlerini kullanacak.

## 7. Cezalar (dem, sadaka, bedene)
- Tablo: hangi ihlalde ne ceza gerekir (koku, dikişli elbise, tıraş, vacip terki, vakfeyi kaçırma).
- Not: "Şüphede kafile din görevlisine danışın."

## 8. Dikkat edilmesi gerekenler
- Sıcak çarpması, su, şemsiye, gölge, gün içinde dinlenme.
- Kalabalıkta kafileden ayrılmamak, cemrelerde saat seçimi, kayıp olursa SOS / Otelim ekranı.
- Kadınlara özel: âdet hâlinde tavaf dışında her şey yapılır; ziyaret tavafı bekletilir.
- Yaşlı ve engelliler: vekâletle taş atma, tekerlekli sandalye ile tavaf.
- Kurban vekâleti ve banka kuponu.

## 9. Hazırlık ve yapılacaklar (işaretlenebilir liste)
- **Evrak:** pasaport (en az 6 ay), vize, Diyanet kayıt belgesi, kafile kartı, sağlık raporu.
- **Sağlık:** menenjit aşısı (zorunlu), grip aşısı, düzenli ilaçlar ve reçetesi.
- **Bavul:** 2 takım ihram, kemer, kapalı olmayan terlik, şemsiye, küçük çanta, taş kesesi, yedek gözlük, powerbank.
- **Manevi:** helalleşme, borç ödeme, vasiyet, niyet.
- Liste telefonda saklanacak (SharedPreferences), ilerleme çubuğu gösterilecek.

---
**Onay için sorular:**
1. Bölüm sırası ve kapsamı uygun mu? Eklemek veya çıkarmak istediğin konu var mı?
2. Giriş kartı nerede olsun: İbadet sekmesi mi, ana sayfa hızlı işlemler mi, yoksa ikisi de mi?
3. Hac takvimi (Zilhicce tarihleri) yıl yıl otomatik hesaplansın mı (hicri takvim ekranı var)?
