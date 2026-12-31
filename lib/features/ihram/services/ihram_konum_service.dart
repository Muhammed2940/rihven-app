import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../info_screen/data/l10n_text.dart';
import '../../info_screen/data/mikat_data.dart';
import '../../simulasyon/data/umre_adimlari.dart';
import '../data/ihram_asamalari.dart';

/// Konuma göre mikat değerlendirmesinin sonucu.
class IhramKonumSonucu {
  const IhramKonumSonucu({
    required this.durum,
    required this.enYakin,
    required this.enYakinMesafe,
    required this.yon,
    required this.ilgiliMikat,
    required this.kabeMesafe,
    this.ucakta = false,
  });

  final IhramKonumDurumu durum;

  /// Kuş uçuşu en yakın mikat ve uzaklığı (metre).
  final Mikat enYakin;
  final double enYakinMesafe;

  /// Kullanıcıdan en yakın mikata yön (derece, kuzey = 0, saat yönünde).
  final double yon;

  /// Kullanıcının bulunduğu yönün mikatı (Kâbe'den bakınca aynı doğrultudaki mikat).
  final Mikat ilgiliMikat;
  final double kabeMesafe;
  final bool ucakta;

  /// Mescid-i Haram'a 1,5 km'den yakın mı?
  bool get mescidiHaramYakin => kabeMesafe <= 1500;
}

/// Mikat uzaklığı, yönü ve ihram durumunu hesaplar.
class IhramKonumService {
  IhramKonumService._();

  /// "Mikata yaklaşıyorsunuz" eşiği.
  static const double yaklasmaEsigi = 50000;

  /// Mikat mahallinde sayılma eşiği (mikat mescidi ve çevresi).
  static const double mikatEsigi = 3000;

  /// Kâbe'ye bu mesafenin içi kesin Harem bölgesidir (en yakın Harem sınırı
  /// Ten'im, Mescid-i Haram'a yaklaşık 6 km).
  static const double haremEsigi = 6000;

  /// Mikat sınırını geçti saymak için pay (Kâbe'ye mikattan bu kadar daha yakın).
  static const double gecmePayi = 1000;

  static double mesafe(LatLng a, LatLng b) =>
      Geolocator.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude);

  static double yonHesapla(LatLng a, LatLng b) {
    final d = Geolocator.bearingBetween(a.latitude, a.longitude, b.latitude, b.longitude);
    return (d + 360) % 360;
  }

  static double _aciFarki(double a, double b) {
    final d = (a - b).abs() % 360;
    return d > 180 ? 360 - d : d;
  }

  static IhramKonumSonucu degerlendir(LatLng konum, {bool ucakta = false}) {
    const kabe = UmreYerleri.kabe;

    // En yakın mikat (kuş uçuşu).
    var enYakin = kMikatlar.first;
    var enYakinMesafe = double.infinity;
    for (final m in kMikatlar) {
      final d = mesafe(konum, m.point);
      if (d < enYakinMesafe) {
        enYakin = m;
        enYakinMesafe = d;
      }
    }

    // Kullanıcının yönündeki mikat: Kâbe'den bakınca doğrultusu en yakın olan.
    final kabeMesafe = mesafe(konum, kabe);
    final kullaniciYonu = yonHesapla(kabe, konum);
    var ilgili = kMikatlar.first;
    var enKucukFark = double.infinity;
    for (final m in kMikatlar) {
      final f = _aciFarki(kullaniciYonu, yonHesapla(kabe, m.point));
      if (f < enKucukFark) {
        ilgili = m;
        enKucukFark = f;
      }
    }
    final ilgiliKabeMesafe = mesafe(ilgili.point, kabe);

    final IhramKonumDurumu durum;
    if (kabeMesafe <= haremEsigi) {
      durum = IhramKonumDurumu.harem;
    } else if (enYakinMesafe <= mikatEsigi) {
      durum = IhramKonumDurumu.mikatta;
    } else if (kabeMesafe < ilgiliKabeMesafe - gecmePayi) {
      durum = IhramKonumDurumu.gecti;
    } else if (enYakinMesafe <= yaklasmaEsigi) {
      durum = IhramKonumDurumu.yaklasiyor;
    } else {
      durum = IhramKonumDurumu.uzak;
    }

    return IhramKonumSonucu(
      durum: durum,
      enYakin: enYakin,
      enYakinMesafe: enYakinMesafe,
      yon: yonHesapla(konum, enYakin.point),
      ilgiliMikat: ilgili,
      kabeMesafe: kabeMesafe,
      ucakta: ucakta,
    );
  }

  /// Gerçek konumdan uçakta olunup olunmadığını tahmin eder (yükseklik ya da hız).
  static bool ucaktaMi(Position p) => p.altitude > 3000 || p.speed > 70;

  /// Yön derecesini Türkçe pusula adına çevirir.
  static String yonAdi(double derece) {
    const adlar = [
      L10nText(tr: 'Kuzey', en: 'North', ar: 'الشمال'),
      L10nText(tr: 'Kuzeydoğu', en: 'Northeast', ar: 'الشمال الشرقي'),
      L10nText(tr: 'Doğu', en: 'East', ar: 'الشرق'),
      L10nText(tr: 'Güneydoğu', en: 'Southeast', ar: 'الجنوب الشرقي'),
      L10nText(tr: 'Güney', en: 'South', ar: 'الجنوب'),
      L10nText(tr: 'Güneybatı', en: 'Southwest', ar: 'الجنوب الغربي'),
      L10nText(tr: 'Batı', en: 'West', ar: 'الغرب'),
      L10nText(tr: 'Kuzeybatı', en: 'Northwest', ar: 'الشمال الغربي'),
    ];
    final i = ((derece % 360) / 45).round() % 8;
    return adlar[i].current;
  }

  /// "850 m", "12,4 km", "2.410 km".
  static String mesafeYazisi(double m) {
    if (m < 1000) return '${(m / 10).round() * 10} m';
    if (m < 10000) return '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
    final km = (m / 1000).round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < km.length; i++) {
      if (i > 0 && (km.length - i) % 3 == 0) buf.write('.');
      buf.write(km[i]);
    }
    return '$buf km';
  }

  static double dereceToRadyan(double d) => d * math.pi / 180;
}
