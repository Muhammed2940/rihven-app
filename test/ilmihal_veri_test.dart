import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/ilmihal/data/ilmihal_veri.dart';

void main() {
  test('namaz rehberi okunur, blok türleri bilinir', () {
    final k = IlmihalKitap.coz(jsonDecode(File('assets/ilmihal/namaz_tr.json').readAsStringSync()));
    expect(k.konular.length, greaterThanOrEqualTo(10));
    const turler = {'p', 'baslik', 'adim', 'liste', 'not', 'safii', 'tablo', 'dua'};
    for (final konu in k.konular) {
      expect(konu.bloklar, isNotEmpty, reason: konu.id);
      for (final b in konu.bloklar) {
        expect(turler, contains(b.tur), reason: '${konu.id}: ${b.tur}');
        if (b.tur == 'dua') expect(b.ar.isNotEmpty && b.okunus.isNotEmpty && b.anlam.isNotEmpty, isTrue);
        if (b.tur == 'tablo') {
          for (final r in b.satirlar) {
            expect(r.length, b.basliklar.length);
          }
        }
      }
    }
  });

  test('dört mezhep: her maddede dört görüş dolu', () {
    final v = MezhepVeri.coz(jsonDecode(File('assets/ilmihal/mezhepler_tr.json').readAsStringSync()));
    expect(v.mezhepler.map((m) => m.id), ['h', 'm', 's', 'hb']);
    for (final k in v.konular) {
      for (final md in k.maddeler) {
        for (final m in v.mezhepler) {
          expect(md.gorusler[m.id], isNotEmpty, reason: '${k.id} / ${md.soru} / ${m.id}');
        }
      }
    }
  });
}
