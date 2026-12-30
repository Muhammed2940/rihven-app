import 'package:flutter/material.dart';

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
  const HazirCumle(this.tr, this.ar, this.okunus, {this.konusanK, this.muhatapK, this.ikisiK});

  final String tr;
  final String ar;
  final String okunus;

  /// (Arapça, okunuş) çiftleri; yoksa cümle o ayrımda değişmez.
  final (String, String)? konusanK;
  final (String, String)? muhatapK;
  final (String, String)? ikisiK;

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
    return HazirCumle(tr, v.$1, v.$2);
  }
}

class CumleKategorisi {
  const CumleKategorisi(this.ad, this.ikon, this.cumleler);

  /// Türkçe ad (l10n anahtarı değil; kategori adları hazır cümlelerle birlikte editörlüdür).
  final String ad;
  final IconData ikon;
  final List<HazirCumle> cumleler;
}

const kHazirCumleler = <CumleKategorisi>[
  CumleKategorisi('Günlük', Icons.chat_bubble_outline_rounded, [
    HazirCumle('Selamün aleyküm.', 'السلام عليكم.', 'es-selâmu aleyküm'),
    HazirCumle('Teşekkür ederim.', 'شكرًا.', 'şükran'),
    HazirCumle('Lütfen.', 'من فضلكَ.', 'min fadlik', muhatapK: ('من فضلكِ.', 'min fadliki')),
    HazirCumle('Evet.', 'نعم.', 'neam'),
    HazirCumle('Hayır.', 'لا.', 'lâ'),
    HazirCumle('Arapça bilmiyorum.', 'لا أتكلم العربية.', 'lâ etekellemu\'l-arabiyye'),
    HazirCumle('Türkiye\'denim.', 'أنا من تركيا.', 'ene min turkiyâ'),
    HazirCumle('Türk\'üm.', 'أنا تركي.', 'ene turkî', konusanK: ('أنا تركية.', 'ene turkiyye')),
    HazirCumle('Anlamadım.', 'لم أفهم.', 'lem efhem'),
    HazirCumle('Tekrar eder misiniz?', 'هل يمكنكَ أن تعيد؟', 'hel yumkinuke en tu\'îd',
        muhatapK: ('هل يمكنكِ أن تعيدي؟', 'hel yumkinuki en tu\'îdî')),
    HazirCumle('Yavaş konuşur musunuz?', 'تكلّمْ ببطء من فضلكَ.', 'tekellem bi-but\' min fadlik',
        muhatapK: ('تكلّمي ببطء من فضلكِ.', 'tekellemî bi-but\' min fadliki')),
  ]),
  CumleKategorisi('Otel', Icons.hotel_rounded, [
    HazirCumle('Otel nerede?', 'أين الفندق؟', 'eyne\'l-funduk'),
    HazirCumle('Odamın anahtarı lütfen.', 'مفتاح غرفتي من فضلكَ.', 'miftâhu gurfetî min fadlik',
        muhatapK: ('مفتاح غرفتي من فضلكِ.', 'miftâhu gurfetî min fadliki')),
    HazirCumle('Beni bu otele götürün lütfen.', 'من فضلكَ، خذني إلى هذا الفندق.', 'min fadlik, huznî ilâ hâze\'l-funduk',
        muhatapK: ('من فضلكِ، خذيني إلى هذا الفندق.', 'min fadliki, huzînî ilâ hâze\'l-funduk')),
  ]),
  CumleKategorisi('Ulaşım', Icons.local_taxi_rounded, [
    HazirCumle('Harem\'e gitmek istiyorum.', 'أريد الذهاب إلى الحرم.', 'urîdu\'z-zehâbe ile\'l-harem'),
    HazirCumle('Ne kadar?', 'كم السعر؟', 'kemi\'s-si\'r'),
    HazirCumle('Burada durun lütfen.', 'توقفْ هنا من فضلكَ.', 'tevakkaf hunâ min fadlik',
        muhatapK: ('توقفي هنا من فضلكِ.', 'tevakkafî hunâ min fadliki')),
    HazirCumle('Taksi nerede?', 'أين التاكسي؟', 'eyne\'t-tâksî'),
  ]),
  CumleKategorisi('Sağlık', Icons.local_hospital_rounded, [
    HazirCumle('Doktora ihtiyacım var.', 'أحتاج إلى طبيب.', 'ahtâcu ilâ tabîb'),
    HazirCumle('Kadın doktora ihtiyacım var.', 'أحتاج إلى طبيبة.', 'ahtâcu ilâ tabîbe'),
    HazirCumle('Hastane nerede?', 'أين المستشفى؟', 'eyne\'l-müsteşfâ'),
    HazirCumle('Eczane nerede?', 'أين الصيدلية؟', 'eyne\'s-saydaliyye'),
    HazirCumle('Hastayım.', 'أنا مريض.', 'ene marîd', konusanK: ('أنا مريضة.', 'ene marîda')),
    HazirCumle('Çok yorgunum.', 'أنا متعب جدًا.', 'ene mut\'ab ciddan', konusanK: ('أنا متعبة جدًا.', 'ene mut\'abe ciddan')),
    HazirCumle('Kendimi iyi hissetmiyorum.', 'لا أشعر أنني بخير.', 'lâ eş\'uru ennenî bi-hayr'),
  ]),
  CumleKategorisi('Acil', Icons.emergency_rounded, [
    HazirCumle('Yardım edin!', 'ساعدني!', 'sâ\'idnî', muhatapK: ('ساعديني!', 'sâ\'idînî')),
    HazirCumle('Kayboldum.', 'أنا تائه.', 'ene tâih', konusanK: ('أنا تائهة.', 'ene tâihe')),
    HazirCumle('Grubumu kaybettim.', 'فقدتُ مجموعتي.', 'fekadtu mecmû\'atî'),
    HazirCumle('Polisi arayın.', 'اتصلْ بالشرطة.', 'ittasil bi\'ş-şurta', muhatapK: ('اتصلي بالشرطة.', 'ittasilî bi\'ş-şurta')),
  ]),
  CumleKategorisi('Alışveriş', Icons.shopping_bag_rounded, [
    HazirCumle('Bu ne kadar?', 'بكم هذا؟', 'bi-kem hâzâ'),
    HazirCumle('Su istiyorum.', 'أريد ماء.', 'urîdu mâ\''),
    HazirCumle('Çok pahalı.', 'غالٍ جدًا.', 'gâlin ciddan'),
    HazirCumle('İndirim yapar mısınız?', 'هل يمكنكَ أن تخفّض السعر؟', 'hel yumkinuke en tuhaffida\'s-si\'r',
        muhatapK: ('هل يمكنكِ أن تخفّضي السعر؟', 'hel yumkinuki en tuhaffidi\'s-si\'r')),
  ]),
];
