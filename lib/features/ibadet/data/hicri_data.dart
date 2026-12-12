import 'package:hijri/hijri_calendar.dart';

import '../../info_screen/data/l10n_text.dart';

/// Hicri ay adları (1 = Muharrem).
const kHicriAylar = <L10nText>[
  L10nText(tr: 'Muharrem', en: 'Muharram', ar: 'محرم'),
  L10nText(tr: 'Safer', en: 'Safar', ar: 'صفر'),
  L10nText(tr: 'Rebiülevvel', en: 'Rabi al-Awwal', ar: 'ربيع الأول'),
  L10nText(tr: 'Rebiülahir', en: 'Rabi al-Thani', ar: 'ربيع الآخر'),
  L10nText(tr: 'Cemaziyelevvel', en: 'Jumada al-Ula', ar: 'جمادى الأولى'),
  L10nText(tr: 'Cemaziyelahir', en: 'Jumada al-Akhirah', ar: 'جمادى الآخرة'),
  L10nText(tr: 'Recep', en: 'Rajab', ar: 'رجب'),
  L10nText(tr: 'Şaban', en: "Sha'ban", ar: 'شعبان'),
  L10nText(tr: 'Ramazan', en: 'Ramadan', ar: 'رمضان'),
  L10nText(tr: 'Şevval', en: 'Shawwal', ar: 'شوال'),
  L10nText(tr: 'Zilkade', en: "Dhu al-Qa'dah", ar: 'ذو القعدة'),
  L10nText(tr: 'Zilhicce', en: 'Dhu al-Hijjah', ar: 'ذو الحجة'),
];

/// Hicri takvime göre dini gün (her yıl aynı hicri tarihte).
class DiniGun {
  const DiniGun(this.ay, this.gun, this.ad, {this.geceOnce = false});

  final int ay;
  final int gun;
  final L10nText ad;

  /// Kandil gibi önceki akşam idrak edilen geceler.
  final bool geceOnce;
}

const kDiniGunler = <DiniGun>[
  DiniGun(1, 1, L10nText(tr: 'Hicri Yılbaşı', en: 'Islamic New Year', ar: 'رأس السنة الهجرية')),
  DiniGun(1, 10, L10nText(tr: 'Aşure Günü', en: 'Day of Ashura', ar: 'يوم عاشوراء')),
  DiniGun(3, 12, L10nText(tr: 'Mevlid Kandili', en: 'Mawlid an-Nabi', ar: 'المولد النبوي'), geceOnce: true),
  DiniGun(7, 27, L10nText(tr: 'Miraç Kandili', en: "Laylat al-Mi'raj", ar: 'ليلة الإسراء والمعراج'), geceOnce: true),
  DiniGun(8, 15, L10nText(tr: 'Berat Kandili', en: "Laylat al-Bara'ah", ar: 'ليلة النصف من شعبان'), geceOnce: true),
  DiniGun(9, 1, L10nText(tr: 'Ramazan Başlangıcı', en: 'Start of Ramadan', ar: 'بداية رمضان')),
  DiniGun(9, 27, L10nText(tr: 'Kadir Gecesi', en: 'Laylat al-Qadr', ar: 'ليلة القدر'), geceOnce: true),
  DiniGun(10, 1, L10nText(tr: 'Ramazan Bayramı', en: 'Eid al-Fitr', ar: 'عيد الفطر')),
  DiniGun(12, 9, L10nText(tr: 'Arefe Günü', en: 'Day of Arafah', ar: 'يوم عرفة')),
  DiniGun(12, 10, L10nText(tr: 'Kurban Bayramı', en: 'Eid al-Adha', ar: 'عيد الأضحى')),
];

/// Bugünden itibaren yaklaşan dini günler (miladi tarihleriyle), en fazla [adet] tane.
List<(DiniGun, DateTime, int)> yaklasanDiniGunler({DateTime? bugun, int adet = 6}) {
  final n = bugun ?? DateTime.now();
  final b = DateTime(n.year, n.month, n.day);
  final h = HijriCalendar.fromDate(b);
  final sonuc = <(DiniGun, DateTime, int)>[];
  for (var yil = h.hYear; yil <= h.hYear + 1 && sonuc.length < adet; yil++) {
    for (final g in kDiniGunler) {
      if (yil > 1500) break;
      final m = HijriCalendar().hijriToGregorian(yil, g.ay, g.gun);
      final t = DateTime(m.year, m.month, m.day);
      if (t.isBefore(b)) continue;
      sonuc.add((g, t, yil));
      if (sonuc.length >= adet) break;
    }
  }
  return sonuc;
}
