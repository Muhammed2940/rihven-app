import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/hac/data/hac_takvimi.dart';

void main() {
  test('Aralık 2026: 1448 haccı, Arefe Mayıs 2027', () {
    final t = HacTakvimi.hesapla(bugun: DateTime(2026, 12, 28));
    expect(t.hicriYil, 1448);
    expect(t.arefe.year, 2027);
    expect(t.arefe.month, 5);
    expect(t.bayram.difference(t.arefe).inDays, 1);
    expect(t.anaSayfadaGoster, isTrue);
    expect(t.mevsimde, isFalse);
    expect(t.bugunkuAsama, isNull);
    // ignore: avoid_print
    print('Arefe 1448: ${t.arefe}');
  });

  test('13 Zilhicce geçince sonraki yıla geçer', () {
    final t = HacTakvimi.hesapla(bugun: DateTime(2026, 12, 28));
    final sonra = HacTakvimi.hesapla(bugun: t.sonGun.add(const Duration(days: 1)));
    expect(sonra.hicriYil, 1449);
  });

  test('Arefe günü aşama arefe, bayram günü bayram', () {
    final t = HacTakvimi.hesapla(bugun: DateTime(2026, 12, 28));
    expect(HacTakvimi.hesapla(bugun: t.arefe).bugunkuAsama, HacAsama.arefe);
    expect(HacTakvimi.hesapla(bugun: t.bayram).bugunkuAsama, HacAsama.bayram);
    expect(HacTakvimi.hesapla(bugun: t.zilhicce(12)).bugunkuAsama, HacAsama.tesrik);
    expect(HacTakvimi.hesapla(bugun: t.arefe).mevsimde, isTrue);
  });
}
