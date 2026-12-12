import 'package:hijri/hijri_calendar.dart';

import '../../../core/utils/ezan_hesap.dart';
import '../../../core/utils/firestore_utils.dart';
import '../../ibadet/data/hicri_data.dart';

/// Günlük ezan vakitleri (Mekke / Medine).
class PrayerTimeModel {
  final String date;
  final String day;
  final String hicri;
  final String imsak;
  final String gunes;
  final String ogle;
  final String ikindi;
  final String aksam;
  final String yatsi;

  const PrayerTimeModel({
    required this.date,
    required this.day,
    required this.hicri,
    required this.imsak,
    required this.gunes,
    required this.ogle,
    required this.ikindi,
    required this.aksam,
    required this.yatsi,
  });

  factory PrayerTimeModel.fromJson(Map<String, dynamic> d) => PrayerTimeModel(
        date: toStr(d['date']),
        day: toStr(d['day']),
        hicri: toStr(d['hicri']),
        imsak: toStr(d['imsak']),
        gunes: toStr(d['gunes']),
        ogle: toStr(d['ogle']),
        ikindi: toStr(d['ikindi']),
        aksam: toStr(d['aksam']),
        yatsi: toStr(d['yatsi']),
      );

  factory PrayerTimeModel.fromFirestore(Map<String, dynamic> d) => PrayerTimeModel.fromJson(d);

  static const _gunler = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

  /// Cihazda hesaplanan vakitler (Ümmü'l-Kurâ, internetsiz). Gün ve hicri metni Türkçe
  /// (ekran seçili dile çevirir; Firestore belgeleriyle aynı biçim).
  factory PrayerTimeModel.hesapla(EzanSehri sehir, DateTime tarih) {
    final v = EzanHesap.hesapla(sehir, tarih);
    var hicri = '';
    try {
      final h = HijriCalendar.fromDate(DateTime(tarih.year, tarih.month, tarih.day, 12));
      hicri = '${h.hDay} ${kHicriAylar[h.hMonth - 1].tr} ${h.hYear}';
    } catch (_) {}
    return PrayerTimeModel(
      date: '${tarih.year}-${tarih.month.toString().padLeft(2, '0')}-${tarih.day.toString().padLeft(2, '0')}',
      day: _gunler[tarih.weekday - 1],
      hicri: hicri,
      imsak: v.imsak,
      gunes: v.gunes,
      ogle: v.ogle,
      ikindi: v.ikindi,
      aksam: v.aksam,
      yatsi: v.yatsi,
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'day': day,
        'hicri': hicri,
        'imsak': imsak,
        'gunes': gunes,
        'ogle': ogle,
        'ikindi': ikindi,
        'aksam': aksam,
        'yatsi': yatsi,
      };

  /// Ekranda sırayla gösterilen vakitler.
  List<MapEntry<String, String>> get entries => [
        MapEntry('İmsak', imsak),
        MapEntry('Güneş', gunes),
        MapEntry('Öğle', ogle),
        MapEntry('İkindi', ikindi),
        MapEntry('Akşam', aksam),
        MapEntry('Yatsı', yatsi),
      ];
}
