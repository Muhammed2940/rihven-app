import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/sahabe/data/sahabe_veri.dart';

SahabeVeri _oku() => SahabeVeri.coz([
  for (final p in SahabeVeri.parcalar)
    jsonDecode(File('assets/sahabe/${p}_tr.json').readAsStringSync()) as Map<String, dynamic>,
]);

void main() {
  final v = _oku();

  test('her bölümde beklenen en az sayıda sahabe var', () {
    expect(v.bolum('hulefa').map((s) => s.id), ['ebubekir', 'omer', 'osman', 'ali']);
    expect(v.bolum('erkek').length, greaterThanOrEqualTo(12));
    expect(v.bolum('kadin').length, greaterThanOrEqualTo(10));
    expect(v.bolum('hadis').length, greaterThanOrEqualTo(7));
  });

  test('id\'ler tekil, bölüm bağlantıları geçerli', () {
    final idler = v.sahabeler.map((s) => s.id).toList();
    expect(idler.toSet().length, idler.length);
    for (final s in v.sahabeler) {
      expect(s.bolumler, isNotEmpty, reason: s.id);
      for (final b in s.bolumler) {
        expect(SahabeVeri.bolumIdleri, contains(b), reason: '${s.id}: $b');
      }
    }
    // Hz. Âişe tek kayıt, iki bölümde.
    final aise = v.bul('aise')!;
    expect(aise.bolumler, containsAll(['kadin', 'hadis']));
    expect(v.bolum('hadis'), contains(aise));
  });

  test('her kaydın içeriği ve kaynağı dolu', () {
    const turler = {'p', 'baslik', 'liste', 'not'};
    for (final s in v.sahabeler) {
      expect(s.ad, isNotEmpty, reason: s.id);
      expect(s.kisa, isNotEmpty, reason: s.id);
      expect(s.hayat, isNotEmpty, reason: s.id);
      expect(s.dikkat, isNotEmpty, reason: s.id);
      expect(s.anilar, isNotEmpty, reason: s.id);
      expect(s.kaynaklar, isNotEmpty, reason: s.id);
      for (final k in s.kaynaklar) {
        expect(k.trim(), isNotEmpty, reason: s.id);
      }
      for (final b in s.hayat) {
        expect(turler, contains(b.tur), reason: '${s.id}: ${b.tur}');
      }
      for (final a in s.anilar) {
        expect(a.baslik.isNotEmpty && a.metin.isNotEmpty && a.kaynak.isNotEmpty, isTrue, reason: s.id);
      }
      for (final h in s.hadisler) {
        expect(h.metin.isNotEmpty && h.kaynak.isNotEmpty, isTrue, reason: s.id);
      }
    }
  });

  test('hadis bölümü: rivayet sayısı var ve çoktan aza sıralı', () {
    final l = v.bolum('hadis');
    for (final s in l) {
      expect(s.rivayet, isNotNull, reason: s.id);
      expect(s.hadisler, isNotEmpty, reason: s.id);
    }
    expect(l.first.id, 'ebuhureyre');
    for (var i = 1; i < l.length; i++) {
      expect(l[i - 1].rivayet!, greaterThanOrEqualTo(l[i].rivayet!));
    }
  });

  test('arama Türkçe ve uzatma işaretlerinden bağımsız', () {
    expect(v.ara('bilal').map((s) => s.id), contains('bilal'));
    expect(v.ara('EBU EYYUB').map((s) => s.id), contains('ebueyyub'));
    expect(v.ara('ümmü').length, greaterThanOrEqualTo(3));
    expect(v.ara('   '), isEmpty);
    expect(v.kaynak, isNotEmpty);
  });
}
