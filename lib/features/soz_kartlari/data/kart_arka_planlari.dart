import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../info_screen/data/gezi_gorselleri.dart';

/// Kart arka planı: gradyan renk, çizilmiş manzara ya da gömülü fotoğraf.
class KartArkaPlan {
  const KartArkaPlan.gradyan(this.renkler, {this.acik = false}) : foto = null, manzara = null;
  const KartArkaPlan.foto(this.foto) : renkler = const [], acik = false, manzara = null;
  const KartArkaPlan.manzara(this.manzara) : renkler = const [], acik = false, foto = null;

  final List<Color> renkler;
  final String? foto;
  final Manzara? manzara;

  /// Açık zeminde koyu yazı.
  final bool acik;
}

// ---------------------------------------------------------------------------
// 100 renk: 20 ton × 5 biçim (derin, canlı, pastel, gece, iki ton)
// ---------------------------------------------------------------------------

List<KartArkaPlan> renkArkaPlanlari() {
  final out = <KartArkaPlan>[];
  // Zümrüt ve altın başta: uygulamanın kendi renkleri.
  const tonlar = [160, 42, 0, 15, 28, 55, 75, 95, 125, 145, 175, 190, 205, 220, 235, 255, 275, 295, 320, 340];
  Color h(double ton, double doy, double ac) => HSLColor.fromAHSL(1, ton % 360, doy, ac).toColor();
  for (final t in tonlar) {
    final d = t.toDouble();
    out
      ..add(KartArkaPlan.gradyan([h(d, 0.55, 0.12), h(d + 8, 0.45, 0.32)]))
      ..add(KartArkaPlan.gradyan([h(d - 10, 0.75, 0.38), h(d + 18, 0.70, 0.55)]))
      ..add(KartArkaPlan.gradyan([h(d, 0.55, 0.95), h(d + 14, 0.50, 0.85)], acik: true))
      ..add(KartArkaPlan.gradyan([const Color(0xFF07090F), h(d, 0.50, 0.22), h(d + 20, 0.55, 0.40)]))
      ..add(KartArkaPlan.gradyan([h(d, 0.60, 0.30), h(d + 60, 0.55, 0.45)]));
  }
  return out;
}

// ---------------------------------------------------------------------------
// 100 manzara: 10 sahne × 10 renk paleti, kodla çizilir (APK'ya resim eklemez)
// ---------------------------------------------------------------------------

enum ManzaraTuru { gunbatimi, daglar, col, gece, deniz, orman, bulut, vaha, aurora, sehir }

/// Gökyüzü üst/alt, güneş/ay, ön plan katmanı.
class ManzaraPalet {
  const ManzaraPalet(this.ust, this.alt, this.isik, this.zemin);

  final Color ust;
  final Color alt;
  final Color isik;
  final Color zemin;
}

const _paletler = [
  ManzaraPalet(Color(0xFF2B1B4A), Color(0xFFF08A4B), Color(0xFFFFD27A), Color(0xFF1A1030)), // akşam
  ManzaraPalet(Color(0xFF0E2A47), Color(0xFF6FA8C9), Color(0xFFFFF3C4), Color(0xFF0A1C2E)), // sabah mavisi
  ManzaraPalet(Color(0xFF3A0F2E), Color(0xFFE0546A), Color(0xFFFFB36B), Color(0xFF220818)), // kızıl
  ManzaraPalet(Color(0xFF051F20), Color(0xFF3F8F78), Color(0xFFE2C27F), Color(0xFF031414)), // zümrüt
  ManzaraPalet(Color(0xFF1B1035), Color(0xFF8C6BC4), Color(0xFFF3E1FF), Color(0xFF110A22)), // lavanta
  ManzaraPalet(Color(0xFF3B2410), Color(0xFFE6A55A), Color(0xFFFFE6A8), Color(0xFF241505)), // kehribar
  ManzaraPalet(Color(0xFF06202E), Color(0xFF2FA3A6), Color(0xFFD8FFF5), Color(0xFF031319)), // turkuaz
  ManzaraPalet(Color(0xFF101318), Color(0xFF4A5568), Color(0xFFE8ECF2), Color(0xFF07080A)), // gri gece
  ManzaraPalet(Color(0xFF52203A), Color(0xFFF6B6A8), Color(0xFFFFF0E0), Color(0xFF2E1020)), // pembe şafak
  ManzaraPalet(Color(0xFF0B2A1A), Color(0xFFA7C957), Color(0xFFFFF7B0), Color(0xFF06170E)), // bahar
];

class Manzara {
  const Manzara(this.tur, this.palet);

  final ManzaraTuru tur;
  final int palet;

  ManzaraPalet get p => _paletler[palet % _paletler.length];
}

List<KartArkaPlan> manzaraArkaPlanlari() => [
  for (final t in ManzaraTuru.values)
    for (var i = 0; i < _paletler.length; i++) KartArkaPlan.manzara(Manzara(t, i)),
];

/// Gezi fotoğrafları (Mekke, Medine ve ziyaret yerleri).
List<KartArkaPlan> fotoArkaPlanlari() => [
  for (final id in kGeziGorselIdleri)
    if (geziGorselAsset(id) != null) KartArkaPlan.foto(geziGorselAsset(id)),
];

const kGeziGorselIdleri = [
  'mescid_i_haram',
  'mescid_i_nebevi',
  'kuba',
  'hira',
  'arafat',
  'kibleteyn',
  'mescid_i_cuma',
  'uhud',
  'sevr',
  'taif',
  'baki',
  'bedir',
  'cennetul_mualla',
  'cidde_balad',
  'cirane',
  'ebu_kubeys',
  'hayber',
  'mescid_i_biat',
  'mescid_i_cin',
  'mescid_i_icabe',
  'mescid_i_nemire',
  'mevlid',
  'mina',
  'muzdelife',
  'tebuk',
  'tenim',
  'yedi_mescitler',
  'ayn_i_zubeyde',
  'hicaz_demiryolu',
  'kisve_fabrikasi',
  'kuran_basim_kompleksi',
];

/// Manzara çizicisi. Aynı manzara her seferinde aynı çizilir (sabit tohum).
class ManzaraPainter extends CustomPainter {
  const ManzaraPainter(this.m);

  final Manzara m;

  @override
  void paint(Canvas c, Size s) {
    final p = m.p;
    final r = math.Random(m.tur.index * 37 + m.palet * 11 + 5);
    final w = s.width, h = s.height;
    final tum = Offset.zero & s;

    // Gökyüzü
    c.drawRect(
      tum,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.ust, Color.lerp(p.ust, p.alt, 0.55)!, p.alt],
          stops: const [0, 0.55, 1],
        ).createShader(tum),
    );

    void yildizlar(int n, double ustSinir) {
      final paint = Paint()..color = Colors.white;
      for (var i = 0; i < n; i++) {
        final x = r.nextDouble() * w, y = r.nextDouble() * h * ustSinir;
        paint.color = Colors.white.withValues(alpha: 0.3 + r.nextDouble() * 0.6);
        c.drawCircle(Offset(x, y), (0.4 + r.nextDouble() * 1.1) * w / 360, paint);
      }
    }

    void gunes(Offset o, double rr, {double parilti = 3}) {
      c.drawCircle(
        o,
        rr * parilti,
        Paint()
          ..shader = RadialGradient(
            colors: [p.isik.withValues(alpha: 0.45), p.isik.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: o, radius: rr * parilti)),
      );
      c.drawCircle(o, rr, Paint()..color = p.isik);
    }

    void hilal(Offset o, double rr) {
      final yol = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: o, radius: rr)),
        Path()..addOval(Rect.fromCircle(center: o + Offset(rr * 0.42, -rr * 0.18), radius: rr * 0.86)),
      );
      c.drawCircle(
        o,
        rr * 3,
        Paint()
          ..shader = RadialGradient(
            colors: [p.isik.withValues(alpha: 0.25), p.isik.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: o, radius: rr * 3)),
      );
      c.drawPath(yol, Paint()..color = p.isik);
    }

    /// Dalgalı sırt (dağ, tepe, kum).
    void sirt(double taban, double genlik, Color renk, {int tepe = 5, bool sivri = false}) {
      final yol = Path()..moveTo(0, h);
      yol.lineTo(0, taban);
      final adim = w / tepe;
      for (var i = 0; i < tepe; i++) {
        final x0 = i * adim;
        final yTepe = taban - genlik * (0.45 + r.nextDouble() * 0.55);
        if (sivri) {
          yol.lineTo(x0 + adim * (0.35 + r.nextDouble() * 0.3), yTepe);
          yol.lineTo(x0 + adim, taban - genlik * r.nextDouble() * 0.3);
        } else {
          yol.quadraticBezierTo(x0 + adim / 2, yTepe - genlik * 0.3, x0 + adim, taban - genlik * r.nextDouble() * 0.25);
        }
      }
      yol
        ..lineTo(w, h)
        ..close();
      c.drawPath(yol, Paint()..color = renk);
    }

    Color katman(double t) => Color.lerp(p.alt, p.zemin, t)!;

    switch (m.tur) {
      case ManzaraTuru.gunbatimi:
        gunes(Offset(w * 0.5, h * 0.62), w * 0.11);
        sirt(h * 0.70, h * 0.08, katman(0.55), tepe: 4);
        sirt(h * 0.80, h * 0.06, katman(0.8), tepe: 6);
        c.drawRect(Rect.fromLTWH(0, h * 0.86, w, h * 0.14), Paint()..color = p.zemin);
      case ManzaraTuru.daglar:
        gunes(Offset(w * 0.72, h * 0.28), w * 0.06);
        sirt(h * 0.55, h * 0.22, katman(0.35), tepe: 3, sivri: true);
        sirt(h * 0.68, h * 0.20, katman(0.6), tepe: 4, sivri: true);
        sirt(h * 0.82, h * 0.14, katman(0.85), tepe: 5, sivri: true);
      case ManzaraTuru.col:
        hilal(Offset(w * 0.7, h * 0.22), w * 0.07);
        yildizlar(40, 0.5);
        sirt(h * 0.68, h * 0.10, katman(0.45), tepe: 2);
        sirt(h * 0.78, h * 0.09, katman(0.7), tepe: 3);
        sirt(h * 0.9, h * 0.07, p.zemin, tepe: 2);
      case ManzaraTuru.gece:
        yildizlar(140, 0.95);
        hilal(Offset(w * 0.3, h * 0.25), w * 0.09);
        sirt(h * 0.9, h * 0.05, p.zemin, tepe: 6);
      case ManzaraTuru.deniz:
        gunes(Offset(w * 0.5, h * 0.48), w * 0.09);
        final deniz = Rect.fromLTWH(0, h * 0.55, w, h * 0.45);
        c.drawRect(
          deniz,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [katman(0.4), p.zemin],
            ).createShader(deniz),
        );
        // Işık yolu ve dalgalar
        final dalga = Paint()
          ..color = p.isik.withValues(alpha: 0.35)
          ..strokeWidth = 1.4 * w / 360
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 18; i++) {
          final y = h * (0.57 + i * 0.022);
          final gen = w * (0.05 + i * 0.012) * (0.6 + r.nextDouble() * 0.6);
          c.drawLine(Offset(w * 0.5 - gen, y), Offset(w * 0.5 + gen, y), dalga);
        }
      case ManzaraTuru.orman:
        gunes(Offset(w * 0.25, h * 0.3), w * 0.05);
        sirt(h * 0.66, h * 0.08, katman(0.4), tepe: 3);
        for (final (taban, renk, adet, boy) in [(h * 0.78, katman(0.65), 9, 0.16), (h * 0.92, p.zemin, 7, 0.22)]) {
          final paint = Paint()..color = renk;
          for (var i = 0; i < adet; i++) {
            final x = (i + r.nextDouble() * 0.6) * w / (adet - 1);
            final b = h * boy * (0.7 + r.nextDouble() * 0.5);
            final gen = b * 0.32;
            c.drawPath(
              Path()
                ..moveTo(x, taban - b)
                ..lineTo(x - gen, taban)
                ..lineTo(x + gen, taban)
                ..close(),
              paint,
            );
          }
          c.drawRect(Rect.fromLTWH(0, taban - 1, w, h - taban + 1), paint);
        }
      case ManzaraTuru.bulut:
        gunes(Offset(w * 0.62, h * 0.32), w * 0.07);
        for (var i = 0; i < 7; i++) {
          final o = Offset(r.nextDouble() * w, h * (0.15 + r.nextDouble() * 0.6));
          final bw = w * (0.25 + r.nextDouble() * 0.25);
          final paint = Paint()..color = Colors.white.withValues(alpha: 0.10 + r.nextDouble() * 0.18);
          for (var j = 0; j < 4; j++) {
            c.drawCircle(o + Offset((j - 1.5) * bw * 0.22, (j.isEven ? 0 : -bw * 0.08)), bw * 0.2, paint);
          }
        }
        sirt(h * 0.9, h * 0.04, p.zemin, tepe: 5);
      case ManzaraTuru.vaha:
        gunes(Offset(w * 0.5, h * 0.55), w * 0.12);
        sirt(h * 0.75, h * 0.06, katman(0.6), tepe: 3);
        c.drawRect(Rect.fromLTWH(0, h * 0.82, w, h * 0.18), Paint()..color = p.zemin);
        final palm = Paint()
          ..color = p.zemin
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        for (final (x, boy) in [(w * 0.18, 0.36), (w * 0.3, 0.27), (w * 0.82, 0.32)]) {
          final ust = Offset(x + w * 0.03, h * (0.84 - boy));
          palm.strokeWidth = 4 * w / 360;
          c.drawPath(
            Path()
              ..moveTo(x, h * 0.84)
              ..quadraticBezierTo(x - w * 0.02, h * (0.84 - boy / 2), ust.dx, ust.dy),
            palm,
          );
          palm.strokeWidth = 3 * w / 360;
          for (var k = 0; k < 6; k++) {
            final aci = -math.pi + k * math.pi / 5;
            final uc = ust + Offset(math.cos(aci) * w * 0.09, math.sin(aci).abs() * w * 0.05 - w * 0.01);
            c.drawPath(
              Path()
                ..moveTo(ust.dx, ust.dy)
                ..quadraticBezierTo((ust.dx + uc.dx) / 2, ust.dy - w * 0.03, uc.dx, uc.dy),
              palm,
            );
          }
        }
      case ManzaraTuru.aurora:
        yildizlar(90, 0.8);
        for (var i = 0; i < 4; i++) {
          final y0 = h * (0.18 + i * 0.09);
          final yol = Path()..moveTo(0, y0);
          for (var x = 0.0; x <= w; x += w / 12) {
            yol.lineTo(x, y0 + math.sin(x / w * math.pi * 2 + i) * h * 0.05);
          }
          c.drawPath(
            yol,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = h * 0.09
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.05)
              ..color = Color.lerp(p.isik, p.alt, i / 4)!.withValues(alpha: 0.35),
          );
        }
        sirt(h * 0.82, h * 0.12, p.zemin, tepe: 4, sivri: true);
      case ManzaraTuru.sehir:
        hilal(Offset(w * 0.74, h * 0.2), w * 0.06);
        yildizlar(50, 0.55);
        // Kubbe ve minare silueti
        final paint = Paint()..color = p.zemin;
        final taban = h * 0.8;
        c.drawRect(Rect.fromLTWH(0, taban, w, h - taban), paint);
        c.drawRect(Rect.fromLTWH(w * 0.08, taban - h * 0.08, w * 0.84, h * 0.08), paint);
        for (final (cx, rr) in [(w * 0.5, w * 0.16), (w * 0.28, w * 0.08), (w * 0.72, w * 0.08)]) {
          c.drawArc(Rect.fromCircle(center: Offset(cx, taban - h * 0.08), radius: rr), math.pi, math.pi, true, paint);
          c.drawRect(Rect.fromLTWH(cx - w * 0.004, taban - h * 0.08 - rr - w * 0.05, w * 0.008, w * 0.05), paint);
        }
        for (final x in [w * 0.12, w * 0.88]) {
          c.drawRect(Rect.fromLTWH(x - w * 0.017, taban - h * 0.36, w * 0.034, h * 0.36), paint);
          c.drawPath(
            Path()
              ..moveTo(x - w * 0.022, taban - h * 0.36)
              ..lineTo(x, taban - h * 0.44)
              ..lineTo(x + w * 0.022, taban - h * 0.36)
              ..close(),
            paint,
          );
        }
    }
  }

  @override
  bool shouldRepaint(covariant ManzaraPainter old) => old.m.tur != m.tur || old.m.palet != m.palet;
}

/// Arka planın kendisi (kartta ve küçük önizlemede). Fotoğraf ve manzaralarda yazı okunsun
/// diye üstten alta koyulaşan bir perde çizilir.
class ArkaPlanZemin extends StatelessWidget {
  const ArkaPlanZemin({super.key, required this.arka, this.kucuk = false});

  final KartArkaPlan arka;
  final bool kucuk;

  @override
  Widget build(BuildContext context) {
    if (arka.foto != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(arka.foto!, fit: BoxFit.cover, cacheWidth: kucuk ? 160 : null),
          if (!kucuk)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66000000), Color(0xB3051F20), Color(0xCC000000)],
                ),
              ),
            ),
        ],
      );
    }
    final m = arka.manzara;
    if (m != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: ManzaraPainter(m))),
          if (!kucuk)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x40000000), Color(0x59000000), Color(0x80000000)],
                ),
              ),
            ),
        ],
      );
    }
    final r = arka.renkler;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: r.length == 1 ? [r[0], r[0]] : r,
        ),
      ),
    );
  }
}
