import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/tercuman/data/cumle_olusturucu.dart';
import 'package:umrerehberim/features/tercuman/data/hazir_cumleler.dart';

void main() {
  final hepsi = [for (final k in kHazirCumleler) ...k.cumleler];

  test('hazır cümleler: boş alan yok, tekrar yok', () {
    expect(kHazirCumleler.length, greaterThanOrEqualTo(6));
    for (final c in hepsi) {
      expect(c.tr.trim(), isNotEmpty);
      expect(c.ar.trim(), isNotEmpty);
      expect(c.okunus.trim(), isNotEmpty);
      expect(RegExp(r'[؀-ۿ]').hasMatch(c.ar), isTrue, reason: c.tr);
    }
    expect({for (final c in hepsi) c.tr}.length, hepsi.length);
  });

  test('şartname §6 örnekleri', () {
    String ar(String tr) => hepsi.firstWhere((c) => c.tr == tr).ar;
    expect(ar('Otel nerede?'), 'أين الفندق؟');
    expect(ar('Doktora ihtiyacım var.'), 'أحتاج إلى طبيب.');
  });

  test('cümle oluşturucu: her niyetin en az bir nesnesi var, metinler dolu; §6 örnekleri', () {
    for (final n in Niyet.values) {
      final t = kCumleTablosu[n]!;
      expect(t, isNotEmpty);
      for (final c in t.values) {
        expect(c.tr.trim(), isNotEmpty);
        expect(RegExp(r'[؀-ۿ]').hasMatch(c.ar), isTrue, reason: c.tr);
        expect(c.okunus.trim(), isNotEmpty);
      }
    }
    expect(kCumleTablosu[Niyet.nerede]![Nesne.otel]!.ar, 'أين الفندق؟');
    expect(kCumleTablosu[Niyet.ihtiyac]![Nesne.doktor]!.ar, 'أحتاج إلى طبيب.');
    // Anlamsız kombinasyon tabloda yok: "Harem ne kadar?"
    expect(kCumleTablosu[Niyet.fiyat]!.containsKey(Nesne.harem), isFalse);
  });
}
