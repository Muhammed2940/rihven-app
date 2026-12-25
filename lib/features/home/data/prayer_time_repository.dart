import 'package:flutter/foundation.dart' show debugPrint;

import '../../../core/utils/ezan_hesap.dart';
import '../models/prayer_time_model.dart';
import 'firebase_prayer_time_repository.dart';

/// Mekke/Medine ezan vakitleri.
///
/// Vakitler cihazda OTOMATİK hesaplanır (Ümmü'l-Kurâ, `EzanHesap`); elle girmek gerekmez.
/// Süper admin bir günü düzelttiyse (`manual: true`) o gün için düzeltilmiş vakit kullanılır;
/// boş bırakılan alanlar hesaplanan değerle dolar. Gün, cihazın değil Suudi Arabistan'ın tarihidir.
/// Arka uca özgü kısım yalnız düzeltme kaydını okumaktır ([manualOverride]).
abstract class PrayerTimeRepository {
  static PrayerTimeRepository instance = FirebasePrayerTimeRepository();

  /// [sehir] için [day] gününün elle düzeltilmiş kaydı (`manual: true` değilse null).
  /// Alan adları Firestore'daki gibi: `imsak`, `gunes`, `ogle`, `ikindi`, `aksam`, `yatsi`, `day`, `hicri`.
  Future<Map<String, dynamic>?> manualOverride(EzanSehri sehir, DateTime day);

  Future<PrayerTimeModel> getPrayerTimeMekkeByToday() => todayFor(EzanSehri.mekke);
  Future<PrayerTimeModel> getPrayerTimeMedineByToday() => todayFor(EzanSehri.medine);

  Future<PrayerTimeModel> todayFor(EzanSehri sehir) async {
    final bugun = EzanHesap.suudiBugun();
    final hesap = PrayerTimeModel.hesapla(sehir, bugun);
    try {
      final d = await manualOverride(sehir, bugun).timeout(const Duration(seconds: 6));
      if (d != null && d['manual'] == true) return applyOverride(hesap, PrayerTimeModel.fromFirestore(d));
    } catch (e) {
      debugPrint('Ezan düzeltmesi okunamadı (hesaplanan kullanılıyor): $e');
    }
    return hesap;
  }

  /// Elle düzeltmeyi hesaplanan vakte uygular: boş bırakılan alanlar hesaplanan değerle dolar.
  static PrayerTimeModel applyOverride(PrayerTimeModel hesap, PrayerTimeModel m) {
    String s(String a, String b) => a.trim().isEmpty ? b : a;
    return PrayerTimeModel(
      date: hesap.date,
      day: s(m.day, hesap.day),
      hicri: s(m.hicri, hesap.hicri),
      imsak: s(m.imsak, hesap.imsak),
      gunes: s(m.gunes, hesap.gunes),
      ogle: s(m.ogle, hesap.ogle),
      ikindi: s(m.ikindi, hesap.ikindi),
      aksam: s(m.aksam, hesap.aksam),
      yatsi: s(m.yatsi, hesap.yatsi),
    );
  }

  static String formatDateToYMD(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
