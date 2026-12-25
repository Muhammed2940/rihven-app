import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/soz_kartlari/data/kart_arka_planlari.dart';

/// 100 manzarayı tek bir sayfaya çizer (görsel kontrol: build/manzaralar.png) ve
/// hiçbir çizimin hata vermediğini doğrular.
void main() {
  test('100 manzara çizilir', () async {
    final m = manzaraArkaPlanlari();
    expect(m.length, 100);
    expect(renkArkaPlanlari().length, 100);
    const w = 90.0, h = 112.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var i = 0; i < m.length; i++) {
      c.save();
      c.translate((i % 10) * w, (i ~/ 10) * h);
      c.clipRect(const Rect.fromLTWH(0, 0, w - 2, h - 2));
      ManzaraPainter(m[i].manzara!).paint(c, const Size(w - 2, h - 2));
      c.restore();
    }
    final img = await rec.endRecording().toImage((w * 10).toInt(), (h * 10).toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('build').createSync(recursive: true);
    File('build/manzaralar.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
