import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Basit 3B vektör. x doğu, y kuzey, z yukarı (metre).
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double k) => Vec3(x * k, y * k, z * k);
  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;
  Vec3 cross(Vec3 o) => Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get uzunluk => math.sqrt(x * x + y * y + z * z);
  Vec3 get birim {
    final l = uzunluk;
    return l == 0 ? this : this * (1 / l);
  }

  static Vec3 lerp(Vec3 a, Vec3 b, double t) => a + (b - a) * t;
}

/// Yörünge kamerası: [hedef] etrafında [azimut] (pusula, derece; kameranın hedefe göre
/// bulunduğu yön), [egim] (yerden yükseklik açısı) ve [mesafe] ile tanımlanır.
class Kamera3B {
  const Kamera3B({required this.hedef, required this.azimut, required this.egim, required this.mesafe, this.fov = 50});

  final Vec3 hedef;
  final double azimut;
  final double egim;
  final double mesafe;
  final double fov;

  Kamera3B copyWith({Vec3? hedef, double? azimut, double? egim, double? mesafe}) => Kamera3B(
        hedef: hedef ?? this.hedef,
        azimut: azimut ?? this.azimut,
        egim: egim ?? this.egim,
        mesafe: mesafe ?? this.mesafe,
        fov: fov,
      );

  Vec3 get konum {
    final a = azimut * math.pi / 180;
    final e = egim * math.pi / 180;
    return hedef + Vec3(math.cos(e) * math.sin(a), math.cos(e) * math.cos(a), math.sin(e)) * mesafe;
  }

  /// Azimut en kısa yoldan, mesafe logaritmik ara değerlenir.
  static Kamera3B lerp(Kamera3B a, Kamera3B b, double t) {
    var dAz = (b.azimut - a.azimut) % 360;
    if (dAz > 180) dAz -= 360;
    if (dAz < -180) dAz += 360;
    final m = math.exp(math.log(a.mesafe) + (math.log(b.mesafe) - math.log(a.mesafe)) * t);
    return Kamera3B(
      hedef: Vec3.lerp(a.hedef, b.hedef, t),
      azimut: a.azimut + dAz * t,
      egim: a.egim + (b.egim - a.egim) * t,
      mesafe: m,
      fov: a.fov + (b.fov - a.fov) * t,
    );
  }
}

/// Perspektif izdüşüm: dünya → kamera uzayı → ekran.
class Projektor {
  Projektor(this.kamera, Size boyut)
      : merkez = Offset(boyut.width / 2, boyut.height * 0.52),
        odak = (boyut.height / 2) / math.tan(kamera.fov * math.pi / 360) {
    kameraKonumu = kamera.konum;
    ileri = (kamera.hedef - kameraKonumu).birim;
    final a = kamera.azimut * math.pi / 180;
    // Hedefe bakan izleyicinin sağı; tam tepeden bakışta da tanımlı kalır.
    sag = Vec3(-math.cos(a), math.sin(a), 0);
    yukari = sag.cross(ileri).birim;
  }

  final Kamera3B kamera;
  final Offset merkez;
  final double odak;
  late final Vec3 kameraKonumu;
  late final Vec3 ileri;
  late final Vec3 sag;
  late final Vec3 yukari;

  static const yakin = 0.4;

  Vec3 kameraUzayi(Vec3 p) {
    final v = p - kameraKonumu;
    return Vec3(v.dot(sag), v.dot(yukari), v.dot(ileri));
  }

  Offset ekranaC(Vec3 c) => Offset(merkez.dx + odak * c.x / c.z, merkez.dy - odak * c.y / c.z);

  Offset? ekran(Vec3 p) {
    final c = kameraUzayi(p);
    if (c.z < yakin) return null;
    return ekranaC(c);
  }

  /// Kameradan uzaklık (sıralama için).
  double derinlik(Vec3 p) => (p - kameraKonumu).dot(ileri);

  /// Çokgeni yakın düzleme göre kırpar (Sutherland–Hodgman) ve izdüşürür.
  List<Offset>? cokgen(List<Vec3> dunya) {
    final c = [for (final p in dunya) kameraUzayi(p)];
    final kirp = <Vec3>[];
    for (var i = 0; i < c.length; i++) {
      final a = c[i];
      final b = c[(i + 1) % c.length];
      final aIc = a.z >= yakin;
      final bIc = b.z >= yakin;
      if (aIc) kirp.add(a);
      if (aIc != bIc) {
        final t = (yakin - a.z) / (b.z - a.z);
        kirp.add(Vec3.lerp(a, b, t));
      }
    }
    if (kirp.length < 3) return null;
    return [for (final p in kirp) ekranaC(p)];
  }

  /// Çoklu çizgiyi parçalara ayırıp kırpar.
  List<List<Offset>> cizgi(List<Vec3> dunya, {bool kapali = false}) {
    final sonuc = <List<Offset>>[];
    var parca = <Offset>[];
    final n = kapali ? dunya.length + 1 : dunya.length;
    Vec3? onceki;
    for (var i = 0; i < n; i++) {
      final c = kameraUzayi(dunya[i % dunya.length]);
      if (onceki != null) {
        final aIc = onceki.z >= yakin;
        final bIc = c.z >= yakin;
        if (aIc && bIc) {
          if (parca.isEmpty) parca.add(ekranaC(onceki));
          parca.add(ekranaC(c));
        } else if (aIc != bIc) {
          final t = (yakin - onceki.z) / (c.z - onceki.z);
          final k = Vec3.lerp(onceki, c, t);
          if (aIc) {
            if (parca.isEmpty) parca.add(ekranaC(onceki));
            parca.add(ekranaC(k));
            sonuc.add(parca);
            parca = <Offset>[];
          } else {
            parca = [ekranaC(k), ekranaC(c)];
          }
        }
      }
      onceki = c;
    }
    if (parca.length > 1) sonuc.add(parca);
    return sonuc;
  }
}

/// Düz yüz (çokgen). [tekYuz] ise arkası dönükken çizilmez (kapalı cisimler).
class Yuz3B {
  Yuz3B(this.noktalar, this.renk, {this.tekYuz = true, this.kenar, this.golge = true, this.ekler = const []})
      : normal = _newell(noktalar),
        orta = _orta(noktalar);

  final List<Vec3> noktalar;
  final Color renk;
  final bool tekYuz;
  final Color? kenar;
  final bool golge;

  /// Yüzün hemen üstüne çizilen süsler (kuşak, kapı, işaret).
  final List<Yuz3B> ekler;
  final Vec3 normal;
  final Vec3 orta;

  static Vec3 _newell(List<Vec3> p) {
    double x = 0, y = 0, z = 0;
    for (var i = 0; i < p.length; i++) {
      final a = p[i];
      final b = p[(i + 1) % p.length];
      x += (a.y - b.y) * (a.z + b.z);
      y += (a.z - b.z) * (a.x + b.x);
      z += (a.x - b.x) * (a.y + b.y);
    }
    return Vec3(x, y, z).birim;
  }

  static Vec3 _orta(List<Vec3> p) {
    var s = const Vec3(0, 0, 0);
    for (final v in p) {
      s = s + v;
    }
    return s * (1 / p.length);
  }
}

class Cizgi3B {
  const Cizgi3B(this.noktalar, this.renk, {this.kalinlik = 1.5, this.kapali = false, this.kesikli = false});

  final List<Vec3> noktalar;
  final Color renk;
  final double kalinlik;
  final bool kapali;
  final bool kesikli;
}

class Etiket3B {
  const Etiket3B(this.konum, this.metin, {this.anahtar, this.oncelik = 0});

  final Vec3 konum;
  final String metin;

  /// Vurgulanacak bölgeyle eşleşme anahtarı.
  final String? anahtar;
  final int oncelik;
}

/// Durağan sahne: zemin, zemin çizgileri, cisimler ve etiketler.
class Sahne3B {
  const Sahne3B({this.zemin = const [], this.zeminCizgileri = const [], this.cisimler = const [], this.etiketler = const []});

  final List<Yuz3B> zemin;
  final List<Cizgi3B> zeminCizgileri;
  final List<Yuz3B> cisimler;
  final List<Etiket3B> etiketler;
}

/// Sahneyi kamera açısından çizer (ressam algoritması + arka yüz ayıklama).
class Sahne3BPainter extends CustomPainter {
  Sahne3BPainter({
    required this.sahne,
    required this.kamera,
    required this.iz,
    required this.kullanici,
    required this.nabiz,
    this.vurgu,
    this.dogrulukYaricap,
  });

  final Sahne3B sahne;
  final Kamera3B kamera;
  final List<Vec3> iz;
  final Vec3? kullanici;
  final double nabiz;
  final String? vurgu;
  final double? dogrulukYaricap;

  static final _isik = const Vec3(0.35, -0.55, 0.76).birim;

  Color _golgele(Yuz3B y) {
    if (!y.golge) return y.renk;
    final k = 0.58 + 0.42 * math.max(0, y.normal.dot(_isik));
    return Color.lerp(Colors.black, y.renk, k)!.withValues(alpha: y.renk.a);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pr = Projektor(kamera, size);
    canvas.clipRect(Offset.zero & size);

    // Gökyüzü / arka plan
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
          AppColors.mint,
          AppColors.krem,
        ]),
    );

    final dolgu = Paint()..style = PaintingStyle.fill..isAntiAlias = true;
    final kenar = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..isAntiAlias = true;

    void yuzCiz(Yuz3B y) {
      final pts = pr.cokgen(y.noktalar);
      if (pts == null) return;
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, dolgu..color = _golgele(y));
      if (y.kenar != null) canvas.drawPath(path, kenar..color = y.kenar!);
    }

    bool gorunur(Yuz3B y) => !y.tekYuz || y.normal.dot(pr.kameraKonumu - y.orta) > 0;

    // 1) Zemin
    for (final y in sahne.zemin) {
      yuzCiz(y);
    }

    // 2) Zemin çizgileri
    for (final c in sahne.zeminCizgileri) {
      _cizgiCiz(canvas, pr, c);
    }

    // 3) İz
    if (iz.length > 1) {
      final parcalar = pr.cizgi(iz);
      for (final p in parcalar) {
        final path = Path()..addPolygon(p, false);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = AppColors.gold.withValues(alpha: 0.35),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = AppColors.goldDark,
        );
      }
    }

    // Doğruluk halkası (zeminde)
    final ku = kullanici;
    if (ku != null && dogrulukYaricap != null && dogrulukYaricap! > 0) {
      final r = dogrulukYaricap!.clamp(1.0, 40.0);
      final halka = [
        for (var i = 0; i < 28; i++)
          Vec3(ku.x + r * math.cos(i * math.pi / 14), ku.y + r * math.sin(i * math.pi / 14), 0.05),
      ];
      final pts = pr.cokgen(halka);
      if (pts != null) {
        canvas.drawPath(Path()..addPolygon(pts, true), Paint()..color = AppColors.primary.withValues(alpha: 0.10));
      }
    }

    // 4) Cisimler: görünür yüzler uzaktan yakına
    final gorunen = [for (final y in sahne.cisimler) if (gorunur(y)) y];
    final derin = {for (final y in gorunen) y: pr.derinlik(y.orta)};
    gorunen.sort((a, b) => derin[b]!.compareTo(derin[a]!));
    for (final y in gorunen) {
      yuzCiz(y);
      for (final e in y.ekler) {
        yuzCiz(e);
      }
    }

    // 5) Kullanıcı
    if (ku != null) {
      final zemin = pr.ekran(Vec3(ku.x, ku.y, 0.1));
      final tepe = pr.ekran(Vec3(ku.x, ku.y, 1.7));
      if (zemin != null && tepe != null) {
        final olcek = (zemin - tepe).distance.clamp(6.0, 60.0);
        final r = (olcek * 0.35).clamp(6.0, 14.0);
        canvas.drawLine(zemin, tepe, Paint()
          ..color = AppColors.emerald800.withValues(alpha: 0.5)
          ..strokeWidth = 2);
        canvas.drawCircle(
            tepe, r * (1.6 + nabiz * 1.2), Paint()..color = AppColors.gold.withValues(alpha: 0.35 * (1 - nabiz)));
        canvas.drawCircle(tepe, r + 2.5, Paint()..color = Colors.white);
        canvas.drawCircle(tepe, r, Paint()..color = AppColors.primary);
        canvas.drawCircle(tepe, r * 0.42, Paint()..color = AppColors.goldLight);
      }
    }

    // 6) Etiketler
    final etiketler = <(Offset, Etiket3B, double)>[];
    for (final e in sahne.etiketler) {
      final o = pr.ekran(e.konum);
      if (o == null || !(Offset.zero & size).inflate(40).contains(o)) continue;
      etiketler.add((o, e, pr.derinlik(e.konum)));
    }
    etiketler.sort((a, b) => b.$3.compareTo(a.$3));
    final dolu = <Rect>[];
    for (final (o, e, _) in etiketler.reversed) {
      final vurgulu = e.anahtar != null && e.anahtar == vurgu;
      final tp = TextPainter(
        text: TextSpan(
          text: e.metin,
          style: TextStyle(
            fontSize: vurgulu ? 11.5 : 10,
            fontWeight: vurgulu ? FontWeight.w800 : FontWeight.w600,
            color: vurgulu ? AppColors.onAccent : AppColors.text,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final rect = Rect.fromCenter(center: o.translate(0, -12), width: tp.width + 12, height: tp.height + 5);
      if (!vurgulu && dolu.any((r) => r.overlaps(rect))) continue;
      dolu.add(rect);
      canvas.drawCircle(o, 2.4, Paint()..color = vurgulu ? AppColors.gold : AppColors.primary);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(7)),
        Paint()..color = vurgulu ? AppColors.gold : Colors.white.withValues(alpha: 0.9),
      );
      tp.paint(canvas, rect.topLeft + const Offset(6, 2.5));
    }
  }

  void _cizgiCiz(Canvas canvas, Projektor pr, Cizgi3B c) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = c.kalinlik
      ..strokeCap = StrokeCap.round
      ..color = c.renk
      ..isAntiAlias = true;
    for (final p in pr.cizgi(c.noktalar, kapali: c.kapali)) {
      if (!c.kesikli) {
        canvas.drawPath(Path()..addPolygon(p, false), paint);
        continue;
      }
      for (var i = 0; i + 1 < p.length; i += 2) {
        canvas.drawLine(p[i], p[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant Sahne3BPainter old) => true;
}

// ---------------------------------------------------------------------------
// Geometri yardımcıları
// ---------------------------------------------------------------------------

/// Tabanı saat yönünün tersine verilen dik prizmanın yan yüzleri ve tavanı.
List<Yuz3B> prizma(List<Vec3> taban, double yukseklik, Color renk, {Color? tavanRengi, Color? kenar}) {
  final yuzler = <Yuz3B>[];
  for (var i = 0; i < taban.length; i++) {
    final a = taban[i];
    final b = taban[(i + 1) % taban.length];
    yuzler.add(Yuz3B([a, b, b + Vec3(0, 0, yukseklik), a + Vec3(0, 0, yukseklik)], renk, kenar: kenar));
  }
  yuzler.add(Yuz3B([for (final p in taban) p + Vec3(0, 0, yukseklik)], tavanRengi ?? renk, kenar: kenar));
  return yuzler;
}

/// Yatay daire noktaları (z sabit).
List<Vec3> daire(double cx, double cy, double r, {double z = 0, int n = 64}) => [
      for (var i = 0; i < n; i++) Vec3(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n), z),
    ];
