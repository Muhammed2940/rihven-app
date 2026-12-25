import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

import '../models/vakit_ayeti.dart';

/// Duvar kâğıdını ekran çözünürlüğünde çizer (dart:ui, widget ağacı gerekmez).
///
/// Düzen: kilit ekranında saat üstte, ana ekranda simgeler altta kaldığı için yazı bloğu
/// ekranın orta bandına (≈%34–%78) yerleşir. Uzun ayetlerde yazı boyu kendiliğinden küçülür.
class DuvarCizici {
  DuvarCizici._();

  /// Meal ve etiket yazı tipi (null: sistem yazı tipi). Testte görünür bir font verilir.
  @visibleForTesting
  static String? latinFont;

  static const _altin = ui.Color(0xFFE2C27F);
  static const _altinKoyu = ui.Color(0xFFC6993B);

  /// Vakte göre gökyüzü renkleri (üstten alta).
  static List<ui.Color> _gok(AyetVakti v) => switch (v) {
    AyetVakti.imsak => const [ui.Color(0xFF0A1630), ui.Color(0xFF2B3566), ui.Color(0xFF8C6B8E), ui.Color(0xFFF0B184)],
    AyetVakti.ogle => const [ui.Color(0xFF0E4D7A), ui.Color(0xFF2F7DB0), ui.Color(0xFF8CC3DE), ui.Color(0xFFE6F1EC)],
    AyetVakti.ikindi => const [ui.Color(0xFF1D4A55), ui.Color(0xFF5C7F73), ui.Color(0xFFD3A35A), ui.Color(0xFFF4D9A1)],
    AyetVakti.aksam => const [ui.Color(0xFF160C2E), ui.Color(0xFF5A2350), ui.Color(0xFFB8485A), ui.Color(0xFFEE8A45)],
    AyetVakti.yatsi => const [ui.Color(0xFF01060D), ui.Color(0xFF051F20), ui.Color(0xFF0B2B26), ui.Color(0xFF163832)],
  };

  /// [boyut] fiziksel piksel. PNG baytları döner.
  static Future<Uint8List> ciz({
    required DuvarSlotu slot,
    required ui.Size boyut,
    required String dil,
    required String vakitEtiketi,
    required String marka,
  }) async {
    final w = boyut.width, h = boyut.height;
    final s = w / 1080; // ölçek
    final kayit = ui.PictureRecorder();
    final c = ui.Canvas(kayit, ui.Rect.fromLTWH(0, 0, w, h));

    if (slot.fotograf != null) {
      await _fotograf(c, slot.fotograf!, w, h);
    } else {
      _gokyuzu(c, slot.vakit, w, h, s);
    }

    _yaziBlogu(c, slot, w, h, s, dil, vakitEtiketi, marka);

    final resim = await kayit.endRecording().toImage(w.round(), h.round());
    final bayt = await resim.toByteData(format: ui.ImageByteFormat.png);
    resim.dispose();
    return bayt!.buffer.asUint8List();
  }

  // ───────── Arka planlar ─────────

  static Future<void> _fotograf(ui.Canvas c, String asset, double w, double h) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final img = (await codec.getNextFrame()).image;
    // "cover" yerleşimi: ortadan kırp.
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final oran = math.max(w / iw, h / ih);
    final kw = w / oran, kh = h / oran;
    final src = ui.Rect.fromLTWH((iw - kw) / 2, (ih - kh) / 2, kw, kh);
    c.drawImageRect(img, src, ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..filterQuality = ui.FilterQuality.high);
    img.dispose();
    // Okunurluk: zümrüt-siyah karartma, ortada daha yoğun.
    c.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset.zero,
          ui.Offset(0, h),
          const [ui.Color(0x55000000), ui.Color(0xB3051F20), ui.Color(0xCC051F20), ui.Color(0x99000000)],
          const [0, 0.38, 0.72, 1],
        ),
    );
  }

  static void _gokyuzu(ui.Canvas c, AyetVakti v, double w, double h, double s) {
    final renk = _gok(v);
    c.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..shader = ui.Gradient.linear(ui.Offset.zero, ui.Offset(0, h), renk, const [0, 0.35, 0.68, 1]),
    );

    final rnd = math.Random(v.index * 97 + 13);
    final gece = v == AyetVakti.yatsi || v == AyetVakti.imsak || v == AyetVakti.aksam;
    if (gece) {
      // Yıldızlar: üst yarıda, gece yoğun, sabah/akşam seyrek.
      final adet = v == AyetVakti.yatsi ? 170 : 60;
      final p = ui.Paint();
      for (var i = 0; i < adet; i++) {
        final y = math.pow(rnd.nextDouble(), 1.6) * h * (v == AyetVakti.yatsi ? 0.62 : 0.4);
        final x = rnd.nextDouble() * w;
        final r = (0.8 + rnd.nextDouble() * 2.2) * s;
        p.color = ui.Color.fromARGB((60 + rnd.nextInt(170)), 255, 248, 230);
        c.drawCircle(ui.Offset(x, y), r, p);
      }
    }

    // Gök cismi: hilal (gece), güneş (gündüz/akşam).
    switch (v) {
      case AyetVakti.yatsi:
        _hilal(c, ui.Offset(w * 0.74, h * 0.6), 70 * s, const ui.Color(0xFF051F20));
      case AyetVakti.imsak:
        _hilal(c, ui.Offset(w * 0.24, h * 0.62), 46 * s, const ui.Color(0xFF0E1A38));
        _parilti(c, ui.Offset(w * 0.5, h * 0.86), w * 0.9, const ui.Color(0x66FFC98F));
      case AyetVakti.ogle:
        _parilti(c, ui.Offset(w * 0.76, h * 0.6), w * 0.55, const ui.Color(0x99FFFFFF));
        c.drawCircle(ui.Offset(w * 0.76, h * 0.6), 60 * s, ui.Paint()..color = const ui.Color(0xEEFFFDF2));
      case AyetVakti.ikindi:
        _parilti(c, ui.Offset(w * 0.28, h * 0.62), w * 0.6, const ui.Color(0x88FFE2A6));
        c.drawCircle(ui.Offset(w * 0.28, h * 0.62), 58 * s, ui.Paint()..color = const ui.Color(0xEEFFEBC2));
      case AyetVakti.aksam:
        _parilti(c, ui.Offset(w * 0.5, h * 0.82), w * 0.85, const ui.Color(0x99FFB070));
        c.drawCircle(ui.Offset(w * 0.5, h * 0.84), 95 * s, ui.Paint()..color = const ui.Color(0xDDFFC27A));
    }

    _camiSilueti(c, w, h, s, v);
  }

  static void _parilti(ui.Canvas c, ui.Offset o, double r, ui.Color renk) {
    c.drawCircle(o, r, ui.Paint()..shader = ui.Gradient.radial(o, r, [renk, renk.withValues(alpha: 0)]));
  }

  static void _hilal(ui.Canvas c, ui.Offset o, double r, ui.Color zemin) {
    _parilti(c, o, r * 3, const ui.Color(0x33FFF3C8));
    final ay = ui.Path()..addOval(ui.Rect.fromCircle(center: o, radius: r));
    final kesik = ui.Path()..addOval(ui.Rect.fromCircle(center: o + ui.Offset(r * 0.42, -r * 0.18), radius: r * 0.86));
    c.drawPath(ui.Path.combine(ui.PathOperation.difference, ay, kesik), ui.Paint()..color = const ui.Color(0xFFFFF1C9));
  }

  /// Alt kenarda kubbe ve minarelerden oluşan sade cami silueti.
  static void _camiSilueti(ui.Canvas c, double w, double h, double s, AyetVakti v) {
    final renk = switch (v) {
      AyetVakti.ogle => const ui.Color(0xCC163832),
      AyetVakti.ikindi => const ui.Color(0xE6163832),
      _ => const ui.Color(0xF2030E10),
    };
    final p = ui.Paint()..color = renk;
    final taban = h;
    final govdeUst = h * 0.935;
    final path = ui.Path()..addRect(ui.Rect.fromLTRB(0, govdeUst, w, taban));

    void kubbe(double cx, double r, double ust) {
      path.addRect(ui.Rect.fromLTRB(cx - r * 1.05, ust, cx + r * 1.05, govdeUst + 1));
      path.addArc(ui.Rect.fromCircle(center: ui.Offset(cx, ust), radius: r), math.pi, math.pi);
      // Alem
      path.addRect(ui.Rect.fromLTWH(cx - 2.5 * s, ust - r - 34 * s, 5 * s, 34 * s));
      path.addOval(ui.Rect.fromCircle(center: ui.Offset(cx, ust - r - 38 * s), radius: 7 * s));
    }

    void minare(double cx, double boy) {
      final gw = 26 * s;
      final ust = govdeUst - boy;
      path.addRect(ui.Rect.fromLTRB(cx - gw / 2, ust, cx + gw / 2, govdeUst + 1));
      // Şerefe
      path.addRect(ui.Rect.fromLTRB(cx - gw * 0.85, ust + boy * 0.28, cx + gw * 0.85, ust + boy * 0.28 + 10 * s));
      path.addRect(ui.Rect.fromLTRB(cx - gw * 0.85, ust + boy * 0.55, cx + gw * 0.85, ust + boy * 0.55 + 10 * s));
      // Külah
      path
        ..moveTo(cx - gw / 2 - 2 * s, ust)
        ..lineTo(cx, ust - 92 * s)
        ..lineTo(cx + gw / 2 + 2 * s, ust)
        ..close();
    }

    kubbe(w * 0.5, 130 * s, govdeUst - 40 * s);
    kubbe(w * 0.3, 68 * s, govdeUst - 14 * s);
    kubbe(w * 0.7, 68 * s, govdeUst - 14 * s);
    minare(w * 0.13, 250 * s);
    minare(w * 0.87, 250 * s);
    c.drawPath(path, p);
  }

  // ───────── Yazı ─────────

  static ui.Paragraph _paragraf(
    String metin, {
    required double genislik,
    required double boy,
    required ui.Color renk,
    String? font,
    ui.FontWeight agirlik = ui.FontWeight.w400,
    double satir = 1.4,
    ui.TextDirection yon = ui.TextDirection.ltr,
    double harfAraligi = 0,
    ui.FontStyle stil = ui.FontStyle.normal,
  }) {
    font ??= latinFont;
    final b =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(textAlign: ui.TextAlign.center, textDirection: yon, fontFamily: font, height: satir),
          )
          ..pushStyle(
            ui.TextStyle(
              color: renk,
              fontSize: boy,
              fontFamily: font,
              fontWeight: agirlik,
              fontStyle: stil,
              letterSpacing: harfAraligi,
              height: satir,
              shadows: const [ui.Shadow(color: ui.Color(0x80000000), blurRadius: 10, offset: ui.Offset(0, 2))],
            ),
          )
          ..addText(metin);
    return b.build()..layout(ui.ParagraphConstraints(width: genislik));
  }

  /// Yüksekliği [enFazla]'yı aşmayana kadar yazı boyunu küçültür.
  static ui.Paragraph _sigdir(
    String metin, {
    required double genislik,
    required double basBoy,
    required double enKucuk,
    required double enFazla,
    required ui.Color renk,
    String? font,
    double satir = 1.4,
    ui.TextDirection yon = ui.TextDirection.ltr,
    ui.FontWeight agirlik = ui.FontWeight.w400,
  }) {
    var boy = basBoy;
    while (true) {
      final p = _paragraf(
        metin,
        genislik: genislik,
        boy: boy,
        renk: renk,
        font: font,
        satir: satir,
        yon: yon,
        agirlik: agirlik,
      );
      if (p.height <= enFazla || boy <= enKucuk) return p;
      boy -= 2;
    }
  }

  static void _yaziBlogu(
    ui.Canvas c,
    DuvarSlotu slot,
    double w,
    double h,
    double s,
    String dil,
    String vakitEtiketi,
    String marka,
  ) {
    final genislik = w * 0.8;
    final ar = _sigdir(
      slot.ayet.ar,
      genislik: genislik,
      basBoy: 66 * s,
      enKucuk: 40 * s,
      enFazla: h * 0.15,
      renk: const ui.Color(0xFFFFFFFF),
      font: 'AmiriQuran',
      satir: 1.9,
      yon: ui.TextDirection.rtl,
    );
    final mealMetni = slot.ayet.meal(dil);
    final meal = mealMetni == null
        ? null
        : _sigdir(
            mealMetni.contains('"') ? mealMetni : '“$mealMetni”',
            genislik: genislik,
            basBoy: 44 * s,
            enKucuk: 30 * s,
            enFazla: h * 0.15,
            renk: const ui.Color(0xF2FFFFFF),
            satir: 1.5,
            agirlik: ui.FontWeight.w500,
          );
    final etiket = _paragraf(
      vakitEtiketi.toUpperCase(),
      genislik: genislik,
      boy: 26 * s,
      renk: _altin,
      agirlik: ui.FontWeight.w700,
      harfAraligi: 5 * s,
    );
    final kaynak = _paragraf(
      '— ${slot.ayet.kaynak(dil)}',
      genislik: genislik,
      boy: 30 * s,
      renk: _altin,
      agirlik: ui.FontWeight.w600,
      stil: ui.FontStyle.italic,
    );
    final markaP = _paragraf(
      marka,
      genislik: genislik,
      boy: 22 * s,
      renk: const ui.Color(0x99FFFFFF),
      harfAraligi: 3 * s,
    );

    final bosluk = 34 * s;
    final susH = 30 * s;
    final icerik =
        etiket.height +
        bosluk +
        ar.height +
        bosluk +
        susH +
        bosluk +
        (meal == null ? 0 : meal.height + bosluk) +
        kaynak.height;
    final pad = 56 * s;
    final kartH = icerik + pad * 2;
    // Saatin hemen altı: bildirimler ve uygulama ikonları ekranın orta/alt kısmını kapladığı için
    // ayet üst bölgede durur (kilit ekranı saati ~%6-16, ana ekran saat widget'ı da aynı bölge).
    final ust = math.max(h * 0.06, math.min(h * 0.17, h * 0.55 - kartH));
    final kart = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(w * 0.06, ust, w * 0.88, kartH),
      ui.Radius.circular(48 * s),
    );
    c.drawRRect(kart, ui.Paint()..color = const ui.Color(0x47000000));
    c.drawRRect(
      kart,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 2 * s
        ..color = const ui.Color(0x66E2C27F),
    );

    final x = (w - genislik) / 2;
    var y = ust + pad;
    c.drawParagraph(etiket, ui.Offset(x, y));
    y += etiket.height + bosluk;
    c.drawParagraph(ar, ui.Offset(x, y));
    y += ar.height + bosluk;
    _susleme(c, ui.Offset(w / 2, y + susH / 2), s);
    y += susH + bosluk;
    if (meal != null) {
      c.drawParagraph(meal, ui.Offset(x, y));
      y += meal.height + bosluk;
    }
    c.drawParagraph(kaynak, ui.Offset(x, y));
    c.drawParagraph(markaP, ui.Offset(x, kart.bottom + 22 * s));
  }

  /// Çizgi — sekiz köşeli yıldız — çizgi.
  static void _susleme(ui.Canvas c, ui.Offset o, double s) {
    final cizgi = ui.Paint()
      ..strokeWidth = 2 * s
      ..shader = ui.Gradient.linear(
        o - ui.Offset(220 * s, 0),
        o + ui.Offset(220 * s, 0),
        const [ui.Color(0x00E2C27F), _altin, ui.Color(0x00E2C27F)],
        const [0, 0.5, 1],
      );
    c.drawLine(o - ui.Offset(220 * s, 0), o - ui.Offset(30 * s, 0), cizgi);
    c.drawLine(o + ui.Offset(30 * s, 0), o + ui.Offset(220 * s, 0), cizgi);
    final r = 15 * s;
    final yildiz = ui.Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : r * 0.5;
      final p = o + ui.Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? yildiz.moveTo(p.dx, p.dy) : yildiz.lineTo(p.dx, p.dy);
    }
    yildiz.close();
    c.drawPath(yildiz, ui.Paint()..color = _altinKoyu);
  }
}
