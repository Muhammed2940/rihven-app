import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:umrerehberim/features/ibadet/data/arapca_arama.dart';
import 'package:umrerehberim/features/ibadet/data/esma_data.dart';
import 'package:umrerehberim/features/ibadet/data/hicri_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Esmaül Hüsna', () {
    test('99 isim, sıra 1..99, tekrar yok', () {
      expect(kEsmaulHusna.length, 99);
      expect([for (final e in kEsmaulHusna) e.no], List.generate(99, (i) => i + 1));
      expect({for (final e in kEsmaulHusna) e.ar}.length, 99);
      expect({for (final e in kEsmaulHusna) e.okunus}.length, 99);
      expect(kEsmaulHusna.first.okunus, 'Allah');
      expect(kEsmaulHusna.last.okunus, 'es-Sabûr');
      for (final e in kEsmaulHusna) {
        expect(e.anlam.tr.trim(), isNotEmpty, reason: '${e.no}');
        expect(e.anlam.en, isNotNull, reason: '${e.no}');
      }
    });

    test('okunuş araması sadeleştirilir', () {
      expect(latinNormal("el-Mü'min"), 'elmumin');
      expect(latinNormal('er-Rahmân'), 'errahman');
    });
  });

  group('Arapça normalizasyon', () {
    test('hareke, elif çeşitleri ve üst elif', () {
      expect(arapcaNormal('ٱلرَّحْمَـٰنِ'), 'الرحمن');
      expect(arapcaNormal('ٱلْعَـٰلَمِينَ', ustElifiYaz: true), 'العالمين');
      expect(arapcaNormal('ذَٰلِكَ'), 'ذلك');
      expect(arapcaNormal('إِيَّاكَ'), 'اياك');
      expect(arapcaNormal('رَحْمَةً'), 'رحمه');
    });
  });

  group('Ayet arama (gerçek Tanzil metni)', () {
    test('Fatiha ve bilinen ayetler bulunur', () async {
      final (r1, _) = await AyetArama.instance.ara('الحمد لله رب العالمين');
      expect(r1.any((s) => s.sure == 1 && s.ayet == 2), isTrue);

      final (r2, _) = await AyetArama.instance.ara('قل هو الله احد');
      expect(r2.map((s) => '${s.sure}:${s.ayet}'), contains('112:1'));

      final (r3, toplam) = await AyetArama.instance.ara('الرحمن');
      expect(toplam, greaterThan(40));
      // Orijinal (harekeli) metin döner; normalize edilmiş hâli yalnız aramada kullanılır.
      expect(arapcaNormal(r3.first.metin), contains('الرحمن'));
      expect(r3.first.metin, isNot(arapcaNormal(r3.first.metin)));

      final (bos, _) = await AyetArama.instance.ara('ا');
      expect(bos, isEmpty);
    });
  });

  group('Dinleyerek ayet bulma', () {
    test('konuşma tanıma metni (harekesiz) doğru ayeti üstte bulur', () async {
      // Ayetel Kürsi'nin başı, konuşma tanıma çıktısı gibi harekesiz.
      final l = await AyetArama.instance.dinlemeEslestir('الله لا اله الا هو الحي القيوم لا تاخذه سنه ولا نوم');
      expect(l, isNotEmpty);
      expect('${l.first.sonuc.sure}:${l.first.sonuc.ayet}', '2:255');
      expect(l.first.kapsama, greaterThanOrEqualTo(0.8));

      // İki ayete yayılan okuyuş (İhlas 1–2).
      final l2 = await AyetArama.instance.dinlemeEslestir('قل هو الله احد الله الصمد');
      expect(l2.map((o) => '${o.sonuc.sure}:${o.sonuc.ayet}'), contains('112:1'));

      // Çok kısa ya da alakasız metin: aday yok.
      expect(await AyetArama.instance.dinlemeEslestir('مرحبا'), isEmpty);
      expect(await AyetArama.instance.dinlemeEslestir('السلام عليكم كيف حالك اليوم يا صديقي'), isEmpty);
    });
  });

  group('Hicri takvim (Ümmü\'l-Kurâ)', () {
    test('11 Aralık 2026 = 2 Recep 1448', () {
      final h = HijriCalendar.fromDate(DateTime(2026, 12, 11));
      expect((h.hYear, h.hMonth, h.hDay), (1448, 7, 2));
    });

    test('yaklaşan dini günler sıralı ve gelecekte', () {
      final bugun = DateTime(2026, 12, 11);
      final l = yaklasanDiniGunler(bugun: bugun, adet: 6);
      expect(l.length, 6);
      expect(l.first.$1.ad.tr, 'Miraç Kandili'); // 27 Recep 1448
      for (var i = 1; i < l.length; i++) {
        expect(l[i].$2.isBefore(l[i - 1].$2), isFalse);
      }
      expect(l.every((g) => !g.$2.isBefore(bugun)), isTrue);
      expect(l.map((g) => g.$1.ad.tr), contains('Ramazan Başlangıcı'));
    });
  });
}
