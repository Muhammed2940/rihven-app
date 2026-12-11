import 'dart:async';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import '../data/takip_konumlari.dart';
import 'takip_mantigi.dart';

/// Tek konum okuması.
class KonumOrnegi {
  const KonumOrnegi({required this.nokta, required this.dogruluk, required this.zaman});

  final GeoNokta nokta;

  /// Yatay doğruluk (m).
  final double dogruluk;
  final DateTime zaman;
}

abstract class KonumKaynagi {
  Stream<KonumOrnegi> get akis;
  Future<void> durdur();
}

/// Gerçek GPS (geolocator). İzin önceden alınmış olmalı.
class GpsKonumKaynagi implements KonumKaynagi {
  GpsKonumKaynagi() {
    _abone = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.bestForNavigation, distanceFilter: 0),
    ).listen(
      (p) => _ctrl.add(KonumOrnegi(
        nokta: GeoNokta(p.latitude, p.longitude),
        dogruluk: p.accuracy,
        zaman: p.timestamp,
      )),
      onError: _ctrl.addError,
    );
  }

  final _ctrl = StreamController<KonumOrnegi>.broadcast();
  StreamSubscription<Position>? _abone;

  @override
  Stream<KonumOrnegi> get akis => _ctrl.stream;

  @override
  Future<void> durdur() async {
    await _abone?.cancel();
    _abone = null;
    await _ctrl.close();
  }
}

/// Demo rotası: simülasyon zamanından (saniye) yerel konuma saf fonksiyon.
abstract class DemoRota {
  /// Rotanın toplam süresi (s); sonrasında son noktada beklenir.
  double get sure;
  Vec2 konum(double s);
}

/// Tavaf demosu: Hacer hizasının biraz gerisinden başlar, 7 tur atar,
/// sonra Makam-ı İbrahim'in arkasına yürüyüp durur.
class TavafDemoRotasi implements DemoRota {
  TavafDemoRotasi({TavafGeometri? geometri, this.yaricap = 20, this.hiz = 1.1})
      : g = geometri ?? TavafGeometri.varsayilan {
    _turSure = (_bitisPhi - _basPhi) * math.pi / 180 * yaricap / hiz;
    final son = g.noktaPhi(_bitisPhi, yaricap);
    final makamYon = (g.makam - g.merkez).birim;
    _hedef = g.makam + makamYon * 3.5;
    _yurumeSure = son.mesafe(_hedef) / 0.8;
  }

  final TavafGeometri g;
  final double yaricap;
  final double hiz;

  static const _basPhi = -18.0;
  static const _bitisPhi = 7 * 360.0 + 30;
  late final double _turSure;
  late final double _yurumeSure;
  late final Vec2 _hedef;

  @override
  double get sure => _turSure + _yurumeSure;

  @override
  Vec2 konum(double s) {
    if (s <= _turSure) {
      final phi = _basPhi + (_bitisPhi - _basPhi) * (s / _turSure);
      // Kalabalıkta hafif içe-dışa salınım.
      final r = yaricap + 1.2 * math.sin(phi * math.pi / 90);
      return g.noktaPhi(phi, r);
    }
    final son = g.noktaPhi(_bitisPhi, yaricap + 1.2 * math.sin(_bitisPhi * math.pi / 90));
    final t = ((s - _turSure) / _yurumeSure).clamp(0.0, 1.0);
    return Vec2.lerp(son, _hedef, t);
  }
}

/// Sa'y demosu: Safa'da başlar, uçlarda bekler, yeşil ışıklar arasında hızlanır.
class SayDemoRotasi implements DemoRota {
  SayDemoRotasi({SayGeometri? geometri, this.normalHiz = 1.25, this.herveleHiz = 2.1, this.bekleme = 8})
      : g = geometri ?? SayGeometri.varsayilan {
    _bacakSure = _bacakSuresi();
  }

  final SayGeometri g;
  final double normalHiz;
  final double herveleHiz;

  /// Uçlarda dua için bekleme (s).
  final double bekleme;

  static const _uc = 4.0; // tepeden içeride durulan nokta (m)
  late final double _bacakSure;

  double get _yol => g.uzunluk - 2 * _uc;

  double _bacakSuresi() {
    final yesil = (g.yesilSon - g.yesilBas);
    return (_yol - yesil) / normalHiz + yesil / herveleHiz;
  }

  /// Safa'dan uzaklık → bacakta geçen süre (gidiş yönünde).
  double _mesafedenSure(double d) {
    final t = _uc + d;
    double normal = d, hizli = 0;
    if (t > g.yesilBas) {
      hizli = math.min(t, g.yesilSon) - g.yesilBas;
      normal = d - hizli;
    }
    return normal / normalHiz + hizli / herveleHiz;
  }

  /// Bacakta geçen süreden Safa yönünden uzaklık (ikili arama; monoton).
  double _sureden(double s) {
    double a = 0, b = _yol;
    for (var i = 0; i < 40; i++) {
      final m = (a + b) / 2;
      if (_mesafedenSure(m) < s) {
        a = m;
      } else {
        b = m;
      }
    }
    return (a + b) / 2;
  }

  /// Gidiş-dönüş simetrik değil (yeşil bölge Safa'ya yakın); dönüşte ayna süre kullanılır.
  double _donusMesafe(double s) {
    // Merve'den Safa'ya: Safa'dan uzaklık = yol − (Merve'den uzaklık).
    // Merve'den uzaklık için süre-mesafe ilişkisi tersine çevrilmiş yoldur.
    final toplam = _bacakSure;
    return _sureden(toplam - s);
  }

  @override
  double get sure => bekleme + 7 * (_bacakSure + bekleme);

  @override
  Vec2 konum(double s) {
    final yanal = 3.0 * math.sin(s / 23);
    if (s < bekleme) return g.nokta(_uc, yanal);
    var kalan = s - bekleme;
    for (var bacak = 1; bacak <= 7; bacak++) {
      final gidis = bacak.isOdd;
      if (kalan < _bacakSure) {
        final d = gidis ? _sureden(kalan) : _donusMesafe(kalan);
        return g.nokta(_uc + d, yanal);
      }
      kalan -= _bacakSure;
      if (kalan < bekleme) return g.nokta(gidis ? g.uzunluk - _uc : _uc, yanal);
      kalan -= bekleme;
    }
    return g.nokta(g.uzunluk - _uc, yanal);
  }
}

/// Demo konum akışı: [rota] üzerinde simülasyon saatiyle ilerler, hafif GPS gürültüsü ekler.
class DemoKonumKaynagi implements KonumKaynagi {
  DemoKonumKaynagi(this.rota, {double hiz = 4, int tohum = 7, this.adimMs = 200})
      : _hiz = hiz,
        _rnd = math.Random(tohum) {
    _zamanlayici = Timer.periodic(Duration(milliseconds: adimMs), (_) => _adim());
    scheduleMicrotask(_yay);
  }

  final DemoRota rota;
  final int adimMs;
  final math.Random _rnd;
  final _ctrl = StreamController<KonumOrnegi>.broadcast();
  Timer? _zamanlayici;
  double _hiz;
  double _simSaniye = 0;
  final _baslangic = DateTime(2026, 11, 6, 10);

  double get hiz => _hiz;
  set hiz(double v) => _hiz = v.clamp(0.25, 60);

  double get simSaniye => _simSaniye;
  bool get bitti => _simSaniye >= rota.sure;

  @override
  Stream<KonumOrnegi> get akis => _ctrl.stream;

  void _adim() {
    if (bitti) return;
    _simSaniye += adimMs / 1000 * _hiz;
    _yay();
  }

  void _yay() {
    if (_ctrl.isClosed) return;
    final p = rota.konum(math.min(_simSaniye, rota.sure));
    final gurultu = Vec2((_rnd.nextDouble() - 0.5) * 1.6, (_rnd.nextDouble() - 0.5) * 1.6);
    _ctrl.add(KonumOrnegi(
      nokta: haremCercevesi.geo(p + gurultu),
      dogruluk: 4 + _rnd.nextDouble() * 3,
      zaman: _baslangic.add(Duration(milliseconds: (_simSaniye * 1000).round())),
    ));
  }

  @override
  Future<void> durdur() async {
    _zamanlayici?.cancel();
    _zamanlayici = null;
    await _ctrl.close();
  }
}
