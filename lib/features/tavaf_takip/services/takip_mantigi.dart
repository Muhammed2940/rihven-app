import 'dart:math' as math;

import '../data/takip_konumlari.dart';

/// Açıyı [0, 360) aralığına getirir.
double aci360(double d) => ((d % 360) + 360) % 360;

/// a − b farkı, (−180, 180] aralığında.
double aciFarki(double a, double b) {
  final d = aci360(a - b);
  return d > 180 ? d - 360 : d;
}

/// Matematik açısı (derece): doğu 0, kuzey 90, saat yönünün tersine artar.
double matAci(Vec2 v) => math.atan2(v.y, v.x) * 180 / math.pi;

/// Matematik açısını pusula yönüne çevirir (kuzey 0, doğu 90, saat yönünde).
double pusulaYonu(double matAciDerece) => aci360(90 - matAciDerece);

/// Bir okumanın neden atlandığı.
enum Red { dogruluk, menzil, sicrama }

/// Sayaçların döndürdüğü olay.
sealed class SayimOlayi {
  const SayimOlayi();
}

class Reddedildi extends SayimOlayi {
  const Reddedildi(this.neden);
  final Red neden;
}

class Basladi extends SayimOlayi {
  const Basladi();
}

class SavtTamam extends SayimOlayi {
  const SavtTamam(this.savt);
  final int savt;
  bool get bitti => savt >= 7;
}

class Uyari extends SayimOlayi {
  const Uyari(this.kod);
  final String kod;
}

class Kabul extends SayimOlayi {
  const Kabul();
}

/// Ardışık okumalarla bölge değişimini onaylar (sınırda titremeyi önler).
class BolgeFiltresi<T> {
  BolgeFiltresi(this.baslangic, {this.gerekli = 2}) : _deger = baslangic;

  final T baslangic;
  final int gerekli;
  T _deger;
  T? _aday;
  int _sayac = 0;

  T get deger => _deger;

  /// Yeni okuma; bölge değiştiyse true.
  bool isle(T yeni) {
    if (yeni == _deger) {
      _aday = null;
      _sayac = 0;
      return false;
    }
    if (yeni == _aday) {
      _sayac++;
    } else {
      _aday = yeni;
      _sayac = 1;
    }
    if (_sayac >= gerekli) {
      _deger = yeni;
      _aday = null;
      _sayac = 0;
      return true;
    }
    return false;
  }

  void sifirla([T? d]) {
    _deger = d ?? baslangic;
    _aday = null;
    _sayac = 0;
  }
}

// ---------------------------------------------------------------------------
// Tavaf
// ---------------------------------------------------------------------------

enum TavafBolge { hacerulEsved, multezem, hicrIsmail, ruknYemani, rabbena, makam, diger }

/// Tavaf açı geometrisi. φ: Hacerü'l-Esved hizasından itibaren tavaf yönünde
/// (yukarıdan bakınca saat yönünün tersine) ölçülen açı, [0, 360).
class TavafGeometri {
  TavafGeometri(HaremGeometrisi g)
      : merkez = g.merkez,
        makam = g.makam,
        hacerAci = matAci(g.hacer - g.merkez),
        kapiPhi = aci360(matAci(g.kapi - g.merkez) - matAci(g.hacer - g.merkez)),
        irakiPhi = aci360(matAci(g.iraki - g.merkez) - matAci(g.hacer - g.merkez)),
        samiPhi = aci360(matAci(g.sami - g.merkez) - matAci(g.hacer - g.merkez)),
        yemaniPhi = aci360(matAci(g.yemani - g.merkez) - matAci(g.hacer - g.merkez));

  static final TavafGeometri varsayilan = TavafGeometri(HaremGeometrisi.varsayilan);

  final Vec2 merkez;
  final Vec2 makam;
  final double hacerAci;
  final double kapiPhi;
  final double irakiPhi;
  final double samiPhi;
  final double yemaniPhi;

  /// Hacerü'l-Esved hizası penceresi (±derece).
  static const hacerPencere = 8.0;

  /// Rükn-i Yemânî penceresi (±derece).
  static const yemaniPencere = 7.0;

  /// Makam-ı İbrahim yakınlık yarıçapı (m).
  static const makamYaricap = 4.5;

  double phi(Vec2 p) => aci360(matAci(p - merkez) - hacerAci);

  /// Verilen φ ve yarıçap için yerel konum (demo ve çizim için).
  Vec2 noktaPhi(double phiDerece, double yaricap) {
    final a = (phiDerece + hacerAci) * math.pi / 180;
    return merkez + Vec2(math.cos(a), math.sin(a)) * yaricap;
  }

  /// Konumdan bölge. [tavafBitti] ise Makam-ı İbrahim çevresi daha geniş tutulur.
  TavafBolge bolge(Vec2 p, {bool tavafBitti = false}) {
    final dMakam = p.mesafe(makam);
    if (tavafBitti && dMakam < 25) return TavafBolge.makam;
    final f = phi(p);
    if (f < hacerPencere || f > 360 - hacerPencere) return TavafBolge.hacerulEsved;
    if (f < kapiPhi + 10) return TavafBolge.multezem;
    if (dMakam < makamYaricap) return TavafBolge.makam;
    if (f > irakiPhi + 4 && f < samiPhi - 4) return TavafBolge.hicrIsmail;
    if ((f - yemaniPhi).abs() <= yemaniPencere) return TavafBolge.ruknYemani;
    if (f > yemaniPhi + yemaniPencere) return TavafBolge.rabbena;
    return TavafBolge.diger;
  }
}

/// Açı tabanlı otomatik şavt sayacı.
///
/// Açılar "açılmış" (unwrapped) biriktirilir: Hacer hizası 0°, her tam tur +360°.
/// n. şavt, birikmiş açı n·360° + [histerezis] değerini geçince sayılır. Hiza
/// çevresindeki gürültü (ileri-geri titreme) bu yüzden çift sayım yapamaz.
class TavafSayaci {
  TavafSayaci({
    TavafGeometri? geometri,
    this.maxDogruluk = 25,
    this.histerezis = 6,
    this.minYaricap = 6,
    this.maxYaricap = 260,
    this.maxSicrama = 75,
  }) : g = geometri ?? TavafGeometri.varsayilan;

  final TavafGeometri g;
  double maxDogruluk;
  final double histerezis;
  final double minYaricap;
  final double maxYaricap;
  final double maxSicrama;

  static const toplam = 7;

  int savt = 0;
  bool basladi = false;
  double? _u;
  double? _sonPhi;
  DateTime? _sonZaman;

  /// Birikmiş açı (derece). Başlangıç çizgisinden önce negatiftir.
  double? get birikmisAci => _u;

  /// 0-7 arası sürekli ilerleme (çizim için).
  double get ilerleme {
    final u = _u;
    if (u == null || !basladi) return savt.toDouble();
    return (u / 360).clamp(savt.toDouble(), savt + 0.999).clamp(0, 7).toDouble();
  }

  bool get bitti => savt >= toplam;

  SayimOlayi isle(Vec2 p, double dogruluk, DateTime zaman) {
    if (dogruluk > maxDogruluk) return const Reddedildi(Red.dogruluk);
    final r = p.mesafe(g.merkez);
    if (r < minYaricap || r > maxYaricap) return const Reddedildi(Red.menzil);
    final f = g.phi(p);

    if (_u == null || _sonPhi == null) {
      _sonPhi = f;
      _sonZaman = zaman;
      final taban = savt * 360.0;
      if (f <= 30) {
        _u = taban + f;
        if (!basladi) {
          basladi = true;
          return const Basladi();
        }
      } else {
        // Çizgiye henüz gelinmedi: çizgiye kadar olan kısım sayılmaz.
        _u = taban + f - 360;
      }
      return const Kabul();
    }

    final d = aciFarki(f, _sonPhi!);
    final dt = _sonZaman == null ? 0 : zaman.difference(_sonZaman!).inMilliseconds / 1000.0;
    if (d.abs() > maxSicrama && dt < 10) return const Reddedildi(Red.sicrama);
    _sonPhi = f;
    _sonZaman = zaman;
    if (d.abs() > maxSicrama) return const Kabul(); // uzun kesintiden sonra: yalnız yeni referans

    _u = _u! + d;
    SayimOlayi olay = const Kabul();
    if (!basladi && _u! >= 0) {
      basladi = true;
      olay = const Basladi();
    }
    while (basladi && savt < toplam && _u! >= (savt + 1) * 360 + histerezis) {
      savt++;
      olay = SavtTamam(savt);
    }
    return olay;
  }

  /// Elle düzeltme: sayıyı ayarlar, sonraki sayımı mevcut konuma göre hizalar.
  void elleAyarla(int n) {
    savt = n.clamp(0, toplam);
    if (savt > 0) basladi = true;
    final f = _sonPhi;
    if (f == null) {
      _u = null;
      return;
    }
    final kesir = f >= 360 - 2 * histerezis ? f - 360 : f;
    _u = savt * 360 + kesir;
    if (savt == 0 && kesir < 0) basladi = false;
  }

  void sifirla() {
    savt = 0;
    basladi = false;
    _u = null;
    _sonPhi = null;
    _sonZaman = null;
  }
}

// ---------------------------------------------------------------------------
// Sa'y
// ---------------------------------------------------------------------------

enum SayBolge { safa, merve, yesil, yol, disarida }

enum SayUcu { safa, merve }

/// Safa–Merve ekseni.
class SayGeometri {
  SayGeometri(HaremGeometrisi g, {this.yesilBas = HaremKonumlari.yesilIsikBasMetre, this.yesilSon = HaremKonumlari.yesilIsikSonMetre})
      : safa = g.safa,
        merve = g.merve,
        uzunluk = g.mesaUzunlugu,
        eksen = g.mesaEkseni;

  static final SayGeometri varsayilan = SayGeometri(HaremGeometrisi.varsayilan);

  final Vec2 safa;
  final Vec2 merve;
  final double uzunluk;
  final Vec2 eksen;
  final double yesilBas;
  final double yesilSon;

  /// Uç bölgesi yarıçapı (m): tepeye bu kadar yaklaşınca varılmış sayılır.
  static const ucMesafe = 22.0;

  /// Eksenden en fazla yanal uzaklık (Mes'a genişliği + pay).
  static const maxYanal = 45.0;

  /// (Safa'dan eksen boyunca mesafe, yanal sapma).
  (double, double) izdusum(Vec2 p) {
    final v = p - safa;
    return (v.dot(eksen), v.dot(eksen.sol));
  }

  Vec2 nokta(double t, [double yanal = 0]) => safa + eksen * t + eksen.sol * yanal;

  SayBolge bolgeT(double t) {
    if (t <= ucMesafe) return SayBolge.safa;
    if (t >= uzunluk - ucMesafe) return SayBolge.merve;
    if (t >= yesilBas && t <= yesilSon) return SayBolge.yesil;
    return SayBolge.yol;
  }

  SayBolge bolge(Vec2 p) {
    final (t, y) = izdusum(p);
    if (y.abs() > maxYanal || t < -40 || t > uzunluk + 40) return SayBolge.disarida;
    return bolgeT(t);
  }
}

/// Uç geçişleriyle şavt sayar: Safa→Merve 1, Merve→Safa 2 … 7. şavt Merve'de biter.
class SaySayaci {
  SaySayaci({SayGeometri? geometri, this.maxDogruluk = 25, this.maxHiz = 7}) : g = geometri ?? SayGeometri.varsayilan;

  final SayGeometri g;
  double maxDogruluk;

  /// m/s; bundan hızlı görünen sıçramalar GPS hatası sayılır.
  final double maxHiz;

  static const toplam = 7;

  int savt = 0;
  SayUcu? sonUc;
  double? _sonT;
  DateTime? _sonZaman;

  bool get basladi => sonUc != null || savt > 0;
  bool get bitti => savt >= toplam;

  /// Safa'dan eksen boyunca son geçerli konum (m).
  double? get sonT => _sonT;

  /// 0-7 arası sürekli ilerleme.
  double get ilerleme {
    final t = _sonT;
    if (t == null || sonUc == null || bitti) return savt.toDouble();
    final oran = (t / g.uzunluk).clamp(0.0, 1.0);
    final kesir = sonUc == SayUcu.safa ? oran : 1 - oran;
    return savt + kesir.clamp(0.0, 0.999);
  }

  SayimOlayi isle(Vec2 p, double dogruluk, DateTime zaman) {
    if (dogruluk > maxDogruluk) return const Reddedildi(Red.dogruluk);
    final (t, yanal) = g.izdusum(p);
    if (yanal.abs() > SayGeometri.maxYanal || t < -40 || t > g.uzunluk + 40) return const Reddedildi(Red.menzil);
    if (_sonT != null && _sonZaman != null) {
      final dt = zaman.difference(_sonZaman!).inMilliseconds / 1000.0;
      if (dt > 0 && dt < 30 && (t - _sonT!).abs() / dt > maxHiz) return const Reddedildi(Red.sicrama);
    }
    _sonT = t;
    _sonZaman = zaman;
    if (bitti) return const Kabul();

    final b = g.bolgeT(t);
    if (b == SayBolge.safa) {
      if (sonUc == null) {
        sonUc = SayUcu.safa;
        return const Basladi();
      }
      if (sonUc == SayUcu.merve) {
        savt++;
        sonUc = SayUcu.safa;
        return SavtTamam(savt);
      }
    } else if (b == SayBolge.merve) {
      if (sonUc == null) return const Uyari('safadan_basla');
      if (sonUc == SayUcu.safa) {
        savt++;
        sonUc = SayUcu.merve;
        return SavtTamam(savt);
      }
    }
    return const Kabul();
  }

  /// Elle düzeltme: tek sayıda Merve'de, çift sayıda Safa'da olunduğu varsayılır.
  void elleAyarla(int n) {
    savt = n.clamp(0, toplam);
    if (savt == 0) {
      final t = _sonT;
      sonUc = (t != null && g.bolgeT(t) == SayBolge.safa) ? SayUcu.safa : null;
    } else {
      sonUc = savt.isOdd ? SayUcu.merve : SayUcu.safa;
    }
  }

  void sifirla() {
    savt = 0;
    sonUc = null;
    _sonT = null;
    _sonZaman = null;
  }
}
