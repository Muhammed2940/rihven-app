import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/ayet_duvar/data/vakit_ayetleri.dart';
import 'package:umrerehberim/features/ayet_duvar/models/vakit_ayeti.dart';
import 'package:umrerehberim/features/ayet_duvar/services/duvar_cizici.dart';

/// Her vakit için ayet listesi dolu mu ve çizim PNG üretiyor mu.
/// AYET_DUVAR_CIKTI ortam değişkeni verilirse PNG'ler o klasöre yazılır (gözle kontrol için).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('her vakitte ayet var, mealler boş değil', () {
    for (final v in AyetVakti.values) {
      final l = kVakitAyetleri[v]!;
      expect(l.length, greaterThanOrEqualTo(8), reason: v.name);
      for (final a in l) {
        expect(a.ar.trim(), isNotEmpty);
        expect(a.tr.trim(), isNotEmpty);
        expect(a.tr.contains('&quot;'), isFalse);
      }
    }
  });

  testWidgets('duvar kâğıdı çizimi', (t) async {
    await t.runAsync(() async {
      final arabi = FontLoader('AmiriQuran')..addFont(rootBundle.load('assets/fonts/amiri_quran/AmiriQuran.ttf'));
      await arabi.load();
      final cikti = Platform.environment['AYET_DUVAR_CIKTI'];
      final latin = File('C:/Windows/Fonts/segoeui.ttf');
      if (latin.existsSync()) {
        final f = FontLoader('TestSans')..addFont(Future.value(ByteData.sublistView(latin.readAsBytesSync())));
        await f.load();
        DuvarCizici.latinFont = 'TestSans';
      }
      const etiket = {
        AyetVakti.imsak: 'Sabah vakti',
        AyetVakti.ogle: 'Öğle vakti',
        AyetVakti.ikindi: 'İkindi vakti',
        AyetVakti.aksam: 'Akşam vakti',
        AyetVakti.yatsi: 'Yatsı vakti',
      };
      for (final v in AyetVakti.values) {
        // En uzun mealli ayet: yerleşim sınırını zorlar.
        final l = [...kVakitAyetleri[v]!]..sort((a, b) => b.tr.length.compareTo(a.tr.length));
        for (final (i, ayet) in [l.first, l.last].indexed) {
          final foto = (v == AyetVakti.ogle && i == 1) ? 'assets/images/gezi/mescid_i_haram.webp' : null;
          final slot = DuvarSlotu(zaman: DateTime(2026, 12, 24), vakit: v, ayet: ayet, fotograf: foto);
          final png = await DuvarCizici.ciz(
            slot: slot,
            boyut: const ui.Size(1080, 2400),
            dil: 'tr',
            vakitEtiketi: etiket[v]!,
            marka: 'RIHVEN · VAKİT AYETLERİ',
          );
          expect(png.length, greaterThan(10000));
          if (cikti != null) File('$cikti/${v.name}_$i.png').writeAsBytesSync(png);
        }
      }
    });
  });
}
