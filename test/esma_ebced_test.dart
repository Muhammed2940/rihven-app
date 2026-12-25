import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/ibadet/data/esma_data.dart';
import 'package:umrerehberim/features/ibadet/data/esma_detay.dart';

/// Ebced değerleri, yaygın zikir sayılarıyla karşılaştırılır.
void main() {
  test('bilinen ebced değerleri', () {
    expect(ebced('الله'), 66);
    expect(ebced('اللطيف'), 129);
    expect(ebced('الحفيظ'), 998);
    expect(ebced('الودود'), 20);
    expect(ebced('الرحمن'), 298);
    expect(ebced('مالك الملك'), 212);
    expect(ebced('ذو الجلال والإكرام'), 1100);
  });

  test('99 ismin hepsi sıfırdan büyük', () {
    for (final e in kEsmaulHusna) {
      expect(ebced(e.ar), greaterThan(0), reason: e.okunus);
    }
  });

  test('99 ismin ayrıntısı var ve hikâyeler tekrar etmiyor', () {
    final hepsi = [
      for (final d in EsmaDetayVeri.dosyalar)
        for (final j in jsonDecode(File(d).readAsStringSync()) as List) EsmaDetay.coz((j as Map).cast()),
    ];
    expect({for (final e in hepsi) e.no}, {for (var i = 1; i <= 99; i++) i});
    for (final e in hepsi) {
      expect(e.mana, isNotEmpty, reason: '${e.no}');
      expect(e.hikmet, isNotEmpty, reason: '${e.no}');
      expect(e.hikaye?.kaynak, isNotEmpty, reason: '${e.no}');
    }
    final basliklar = [for (final e in hepsi) e.hikaye!.baslik];
    expect(basliklar.toSet().length, basliklar.length);
  });
}
