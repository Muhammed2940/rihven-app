# Nakkaş tasarım incelemesi

Hiçbir dosyayı değiştirmedim. İnceleme koddan yapıldı; cihazda veya tarayıcıda görsel test yapmadım. "Doğrulanmalı" dediklerim ekranda kontrol edilmeli. Uygulama yolları `C:\dev\umrerehberim`, `site/…` yolları `C:\dev\umrerehberim-web\site` altındadır.

## Yüksek öncelik

1. **`site/public/img/logo.webp`, `logo-koyu.webp`, `public/logo.png`, `og.png`**: Site hâlâ eski logoyu (uçak ve Kâbe) kullanıyor, uygulama ise yeni Rıhven logosuna geçmiş. → Dört görseli yeni logodan üret. `site/src/components/Logo.astro:2` yorumunu ve `:12` en-boy oranını güncelle. Uygulamadaki logo değişikliği henüz commit edilmemiş.
2. **`lib/features/dualar/widgets/dua_sayfasi.dart:109,475,485`**: Şavt sayacı onaysız sıfırlanıyor. "+1" düğmesine uzun basmak da sıfırlıyor; yaşlı bir kullanıcı tavafın ortasında sayıyı kaybedebilir. → Uzun basmayı kaldır, sıfırlamaya onay ekle (`zikirmatik.dart:116`'daki gibi).
3. **`lib/features/main/screens/main_screen.dart:67-79`**: Alt menüde yalnız seçili sekmenin adı görünüyor, diğer dördü sadece ikon. → Etiketleri hep gösteren `NavigationBar` kullan.
4. **`lib/features/home/screens/home_screen.dart:252,286`**: Kaydırıcılar sabit yükseklikte (232 ve 218). Büyük sistem yazısında taşma riski yüksek (doğrulanmalı). → Yüksekliği `textScaler` ile büyüt.
5. **`home_screen.dart:336-341`**: Hızlı erişim 4 sütunlu ve sabit oranlı (0.7). Uzun etiketler kesilir. → Yazı ölçeği 1.3'ü geçince 3 sütuna in.
6. **`lib/features/home/widgets/quick_action_card.dart:124`, `ezan_vakitleri.dart:203,264`**: Ana kullanım yazıları 11.5–12.5 punto. `FittedBox` büyütülen yazıyı geri küçültüyor. → En az 14 punto yap, vakitleri gerekirse iki satıra böl.
7. **`lib` geneli**: 11.5 punto ve altında 114 sabit yazı boyutu var. Örnekler: `hava_durumu_card.dart:91`, `duyurular.dart:69`, `takvim_screen.dart:236`, `doviz_kurlari.dart:189`. → `AppTextStyles` içine en küçüğü 13 olan bir ölçek koy; önce misafir ekranlarını taşı.
8. **`dua_sayfasi.dart:134-163,299-340`**: Dua ekranında yazı boyutu ayarı yok. → A− / A+ düğmesi ekle (Arapça, okunuş ve anlam birlikte büyüsün).
9. **`dua_sayfasi.dart:246-251`**: Altın zemin üzerine beyaz rakam; kontrast 2.62:1. → `AppColors.onAccent` kullan.
10. **`lib/features/dualar/screens/zikirmatik.dart:34,423-430`**: Altın tema seçilince beyaz sayaç ve yazı zor okunuyor (2.62:1). → Altını listeden çıkar veya o temada koyu yazı kullan.

## Orta öncelik

11. **`lib/core/theme/app_theme.dart:49`**: `textMuted` krem zeminde 4.29:1, nane zeminde 3.93:1; AA sınırı 4.5. → `#4A6558` civarına koyulaştır.
12. **`app_theme.dart:53`**: `warning` beyaz üzerinde 3.64:1. → Yazıda daha koyu bir ton kullan.
13. **`dua_sayfasi.dart:181-211`**: Bölüm çipleri yaklaşık 40 px yüksekliğinde ve sabit 56 px kutuda. → Dokunma alanını en az 48 px yap.
14. **`doviz_kurlari.dart:197`, `hava_durumu_card.dart:95`, `lib/common/widgets/auth_access_widgets.dart:105`, `ihtiyac_listesi_screen.dart:302`, `cuzdan_screen.dart:468`**: `VisualDensity.compact` dokunma alanını küçültüyor. → Kaldır.
15. **`lib/features/home/screens/dualar.dart:230`, `takvim_screen.dart:220`, `doviz_kurlari.dart:67`**: `GestureDetector` basma geri bildirimi vermiyor, ekran okuyucuya seçili durumu bildirmiyor. → `InkWell` ve `Semantics(button, selected)` kullan.
16. **`lib/features/home/widgets/yolculuk_vakti_card.dart:190,207,280,372`**: Renkli degrade üzerinde 11–12.5 punto, yarı saydam yazı. → Opak beyaz ve en az 13 punto yap.
17. **`cc_finance_screen.dart:697`, `control_center/shared/cc_widgets.dart:266`**: `Alignment.centerLeft` yüzünden Arapçada çubuklar ters taraftan dolabilir. → `AlignmentDirectional.centerStart`.
18. **`tercuman_screen.dart:446`, `yolculuk_bilgilerim_screen.dart:128`**: Sol/sağ sabit boşluk ve hizalama. → `EdgeInsetsDirectional` ve `AlignmentDirectional`.
19. **`hutbe_okuyucu_screen.dart:232`, `ayet_ara_screen.dart:118`, `ayet_dinle_sheet.dart:227`, `onemli_yerler_screen.dart:157`, `otelim_widgets.dart:177`**: `only(left:)` Arapçada aynalanmıyor. → `start:` kullan.
20. **`home_screen.dart:251-261`**: Kaydırıcıların Arapçada kaydırma yönü ve nokta sırası doğrulanmalı. → Gerekirse `Directionality` değerine göre ters çevir.
21. **`app_theme.dart:87-93`**: Temada kart yarıçapı 12, kodda ise 16 (133 kez), 14, 12, 20 ve 18 karışık; toplam 22 farklı değer var. → `AppRadius` tanımla (örn. 12 / 16 / 24).
22. **`lib/app/app_theme.dart:4`**: Ortak `cardDecoration` neredeyse kullanılmıyor, her ekran kendi gölgesini yazıyor. → Tek bir `AppCard` veya `AppShadows` tanımla.
23. **`site/src/styles/global.css:28-42`**: "Uygulamayla birebir" deniyor ama zemin, altın, koyu altın, krem ve açık altın farklı. → `AppColors` değerleriyle eşitle.
24. **`global.css:15-47,75-86`**: Site başlıkları Merriweather, uygulama sistem yazısı kullanıyor. → Ortak başlık yazısına karar ver; uygulamaya Merriweather eklemek veya siteyi sadeleştirmek.
25. **`global.css:70-72`**: Odak çerçevesi (`sage`) açık zeminde 2.0–2.3:1. → `emerald-600` yap, koyu zeminde altın kullan.
26. **`site/src/layouts/Base.astro:41-42`**: Favicon ve Apple ikonu, geniş boşluklu `og.png`. → Kırpılmış ayrı ikon dosyaları üret.
27. **`site/src/components/Header.astro:20-24`**: 26 punto, tek satıra zorlanan site adı dar telefonda taşabilir (doğrulanmalı). → Mobilde 20 punto.

## Düşük öncelik

28. **`lib/main.dart:172`**: Karanlık mod yok; `Colors.white` her yere sabit yazılmış. → Şimdilik gerekmez, yeni kodda `colorScheme.surface` kullan.
29. **`login.dart:491`, `user_type_selector.dart:78`**: `#E6DCC6` iki yerde tekrar ediyor. → `AppColors` içine al.
30. **`lib/common/widgets/osm_map.dart:43-84`, `all_locations_map_view.dart:225`, `user_selection_view.dart:79-88`**: Tema dışı `Colors.grey` ve `black87`. → Eski konum için ortak bir renk tanımla.
31. **`cc_platform_settings_screen.dart:246`, `onemli_yerler_screen.dart:249`**: Sabit `black54` ve bordo tonu. → Tema rengi kullan.
32. **`rehber_iletisim.dart:183`, `technical_support_screen.dart:144`, `credentials_sheet.dart:166`**: İki farklı WhatsApp yeşili var. → Tek sabit.
33. **`cc_finance_screen.dart:738`, `hicri_takvim_screen.dart:220`, `kible_cards.dart:300`**: 9–9.5 punto yazı. → En az 12.
34. **`global.css:121,182`**: `.dugme-altin` iki kez tanımlı, renkleri elle yazılmış. → Birleştir, tema değişkenlerini kullan.
35. **`site/src/components/Footer.astro:58`, `Header.astro:60`**: Bağlantı yüksekliği 36 px. → `min-h-11`.
36. **`site/src/pages/[...dil]/acente.astro:125-183`, `hesap-silme.astro:70-129`**: Telefon ve panel maketlerinde 10–12 punto yazı. → Süs ise `aria-hidden`, bilgi taşıyorsa büyüt.

## İlk yapılacaklar

1. Sitedeki logo, favicon ve `og.png` dosyalarını yeni logoyla değiştir (1, 26).
2. Şavt sayacındaki kazara sıfırlamayı kapat (2).
3. Alt menüde tüm etiketleri göster (3).
4. Telefonda en büyük yazı boyutuyla ana sayfayı test et; kaydırıcı, ızgara ve küçük yazıları düzelt (4–7).
5. Kontrastı düzelt (`textMuted`, altın üstü beyaz) ve dua ekranına yazı büyütme ekle (8–11).
