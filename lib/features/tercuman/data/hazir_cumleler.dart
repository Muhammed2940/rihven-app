import 'package:flutter/material.dart';

import '../../info_screen/data/l10n_text.dart';

/// Hazır cümleler (şartname §6): AI serbest üretimi değil, sabit TR–AR çiftleri.
///
/// Latin okunuş Türkçe harflerle.
///
/// Arapçada fiil ve sıfatlar cinsiyete göre değişir. Türkçede bu ayrım yok, bu yüzden her
/// cümlenin varsayılan metni müzekker (eril) kalıptır; değişen cümlelerde müennes (dişil)
/// kalıp ayrıca yazılmıştır:
/// - [konusanK]: konuşan kadınsa ("أنا تائه" → "أنا تائهة").
/// - [muhatapK]: konuşulan kişi kadınsa ("من فضلكَ" → "من فضلكِ", "ساعدني" → "ساعديني").
/// - [ikisiK]: ikisi de kadınsa (yalnız iki ayrımın aynı cümlede birleştiği yerlerde).
enum Cinsiyet { erkek, kadin }

class HazirCumle {
  const HazirCumle(this.tr, this.ar, this.okunus, {required this.en, this.konusanK, this.muhatapK, this.ikisiK});

  final String tr;

  /// İngilizce karşılık (uygulama dili İngilizce iken gösterilen anlam).
  final String en;
  final String ar;
  final String okunus;

  /// (Arapça, okunuş) çiftleri; yoksa cümle o ayrımda değişmez.
  final (String, String)? konusanK;
  final (String, String)? muhatapK;
  final (String, String)? ikisiK;

  /// Kullanıcıya gösterilen anlam: İngilizce arayüzde [en], diğerlerinde Türkçe
  /// (Arapça arayüzde Türkçe, karşıdaki Türk'e gösterilecek metindir).
  String metin(String lang) => lang == 'en' ? en : tr;

  /// Cümle cinsiyete göre değişiyor mu (listede rozet gösterilir)?
  bool get cinsiyetli => konusanK != null || muhatapK != null || ikisiK != null;

  /// Seçili konuşan / muhatap cinsiyetine göre cümlenin doğru kalıbı.
  HazirCumle icin(Cinsiyet konusan, Cinsiyet muhatap) {
    final kK = konusan == Cinsiyet.kadin, mK = muhatap == Cinsiyet.kadin;
    final (String, String)? v = switch ((kK, mK)) {
      (true, true) => ikisiK ?? muhatapK ?? konusanK,
      (true, false) => konusanK,
      (false, true) => muhatapK,
      (false, false) => null,
    };
    if (v == null) return this;
    return HazirCumle(tr, v.$1, v.$2, en: en);
  }
}

class CumleKategorisi {
  const CumleKategorisi(this.ad, this.ikon, this.cumleler);

  /// Kategori adı (hazır cümlelerle birlikte editörlüdür).
  final L10nText ad;
  final IconData ikon;
  final List<HazirCumle> cumleler;
}

const kHazirCumleler = <CumleKategorisi>[
  CumleKategorisi(L10nText(tr: 'Günlük', en: 'Everyday', ar: 'يومي'), Icons.chat_bubble_outline_rounded, [
    HazirCumle('Selamün aleyküm.', en: 'Peace be upon you.', 'السلام عليكم.', 'es-selâmu aleyküm'),
    HazirCumle('Teşekkür ederim.', en: 'Thank you.', 'شكرًا.', 'şükran'),
    HazirCumle('Lütfen.', en: 'Please.', 'من فضلكَ.', 'min fadlik', muhatapK: ('من فضلكِ.', 'min fadliki')),
    HazirCumle('Evet.', en: 'Yes.', 'نعم.', 'neam'),
    HazirCumle('Hayır.', en: 'No.', 'لا.', 'lâ'),
    HazirCumle('Arapça bilmiyorum.', en: 'I do not speak Arabic.', 'لا أتكلم العربية.', 'lâ etekellemu\'l-arabiyye'),
    HazirCumle('Türkiye\'denim.', en: 'I am from Türkiye.', 'أنا من تركيا.', 'ene min turkiyâ'),
    HazirCumle('Türk\'üm.', en: 'I am Turkish.', 'أنا تركي.', 'ene turkî', konusanK: ('أنا تركية.', 'ene turkiyye')),
    HazirCumle('Anlamadım.', en: 'I did not understand.', 'لم أفهم.', 'lem efhem'),
    HazirCumle('Tekrar eder misiniz?', en: 'Could you repeat that?', 'هل يمكنكَ أن تعيد؟', 'hel yumkinuke en tu\'îd',
        muhatapK: ('هل يمكنكِ أن تعيدي؟', 'hel yumkinuki en tu\'îdî')),
    HazirCumle('Yavaş konuşur musunuz?', en: 'Could you speak slowly, please?', 'تكلّمْ ببطء من فضلكَ.', 'tekellem bi-but\' min fadlik',
        muhatapK: ('تكلّمي ببطء من فضلكِ.', 'tekellemî bi-but\' min fadliki')),
  ]),
  CumleKategorisi(L10nText(tr: 'Otel', en: 'Hotel', ar: 'الفندق'), Icons.hotel_rounded, [
    HazirCumle('Otel nerede?', en: 'Where is the hotel?', 'أين الفندق؟', 'eyne\'l-funduk'),
    HazirCumle('Odamın anahtarı lütfen.', en: 'My room key, please.', 'مفتاح غرفتي من فضلكَ.', 'miftâhu gurfetî min fadlik',
        muhatapK: ('مفتاح غرفتي من فضلكِ.', 'miftâhu gurfetî min fadliki')),
    HazirCumle('Beni bu otele götürün lütfen.', en: 'Please take me to this hotel.', 'من فضلكَ، خذني إلى هذا الفندق.', 'min fadlik, huznî ilâ hâze\'l-funduk',
        muhatapK: ('من فضلكِ، خذيني إلى هذا الفندق.', 'min fadliki, huzînî ilâ hâze\'l-funduk')),
  ]),
  CumleKategorisi(L10nText(tr: 'Ulaşım', en: 'Transport', ar: 'المواصلات'), Icons.local_taxi_rounded, [
    HazirCumle('Harem\'e gitmek istiyorum.', en: 'I want to go to the Haram.', 'أريد الذهاب إلى الحرم.', 'urîdu\'z-zehâbe ile\'l-harem'),
    HazirCumle('Ne kadar?', en: 'How much is it?', 'كم السعر؟', 'kemi\'s-si\'r'),
    HazirCumle('Burada durun lütfen.', en: 'Please stop here.', 'توقفْ هنا من فضلكَ.', 'tevakkaf hunâ min fadlik',
        muhatapK: ('توقفي هنا من فضلكِ.', 'tevakkafî hunâ min fadliki')),
    HazirCumle('Taksi nerede?', en: 'Where is the taxi?', 'أين التاكسي؟', 'eyne\'t-tâksî'),
  ]),
  CumleKategorisi(L10nText(tr: 'Sağlık', en: 'Health', ar: 'الصحة'), Icons.local_hospital_rounded, [
    HazirCumle('Doktora ihtiyacım var.', en: 'I need a doctor.', 'أحتاج إلى طبيب.', 'ahtâcu ilâ tabîb'),
    HazirCumle('Kadın doktora ihtiyacım var.', en: 'I need a female doctor.', 'أحتاج إلى طبيبة.', 'ahtâcu ilâ tabîbe'),
    HazirCumle('Hastane nerede?', en: 'Where is the hospital?', 'أين المستشفى؟', 'eyne\'l-müsteşfâ'),
    HazirCumle('Eczane nerede?', en: 'Where is the pharmacy?', 'أين الصيدلية؟', 'eyne\'s-saydaliyye'),
    HazirCumle('Hastayım.', en: 'I am ill.', 'أنا مريض.', 'ene marîd', konusanK: ('أنا مريضة.', 'ene marîda')),
    HazirCumle('Çok yorgunum.', en: 'I am very tired.', 'أنا متعب جدًا.', 'ene mut\'ab ciddan', konusanK: ('أنا متعبة جدًا.', 'ene mut\'abe ciddan')),
    HazirCumle('Kendimi iyi hissetmiyorum.', en: 'I do not feel well.', 'لا أشعر أنني بخير.', 'lâ eş\'uru ennenî bi-hayr'),
  ]),
  CumleKategorisi(L10nText(tr: 'Acil', en: 'Emergency', ar: 'الطوارئ'), Icons.emergency_rounded, [
    HazirCumle('Yardım edin!', en: 'Help me!', 'ساعدني!', 'sâ\'idnî', muhatapK: ('ساعديني!', 'sâ\'idînî')),
    HazirCumle('Kayboldum.', en: 'I am lost.', 'أنا تائه.', 'ene tâih', konusanK: ('أنا تائهة.', 'ene tâihe')),
    HazirCumle('Grubumu kaybettim.', en: 'I have lost my group.', 'فقدتُ مجموعتي.', 'fekadtu mecmû\'atî'),
    HazirCumle('Polisi arayın.', en: 'Call the police.', 'اتصلْ بالشرطة.', 'ittasil bi\'ş-şurta', muhatapK: ('اتصلي بالشرطة.', 'ittasilî bi\'ş-şurta')),
  ]),
  CumleKategorisi(L10nText(tr: 'Alışveriş', en: 'Shopping', ar: 'التسوق'), Icons.shopping_bag_rounded, [
    HazirCumle('Bu ne kadar?', en: 'How much is this?', 'بكم هذا؟', 'bi-kem hâzâ'),
    HazirCumle('Su istiyorum.', en: 'I would like some water.', 'أريد ماء.', 'urîdu mâ\''),
    HazirCumle('Çok pahalı.', en: 'That is too expensive.', 'غالٍ جدًا.', 'gâlin ciddan'),
    HazirCumle('İndirim yapar mısınız?', en: 'Can you lower the price?', 'هل يمكنكَ أن تخفّض السعر؟', 'hel yumkinuke en tuhaffida\'s-si\'r',
        muhatapK: ('هل يمكنكِ أن تخفّضي السعر؟', 'hel yumkinuki en tuhaffidi\'s-si\'r')),
  ]),
];
