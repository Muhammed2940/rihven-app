import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/info_screen/data/gezi_gorselleri.dart';
import 'package:umrerehberim/features/siyer/models/siyer_durak.dart';

void main() {
  test('siyer verisi tutarlı: dönemler, ayetler, görseller', () {
    final ana = jsonDecode(File('assets/siyer/siyer_tr.json').readAsStringSync()) as Map<String, dynamic>;
    final ayetler = jsonDecode(File('assets/siyer/siyer_ayetler.json').readAsStringSync()) as Map<String, dynamic>;
    final v = SiyerVeri.coz(ana, ayetler);
    expect(v.duraklar.length, 31);
    final donemIdleri = v.donemler.map((d) => d.id).toSet();
    final idler = <String>{};
    for (final d in v.duraklar) {
      expect(idler.add(d.id), isTrue, reason: 'tekrarlı id ${d.id}');
      expect(donemIdleri, contains(d.donem));
      expect(d.anlatim, isNotEmpty);
      if (d.gorsel.isNotEmpty) expect(geziGorselAsset(d.gorsel), isNotNull, reason: d.gorsel);
      if (ana['duraklar'].firstWhere((x) => x['id'] == d.id)['ayet'] != '') {
        expect(d.ayet, isNotNull, reason: 'ayet metni yok: ${d.id}');
      }
    }
  });
}
