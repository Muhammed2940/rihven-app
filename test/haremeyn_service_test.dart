// thegatetoharamain.com ayrıştırıcısı: 11 Aralık 2026'da indirilen gerçek API yanıtlarıyla.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/cuma/models/cuma_bilgisi.dart';
import 'package:umrerehberim/features/cuma/models/haremeyn_program.dart';
import 'package:umrerehberim/features/cuma/services/haremeyn_service.dart';

void main() {
  final sayfa = jsonDecode(File('test/fixtures/haremeyn_sayfa.json').readAsStringSync()) as Map<String, dynamic>;
  final yazilar = (jsonDecode(File('test/fixtures/haremeyn_hutbeler.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  final html = (sayfa['content'] as Map)['rendered'] as String;

  test('iki tablo şehre göre ayrılır, beş vakit + yedek', () {
    final t = HaremeynService.parseTablolar(html);
    final mekke = t[CumaSehir.mekke]!;
    final medine = t[CumaSehir.medine]!;
    expect(mekke.map((v) => v.vakit), Vakit.values);
    expect(medine.map((v) => v.vakit), Vakit.values);
    expect(mekke[3].imam, 'Sheikh Abdulrahman bin Abdulaziz al-Sudais');
    expect(mekke[3].yedek, 'Sheikh Badr bin Muhammad al-Turki');
    expect(medine[3].imam, 'Sheikh Ali bin Abdulrahman al-Hudhaifi');
    expect(medine[0].imam, 'Sheikh Muhammad bin Ahmad Barhaji');
  });

  test('program haftası metinden okunur', () {
    final h = HaremeynService.parseHafta(html.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll(RegExp(r'\s+'), ' '));
    expect(h, isNotNull);
    expect(h!.$1, DateTime(2026, 12, 6));
    expect(h.$2, DateTime(2026, 12, 12));
  });

  test('hutbe yazıları: şehir, tarih ve hatip', () {
    final hutbeler = [for (final y in yazilar) HaremeynService.parseHutbe(y)].whereType<CumaHutbesi>().toList();
    expect(hutbeler.length, yazilar.length);
    final ilk = hutbeler.first;
    expect(ilk.sehir, CumaSehir.medine);
    expect(ilk.tarih, DateTime(2026, 12, 4));
    expect(ilk.hatip, 'Sheikh Dr. Khalid Al-Muhanna');
    expect(ilk.ozet, isNot(contains('Read the full summary')));
    final mekke = hutbeler[1];
    expect(mekke.sehir, CumaSehir.mekke);
    expect(mekke.hatip, 'Sheikh Prof. Dr. Abdul Rahman Al-Sudais');
    // Özeti kesik yazıda hatip içerikten bulunur.
    expect(hutbeler[3].hatip, 'Sheikh Dr. Faisal bin Jamil Ghazzawi');
    final bulunan = hutbeler.where((h) => h.hatip.isNotEmpty).length;
    expect(bulunan, greaterThanOrEqualTo(hutbeler.length - 1));
  });

  test('hutbe metni okunacak bloklara ayrılır; tanıtım ve SSS atılır', () {
    final b = HaremeynService.parseHutbe(yazilar[1])!.bloklar;
    expect(b.length, greaterThan(20));
    expect(b.first.tur, 'p');
    expect(b.any((x) => x.tur == 'h' && x.metin == 'What are Maqasid al-Shariah?'), isTrue);
    expect(b.any((x) => x.tur == 'li'), isTrue);
    expect(b.any((x) => x.metin.toLowerCase().startsWith('frequently asked')), isFalse);
    expect(b.any((x) => x.metin.contains('The Gate to Haramain can help')), isFalse);
    expect(b.any((x) => x.metin.toLowerCase().startsWith('also read')), isFalse);
  });

  test('önbellek JSON gidiş-dönüş', () {
    final t = HaremeynService.parseTablolar(html);
    final p = HaremeynProgram(
      mekke: t[CumaSehir.mekke]!,
      medine: t[CumaSehir.medine]!,
      hutbeler: [HaremeynService.parseHutbe(yazilar.first)!],
      baslangic: DateTime(2026, 12, 6),
      bitis: DateTime(2026, 12, 12),
      cekildi: DateTime(2026, 12, 11, 12),
    );
    final geri = HaremeynProgram.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(geri.mekke.length, 5);
    expect(geri.sonHutbe(CumaSehir.medine)!.hatip, 'Sheikh Dr. Khalid Al-Muhanna');
    expect(geri.sonHutbe(CumaSehir.mekke), isNull);
    expect(geri.sonHutbe(CumaSehir.medine)!.bloklar.length, p.hutbeler.first.bloklar.length);
    expect(geri.bitis, DateTime(2026, 12, 12));
  });

  test('buCuma: Suudi saatine göre bu haftanın Cuma günü', () {
    expect(buCuma(DateTime.utc(2026, 12, 11, 10)), DateTime(2026, 12, 11)); // Cuma
    expect(buCuma(DateTime.utc(2026, 12, 12, 10)), DateTime(2026, 12, 18)); // Cumartesi → gelecek Cuma
    expect(buCuma(DateTime.utc(2026, 12, 10, 22)), DateTime(2026, 12, 11)); // Perşembe 22:00 UTC = Cuma 01:00 Riyad
  });
}
