import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/kutuphane/data/kutuphane_veri.dart';

Map<String, dynamic> _oku(String dosya) =>
    jsonDecode(File('assets/kutuphane/$dosya').readAsStringSync()) as Map<String, dynamic>;

final _arapHarf = RegExp(r'[\u0621-\u064A]');

void main() {
  final kitaplar = KutuphaneVeri.kitaplariCoz(_oku('kitaplar.json'));

  test('kitap listesi okunur, kimlikler tekil, tanıtım dolu', () {
    expect(kitaplar.map((k) => k.id), ['nevevi_kirk_hadis', 'riyazus_salihin', 'semail']);
    for (final k in kitaplar) {
      expect(k.ad.isNotEmpty && k.arapcaAd.isNotEmpty && k.muellif.isNotEmpty, isTrue, reason: k.id);
      expect(k.tanitim.isNotEmpty && k.kaynakNotu.isNotEmpty, isTrue, reason: k.id);
      expect(['petrol', 'bordo', 'zumrut'], contains(k.renk), reason: k.id);
      expect(File('assets/kutuphane/${k.dosya}').existsSync(), isTrue, reason: k.dosya);
    }
  });

  test('her kitap okunur; her hadiste Arapça, Türkçe ve kaynak dolu', () {
    for (final k in kitaplar) {
      final icerik = KitapIcerik.coz(_oku(k.dosya));
      expect(icerik.id, k.id);
      expect(icerik.bablar, isNotEmpty, reason: k.id);
      for (final b in icerik.bablar) {
        expect(b.ad, isNotEmpty, reason: '${k.id} bab');
        expect(b.hadisler, isNotEmpty, reason: '${k.id} ${b.ad}');
        for (final a in b.ayetler) {
          expect(a.ar, matches(_arapHarf), reason: a.yer);
          expect(a.tr, isNotEmpty, reason: a.yer);
        }
        for (final h in b.hadisler) {
          final ad = '${k.id} ${b.ad} ${h.no}';
          expect(h.ar, matches(_arapHarf), reason: ad);
          expect(h.ar.contains(RegExp('[a-zA-Z"]')), isFalse, reason: '$ad: Arapçada Latin harf/tırnak');
          expect(h.tr.trim(), isNotEmpty, reason: ad);
          expect(h.kaynak.trim(), isNotEmpty, reason: ad);
          expect(h.ravi.trim(), isNotEmpty, reason: ad);
        }
      }
    }
  });

  test('Kırk Hadis: 42 hadis, 1..42 sırayla, başlıklı', () {
    final icerik = KitapIcerik.coz(_oku('nevevi_kirk_hadis.json'));
    final hs = icerik.hadisler;
    expect(hs.length, 42);
    expect(hs.map((h) => h.no), List.generate(42, (i) => i + 1));
    for (final h in hs) {
      expect(h.baslik, isNotEmpty, reason: '${h.no}');
    }
  });

  test('numaralı kitaplarda bab ve hadis numaraları artan ve tekil', () {
    for (final k in kitaplar.where((k) => k.numarali)) {
      final icerik = KitapIcerik.coz(_oku(k.dosya));
      final babNo = [for (final b in icerik.bablar) b.no].whereType<int>().toList();
      if (icerik.bablar.length > 1) {
        expect(babNo.length, icerik.bablar.length, reason: '${k.id}: bab numarası eksik');
      }
      for (var i = 1; i < babNo.length; i++) {
        expect(babNo[i], greaterThan(babNo[i - 1]), reason: '${k.id} bab ${babNo[i]}');
      }
      final no = [for (final h in icerik.hadisler) h.no];
      expect(no.every((n) => n != null), isTrue, reason: '${k.id}: hadis numarası eksik');
      for (var i = 1; i < no.length; i++) {
        expect(no[i]!, greaterThan(no[i - 1]!), reason: '${k.id} hadis ${no[i]}');
      }
    }
  });

  test('Riyâzü\'s-Sâlihîn: her babda en az 4 hadis ve bir ayet', () {
    final icerik = KitapIcerik.coz(_oku('riyazus_salihin.json'));
    expect(icerik.bablar.length, greaterThanOrEqualTo(6));
    for (final b in icerik.bablar) {
      expect(b.hadisler.length, greaterThanOrEqualTo(4), reason: b.ad);
      expect(b.ayetler, isNotEmpty, reason: b.ad);
    }
  });
}
