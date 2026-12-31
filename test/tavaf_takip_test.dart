import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/tavaf_takip/data/takip_dualari.dart';
import 'package:umrerehberim/features/tavaf_takip/data/takip_konumlari.dart';
import 'package:umrerehberim/features/tavaf_takip/services/konum_kaynagi.dart';
import 'package:umrerehberim/features/tavaf_takip/services/takip_mantigi.dart';
import 'package:umrerehberim/features/tavaf_takip/services/tavaf_takip_kontrolcu.dart';
import 'package:umrerehberim/features/tavaf_takip/widgets/konum_dua_karti.dart';
import 'package:umrerehberim/features/tavaf_takip/widgets/takip_gorunumu_3b.dart';

double haversine(GeoNokta a, GeoNokta b) {
  const r = 6371008.8;
  final f1 = a.lat * math.pi / 180, f2 = b.lat * math.pi / 180;
  final df = (b.lat - a.lat) * math.pi / 180, dl = (b.lon - a.lon) * math.pi / 180;
  final h = math.pow(math.sin(df / 2), 2) + math.cos(f1) * math.cos(f2) * math.pow(math.sin(dl / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

void main() {
  final tg = TavafGeometri.varsayilan;
  final sg = SayGeometri.varsayilan;
  final t0 = DateTime(2026, 11, 6, 10);
  DateTime zt(double s) => t0.add(Duration(milliseconds: (s * 1000).round()));

  group('Yerel çerçeve ve açılar', () {
    test('Safa–Merve mesafesi ~375 m ve haversine ile uyumlu', () {
      final h = haversine(HaremKonumlari.safa, HaremKonumlari.merve);
      final y = sg.uzunluk;
      expect(y, closeTo(375, 5));
      // Haversine küre varsayar; çerçeve elipsoit katsayıları kullanır (~%0,4 fark beklenir).
      expect(y, closeTo(h, h * 0.006));
    });

    test('geo ↔ yerel dönüşümü tutarlı', () {
      final p = haremCercevesi.yerel(HaremKonumlari.makamIbrahim);
      final g = haremCercevesi.geo(p);
      expect(g.lat, closeTo(HaremKonumlari.makamIbrahim.lat, 1e-9));
      expect(g.lon, closeTo(HaremKonumlari.makamIbrahim.lon, 1e-9));
    });

    test('açı farkı sarmayı doğru yapar', () {
      expect(aciFarki(5, 355), closeTo(10, 1e-9));
      expect(aciFarki(355, 5), closeTo(-10, 1e-9));
      expect(aci360(-30), closeTo(330, 1e-9));
      expect(pusulaYonu(90), closeTo(0, 1e-9)); // kuzey
      expect(pusulaYonu(0), closeTo(90, 1e-9)); // doğu
    });

    test('Kâbe köşeleri tavaf sırasıyla dizilir', () {
      expect(tg.kapiPhi, inInclusiveRange(5, 30));
      expect(tg.kapiPhi < tg.irakiPhi, isTrue);
      expect(tg.irakiPhi < tg.samiPhi, isTrue);
      expect(tg.samiPhi < tg.yemaniPhi, isTrue);
      // Köşeler yaklaşık 90° aralıklı
      expect(tg.irakiPhi, closeTo(90, 15));
      expect(tg.samiPhi, closeTo(180, 15));
      expect(tg.yemaniPhi, closeTo(270, 15));
    });
  });

  group('Tavaf bölgeleri', () {
    test('açıya göre bölge', () {
      expect(tg.bolge(tg.noktaPhi(0, 18)), TavafBolge.hacerulEsved);
      expect(tg.bolge(tg.noktaPhi(358, 18)), TavafBolge.hacerulEsved);
      expect(tg.bolge(tg.noktaPhi(15, 9)), TavafBolge.multezem);
      expect(tg.bolge(tg.noktaPhi((tg.irakiPhi + tg.samiPhi) / 2, 20)), TavafBolge.hicrIsmail);
      expect(tg.bolge(tg.noktaPhi(tg.yemaniPhi, 18)), TavafBolge.ruknYemani);
      expect(tg.bolge(tg.noktaPhi(tg.yemaniPhi + 30, 18)), TavafBolge.rabbena);
      expect(tg.bolge(tg.noktaPhi(60, 25)), TavafBolge.diger);
    });

    test('Makam-ı İbrahim: yakınken ve tavaf bitince', () {
      expect(tg.bolge(tg.makam + const Vec2(0.5, 0.5)), TavafBolge.makam);
      final yakin = tg.makam + (tg.makam - tg.merkez).birim * 10;
      expect(tg.bolge(yakin), isNot(TavafBolge.makam));
      expect(tg.bolge(yakin, tavafBitti: true), TavafBolge.makam);
    });
  });

  group('Tavaf sayacı', () {
    /// φ değerlerini sırayla verir, olayları döndürür.
    List<SayimOlayi> yuru(TavafSayaci s, Iterable<double> philer, {double r = 18, double dogruluk = 5}) {
      var t = 0.0;
      return [
        for (final f in philer) s.isle(tg.noktaPhi(f, r), dogruluk, zt(t += 2)),
      ];
    }

    Iterable<double> aralik(double bas, double son, double adim) sync* {
      for (var f = bas; adim > 0 ? f <= son : f >= son; f += adim) {
        yield f;
      }
    }

    test('7 tam tur → 7 şavt, sonra durur', () {
      final s = TavafSayaci();
      final olaylar = yuru(s, aralik(-20, 7 * 360 + 90, 5));
      expect(s.savt, 7);
      expect(s.bitti, isTrue);
      expect(olaylar.whereType<Basladi>().length, 1);
      expect(olaylar.whereType<SavtTamam>().map((e) => e.savt).toList(), [1, 2, 3, 4, 5, 6, 7]);
      // Fazladan tur sayılmaz
      yuru(s, aralik(7 * 360 + 90, 8 * 360 + 60, 5));
      expect(s.savt, 7);
    });

    test('hiza çevresindeki titreme çift sayım yapmaz (histerezis)', () {
      final s = TavafSayaci();
      final titreme = [for (var i = 0; i < 60; i++) (i.isEven ? -5.0 : 7.0)];
      yuru(s, [-10, ...titreme]);
      expect(s.basladi, isTrue);
      expect(s.savt, 0);
      // Bir tur tamamlanıp hizada titrerse yine yalnız 1
      yuru(s, [...aralik(10, 360, 6), ...[for (var i = 0; i < 40; i++) (i.isEven ? 355.0 : 368.0 - 360)]]);
      expect(s.savt, 1);
    });

    test('zayıf doğruluk reddedilir', () {
      final s = TavafSayaci(maxDogruluk: 20);
      final o = s.isle(tg.noktaPhi(0, 18), 35, t0);
      expect(o, isA<Reddedildi>());
      expect((o as Reddedildi).neden, Red.dogruluk);
      expect(s.basladi, isFalse);
    });

    test('Kâbe içi / çok uzak okumalar reddedilir', () {
      final s = TavafSayaci();
      expect(s.isle(tg.merkez, 5, t0), isA<Reddedildi>());
      expect(s.isle(tg.noktaPhi(0, 400), 5, t0), isA<Reddedildi>());
    });

    test('tur ortasında başlayan: önce çizgiye varmalı, yarım tur sayılmaz', () {
      final s = TavafSayaci();
      yuru(s, aralik(120, 360, 6));
      expect(s.basladi, isTrue);
      expect(s.savt, 0);
      yuru(s, aralik(366, 732, 6));
      expect(s.savt, 1);
    });

    test('geri yürümek şavtı azaltmaz, ileri dönünce tekrar saymaz', () {
      final s = TavafSayaci();
      yuru(s, aralik(-10, 380, 5));
      expect(s.savt, 1);
      yuru(s, aralik(380, 330, -5));
      expect(s.savt, 1);
      yuru(s, aralik(330, 400, 5));
      expect(s.savt, 1);
    });

    test('ani sıçrama atlanır', () {
      final s = TavafSayaci();
      s.isle(tg.noktaPhi(0, 18), 5, zt(0));
      final o = s.isle(tg.noktaPhi(150, 18), 5, zt(1));
      expect(o, isA<Reddedildi>());
    });

    test('elle düzeltme sonraki sayımı hizalar', () {
      final s = TavafSayaci();
      yuru(s, aralik(-10, 200, 5)); // 1. şavtın ortası
      s.elleAyarla(3);
      expect(s.savt, 3);
      yuru(s, aralik(205, 380, 5));
      expect(s.savt, 4);
      s.elleAyarla(0);
      expect(s.savt, 0);
    });
  });

  group('Sa\'y', () {
    test('bölgeler: uçlar, yeşil ışıklar, yol, dışarısı', () {
      expect(sg.bolgeT(5), SayBolge.safa);
      expect(sg.bolgeT(sg.uzunluk - 5), SayBolge.merve);
      expect(sg.bolgeT((sg.yesilBas + sg.yesilSon) / 2), SayBolge.yesil);
      expect(sg.bolgeT(80), SayBolge.yol);
      expect(sg.bolge(sg.nokta(100, 200)), SayBolge.disarida);
    });

    test('izdüşüm: eksen boyunca mesafe ve yanal sapma', () {
      final (t, y) = sg.izdusum(sg.nokta(120, 6));
      expect(t, closeTo(120, 1e-6));
      expect(y, closeTo(6, 1e-6));
    });

    test('Safa→Merve 1, Merve→Safa 2 … 7. şavt Merve\'de', () {
      final s = SaySayaci();
      var zaman = 0.0;
      void git(double a, double b) {
        final n = math.max(1, ((b - a).abs() / 2).ceil());
        for (var i = 0; i <= n; i++) {
          s.isle(sg.nokta(a + (b - a) * i / n, 2), 5, zt(zaman += 1.6));
        }
      }

      git(3, 3);
      expect(s.sonUc, SayUcu.safa);
      expect(s.savt, 0);
      final L = sg.uzunluk;
      git(3, L - 3);
      expect(s.savt, 1);
      expect(s.sonUc, SayUcu.merve);
      git(L - 3, 3);
      expect(s.savt, 2);
      for (var i = 0; i < 5; i++) {
        i.isEven ? git(3, L - 3) : git(L - 3, 3);
      }
      expect(s.savt, 7);
      expect(s.sonUc, SayUcu.merve);
      git(L - 3, 3); // fazlası sayılmaz
      expect(s.savt, 7);
    });

    test('Merve\'den başlamak uyarı verir, sayılmaz', () {
      final s = SaySayaci();
      final o = s.isle(sg.nokta(sg.uzunluk - 2), 5, t0);
      expect(o, isA<Uyari>());
      expect(s.savt, 0);
    });

    test('uçta titreme çift sayım yapmaz', () {
      final s = SaySayaci();
      var z = 0.0;
      s.isle(sg.nokta(2), 5, zt(z));
      for (var d = 2.0; d <= sg.uzunluk - 2; d += 2) {
        s.isle(sg.nokta(d), 5, zt(z += 1.5));
      }
      for (var i = 0; i < 20; i++) {
        s.isle(sg.nokta(sg.uzunluk - (i.isEven ? 10 : 30)), 5, zt(z += 10));
      }
      expect(s.savt, 1);
    });

    test('GPS sıçraması (aşırı hız) atlanır', () {
      final s = SaySayaci();
      s.isle(sg.nokta(3), 5, zt(0));
      final o = s.isle(sg.nokta(sg.uzunluk - 3), 5, zt(2));
      expect(o, isA<Reddedildi>());
      expect(s.savt, 0);
    });

    test('elle düzeltme ucu ayarlar', () {
      final s = SaySayaci();
      s.elleAyarla(3);
      expect(s.sonUc, SayUcu.merve);
      s.elleAyarla(4);
      expect(s.sonUc, SayUcu.safa);
    });
  });

  group('Demo rotaları sayaçlarla uçtan uca', () {
    test('tavaf demosu 7 şavt sayar ve Makam-ı İbrahim\'de biter', () {
      final rota = TavafDemoRotasi();
      final s = TavafSayaci();
      for (var t = 0.0; t <= rota.sure + 2; t += 1.0) {
        s.isle(rota.konum(t), 5, zt(t));
      }
      expect(s.savt, 7);
      expect(tg.bolge(rota.konum(rota.sure), tavafBitti: true), TavafBolge.makam);
    });

    test('sa\'y demosu 7 şavt sayar, yeşil bölgeden geçer', () {
      final rota = SayDemoRotasi();
      final s = SaySayaci();
      var yesilGorudu = false;
      for (var t = 0.0; t <= rota.sure + 2; t += 1.0) {
        final p = rota.konum(t);
        if (sg.bolge(p) == SayBolge.yesil) yesilGorudu = true;
        s.isle(p, 5, zt(t));
      }
      expect(s.savt, 7);
      expect(s.sonUc, SayUcu.merve);
      expect(yesilGorudu, isTrue);
    });
  });

  test('bölge filtresi değişimi ardışık okumayla onaylar', () {
    final f = BolgeFiltresi<int>(0, gerekli: 2);
    expect(f.isle(1), isFalse);
    expect(f.deger, 0);
    expect(f.isle(0), isFalse);
    expect(f.isle(1), isFalse);
    expect(f.isle(1), isTrue);
    expect(f.deger, 1);
  });

  group('Görünüm (duman testi)', () {
    testWidgets('3B görünüm tüm kamera açılarında demo ile çizilir', (tester) async {
      final k = TavafTakipKontrolcu();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SizedBox(width: 400, height: 360, child: TakipGorunumu3B(kontrolcu: k))),
      ));
      await k.kaynakSec(TakipKaynagi.demo);
      k.demoHiziAyarla(30);
      for (final tur in TakipTuru.values) {
        k.turSec(tur);
        for (final a in KameraAcisi.values) {
          await tester.tap(find.text(a.ad));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(seconds: 2));
          expect(tester.takeException(), isNull);
        }
        // Parmakla döndürme
        await tester.drag(find.byType(CustomPaint).first, const Offset(80, 30));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      }
      expect(k.iz, isNotEmpty);
      k.dispose();
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('tüm konum dua kartları taşmadan çizilir', (tester) async {
      const dualar = [
        TakipDualari.hacerulEsved,
        TakipDualari.multezem,
        TakipDualari.hicrIsmail,
        TakipDualari.ruknYemani,
        TakipDualari.rabbena,
        TakipDualari.makamIbrahim,
        TakipDualari.safaIlk,
        TakipDualari.safa,
        TakipDualari.merve,
        TakipDualari.yesilIsiklar,
      ];
      for (final d in dualar) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: ListView(children: [KonumDuaKarti(dua: d), SavtDuaKarti(bolum: TakipDualari.saySavtBolumu(1))])),
        ));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        expect(find.text(d.yer.forCode('en')), findsWidgets);
      }
    });
  });
}
