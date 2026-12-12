import 'package:flutter/material.dart';

/// Hazır cümleler (şartname §6): AI serbest üretimi değil, sabit TR–AR çiftleri.
///
/// Latin okunuş Türkçe harflerle.
class HazirCumle {
  const HazirCumle(this.tr, this.ar, this.okunus);

  final String tr;
  final String ar;
  final String okunus;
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
    HazirCumle('Lütfen.', 'من فضلك.', 'min fadlik'),
    HazirCumle('Evet.', 'نعم.', 'neam'),
    HazirCumle('Hayır.', 'لا.', 'lâ'),
    HazirCumle('Arapça bilmiyorum.', 'لا أتكلم العربية.', 'lâ etekellemu\'l-arabiyye'),
    HazirCumle('Türkiye\'denim.', 'أنا من تركيا.', 'ene min turkiyâ'),
    HazirCumle('Anlamadım.', 'لم أفهم.', 'lem efhem'),
  ]),
  CumleKategorisi('Otel', Icons.hotel_rounded, [
    HazirCumle('Otel nerede?', 'أين الفندق؟', 'eyne\'l-funduk'),
    HazirCumle('Odamın anahtarı lütfen.', 'مفتاح غرفتي من فضلك.', 'miftâhu gurfetî min fadlik'),
    HazirCumle('Beni bu otele götürün lütfen.', 'من فضلك، خذني إلى هذا الفندق.', 'min fadlik, huznî ilâ hâze\'l-funduk'),
  ]),
  CumleKategorisi('Ulaşım', Icons.local_taxi_rounded, [
    HazirCumle('Harem\'e gitmek istiyorum.', 'أريد الذهاب إلى الحرم.', 'urîdu\'z-zehâbe ile\'l-harem'),
    HazirCumle('Ne kadar?', 'كم السعر؟', 'kemi\'s-si\'r'),
    HazirCumle('Burada durun lütfen.', 'توقف هنا من فضلك.', 'tevakkaf hunâ min fadlik'),
    HazirCumle('Taksi nerede?', 'أين التاكسي؟', 'eyne\'t-tâksî'),
  ]),
  CumleKategorisi('Sağlık', Icons.local_hospital_rounded, [
    HazirCumle('Doktora ihtiyacım var.', 'أحتاج إلى طبيب.', 'ahtâcu ilâ tabîb'),
    HazirCumle('Hastane nerede?', 'أين المستشفى؟', 'eyne\'l-müsteşfâ'),
    HazirCumle('Eczane nerede?', 'أين الصيدلية؟', 'eyne\'s-saydaliyye'),
    HazirCumle('Kendimi iyi hissetmiyorum.', 'لا أشعر أنني بخير.', 'lâ eş\'uru ennenî bi-hayr'),
  ]),
  CumleKategorisi('Acil', Icons.emergency_rounded, [
    HazirCumle('Yardım edin!', 'ساعدني!', 'sâ\'idnî'),
    HazirCumle('Kayboldum.', 'أنا تائه.', 'ene tâih'),
    HazirCumle('Polisi arayın.', 'اتصل بالشرطة.', 'ittasil bi\'ş-şurta'),
  ]),
  CumleKategorisi('Alışveriş', Icons.shopping_bag_rounded, [
    HazirCumle('Bu ne kadar?', 'بكم هذا؟', 'bi-kem hâzâ'),
    HazirCumle('Su istiyorum.', 'أريد ماء.', 'urîdu mâ\''),
    HazirCumle('Çok pahalı.', 'غالٍ جدًا.', 'gâlin ciddan'),
  ]),
];
