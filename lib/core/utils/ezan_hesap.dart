import 'dart:math' as math;

import 'package:hijri/hijri_calendar.dart';

/// Mekke ve Medine ezan vakitlerini cihazda, internetsiz hesaplar (Ümmü'l-Kurâ yöntemi,
/// Suudi Arabistan'ın resmî takvimi):
/// - Sabah (imsak) güneş ufkun 18,5° altındayken,
/// - İkindi Şafii (gölge boyu 1 kat),
/// - Akşam güneş batışı, yatsı akşamdan 90 dk sonra (Ramazan'da 120 dk).
/// Saatler Suudi yerel saatidir (UTC+3, yaz saati yok).
///
/// Algoritma praytimes.org hesabıdır (her vakit için güneş konumu bir kez yeniden hesaplanır);
/// Aladhan "method=4" çıktısıyla 2026 boyunca dakikası dakikasına karşılaştırılarak test edilir
/// (test/ezan_hesap_test.dart).
enum EzanSehri {
  mekke(21.4225, 39.8262),
  medine(24.4672, 39.6111);

  const EzanSehri(this.enlem, this.boylam);
  final double enlem;
  final double boylam;
}

class EzanVakitleri {
  const EzanVakitleri({
    required this.imsak,
    required this.gunes,
    required this.ogle,
    required this.ikindi,
    required this.aksam,
    required this.yatsi,
  });

  /// 'HH:mm' biçiminde.
  final String imsak, gunes, ogle, ikindi, aksam, yatsi;

  List<String> get liste => [imsak, gunes, ogle, ikindi, aksam, yatsi];
}

class EzanHesap {
  EzanHesap._();

  static const saatDilimi = 3.0;

  /// Suudi Arabistan'daki bugünün tarihi (cihaz hangi saat diliminde olursa olsun).
  static DateTime suudiBugun([DateTime? simdi]) {
    final u = (simdi ?? DateTime.now()).toUtc().add(const Duration(hours: 3));
    return DateTime(u.year, u.month, u.day);
  }

  static EzanVakitleri hesapla(EzanSehri sehir, DateTime tarih) {
    final lat = sehir.enlem, lng = sehir.boylam;
    final jDate = _julian(tarih.year, tarih.month, tarih.day) - lng / (15 * 24);

    ({double decl, double eqt}) gunes(double jd) {
      final d = jd - 2451545.0;
      final g = _fixAngle(357.529 + 0.98560028 * d);
      final q = _fixAngle(280.459 + 0.98564736 * d);
      final l = _fixAngle(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g));
      final e = 23.439 - 0.00000036 * d;
      final ra = _fixHour(_atan2(_cos(e) * _sin(l), _cos(l)) / 15);
      return (decl: _asin(_sin(e) * _sin(l)), eqt: q / 15 - ra);
    }

    double ogleSaat(double t) => _fixHour(12 - gunes(jDate + t).eqt);

    double aciZamani(double aci, double t, {required bool once}) {
      final decl = gunes(jDate + t).decl;
      final noon = ogleSaat(t);
      final v = (-_sin(aci) - _sin(decl) * _sin(lat)) / (_cos(decl) * _cos(lat));
      final saat = _acos(v.clamp(-1.0, 1.0)) / 15;
      return noon + (once ? -saat : saat);
    }

    double ikindiZamani(double t) {
      final decl = gunes(jDate + t).decl;
      final aci = -_acot(1 + _tan((lat - decl).abs()));
      return aciZamani(aci, t, once: false);
    }

    // praytimes: varsayılan tahminden başla, bir tur yeniden hesapla.
    var v = [5.0, 6.0, 12.0, 13.0, 18.0];
    for (var tur = 0; tur < 1; tur++) {
      final t = [for (final h in v) h / 24];
      v = [
        aciZamani(18.5, t[0], once: true),
        aciZamani(0.833, t[1], once: true),
        ogleSaat(t[2]),
        ikindiZamani(t[3]),
        aciZamani(0.833, t[4], once: false),
      ];
    }
    final duzelt = saatDilimi - lng / 15;
    final imsak = v[0] + duzelt;
    final dogus = v[1] + duzelt;
    final ogle = v[2] + duzelt;
    final ikindi = v[3] + duzelt;
    final aksam = v[4] + duzelt;
    final yatsi = aksam + (_ramazanMi(tarih) ? 120 : 90) / 60;

    return EzanVakitleri(
      imsak: _bicim(imsak),
      gunes: _bicim(dogus),
      ogle: _bicim(ogle),
      ikindi: _bicim(ikindi),
      aksam: _bicim(aksam),
      yatsi: _bicim(yatsi),
    );
  }

  static bool _ramazanMi(DateTime t) {
    try {
      return HijriCalendar.fromDate(DateTime(t.year, t.month, t.day, 12)).hMonth == 9;
    } catch (_) {
      return false;
    }
  }

  /// praytimes biçimlemesi: yarım dakika ekleyip aşağı yuvarlar.
  static String _bicim(double saat) {
    final h = _fixHour(saat + 0.5 / 60);
    final dk = (h * 60).floor() % 1440;
    return '${(dk ~/ 60).toString().padLeft(2, '0')}:${(dk % 60).toString().padLeft(2, '0')}';
  }

  static double _julian(int y, int m, int d) {
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() + (30.6001 * (m + 1)).floor() + d + b - 1524.5;
  }

  static double _dtr(double d) => d * math.pi / 180;
  static double _rtd(double r) => r * 180 / math.pi;
  static double _sin(double d) => math.sin(_dtr(d));
  static double _cos(double d) => math.cos(_dtr(d));
  static double _tan(double d) => math.tan(_dtr(d));
  static double _asin(double x) => _rtd(math.asin(x));
  static double _acos(double x) => _rtd(math.acos(x));
  static double _atan2(double y, double x) => _rtd(math.atan2(y, x));
  static double _acot(double x) => _rtd(math.atan(1 / x));
  static double _fix(double a, double b) {
    final r = a - b * (a / b).floor();
    return r < 0 ? r + b : r;
  }

  static double _fixAngle(double a) => _fix(a, 360);
  static double _fixHour(double a) => _fix(a, 24);
}
