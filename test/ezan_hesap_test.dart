import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/core/utils/ezan_hesap.dart';

/// Referans: Aladhan API, method=4 (Ümmü'l-Kurâ), 2026'nın her günü (test/fixtures/ummulkura_2026.json).
void main() {
  final ref = (jsonDecode(File('test/fixtures/ummulkura_2026.json').readAsStringSync()) as Map)
      .cast<String, dynamic>();
  int dk(String s) => int.parse(s.substring(0, 2)) * 60 + int.parse(s.substring(3, 5));

  for (final sehir in EzanSehri.values) {
    test('${sehir.name}: 2026 boyunca referansla en çok 2 dk fark, %90+ birebir', () {
      final gunler = (ref[sehir.name] as Map).cast<String, dynamic>();
      var enBuyuk = 0, tamEsit = 0, toplam = 0;
      final hatalar = <String>[];
      gunler.forEach((tarih, liste) {
        final beklenen = (liste as List).cast<String>();
        final p = tarih.split('-').map(int.parse).toList();
        final h = EzanHesap.hesapla(sehir, DateTime(p[0], p[1], p[2])).liste;
        for (var i = 0; i < 6; i++) {
          final f = (dk(h[i]) - dk(beklenen[i])).abs();
          toplam++;
          if (f == 0) tamEsit++;
          if (f > enBuyuk) enBuyuk = f;
          if (f > 2 && hatalar.length < 10) hatalar.add('$tarih #$i ${h[i]} ≠ ${beklenen[i]}');
        }
      });
      // ignore: avoid_print
      print('${sehir.name}: $tamEsit/$toplam vakit birebir, en büyük fark $enBuyuk dk');
      expect(hatalar, isEmpty);
      expect(tamEsit / toplam, greaterThan(0.9));
    });
  }

  test('Suudi tarihi: Türkiye gece yarısını geçmeden Suudi günü değişmez (ikisi de UTC+3)', () {
    expect(EzanHesap.suudiBugun(DateTime.utc(2026, 12, 11, 20, 59)), DateTime(2026, 12, 11));
    expect(EzanHesap.suudiBugun(DateTime.utc(2026, 12, 11, 21, 0)), DateTime(2026, 12, 12));
  });
}
