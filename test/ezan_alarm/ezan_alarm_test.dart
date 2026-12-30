import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/core/utils/ezan_hesap.dart';
import 'package:umrerehberim/features/ezan_alarm/data/ezan_sesleri.dart';
import 'package:umrerehberim/features/ezan_alarm/models/ezan_ayar.dart';
import 'package:umrerehberim/features/ezan_alarm/services/ezan_alarm_service.dart';
import 'package:umrerehberim/features/tercuman/data/cumle_olusturucu.dart';
import 'package:umrerehberim/features/tercuman/data/hazir_cumleler.dart';

void main() {
  group('Tercüman cinsiyet kalıpları', () {
    final kayboldum = kHazirCumleler.expand((k) => k.cumleler).firstWhere((c) => c.tr == 'Kayboldum.');
    final yardim = kHazirCumleler.expand((k) => k.cumleler).firstWhere((c) => c.tr == 'Yardım edin!');

    test('konuşan kadınsa müennes kalıp', () {
      expect(kayboldum.icin(Cinsiyet.erkek, Cinsiyet.erkek).ar, 'أنا تائه.');
      expect(kayboldum.icin(Cinsiyet.kadin, Cinsiyet.erkek).ar, 'أنا تائهة.');
      // Muhatap değişince "kayboldum" değişmez.
      expect(kayboldum.icin(Cinsiyet.erkek, Cinsiyet.kadin).ar, 'أنا تائه.');
    });

    test('muhatap kadınsa emir kipi müennes', () {
      expect(yardim.icin(Cinsiyet.erkek, Cinsiyet.erkek).ar, 'ساعدني!');
      expect(yardim.icin(Cinsiyet.erkek, Cinsiyet.kadin).ar, 'ساعديني!');
      expect(yardim.icin(Cinsiyet.kadin, Cinsiyet.kadin).ar, 'ساعديني!');
      expect(yardim.icin(Cinsiyet.kadin, Cinsiyet.kadin).tr, 'Yardım edin!');
    });

    test('cümle kurucuda her niyetin kadın doktor karşılığı tabloda', () {
      for (final n in [Niyet.nerede, Niyet.ihtiyac, Niyet.istiyorum]) {
        expect(kCumleTablosu[n]![Nesne.kadinDoktor]!.ar, contains('طبيبة'));
      }
    });
  });

  group('Ezan sesleri', () {
    test('kimlikler benzersiz, varsayılanlar gömülü', () {
      final ids = kEzanSesleri.map((s) => s.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ezanSesiBul(kVarsayilanEzan)!.gomulu, isTrue);
      expect(ezanSesiBul(kVarsayilanTurkEzan)!.gomulu, isTrue);
      for (final s in kEzanSesleri) {
        expect(s.gomulu || s.url != null, isTrue, reason: s.id);
      }
    });

    test('Türkiye, Mekke, Medine, Mısır ve Yemen sesleri var', () {
      for (final u in [EzanUlke.turkiye, EzanUlke.mekke, EzanUlke.medine, EzanUlke.misir, EzanUlke.yemen]) {
        expect(kEzanSesleri.any((s) => s.ulke == u), isTrue, reason: u.name);
      }
    });
  });

  group('Ezan ayarı', () {
    test('JSON gidiş-dönüş', () {
      final a = EzanAlarmService.varsayilan(EzanKonumu.medine)
          .copyWith(acik: true, ses: 0.6, sessizdeOkuma: false)
          .vakitDegistir(
            NamazVakti.ikindi,
            const VakitAyari(vaktinde: UyariTuru.bildirim, onceTur: UyariTuru.ezan, onceDk: 10, sesId: 'misir_rifat'),
          );
      final b = EzanAyar.fromJson(a.toJson());
      expect(b.acik, isTrue);
      expect(b.konum, EzanKonumu.medine);
      expect(b.ses, 0.6);
      expect(b.sessizdeOkuma, isFalse);
      expect(b.vakit(NamazVakti.ikindi).vaktinde, UyariTuru.bildirim);
      expect(b.vakit(NamazVakti.ikindi).onceTur, UyariTuru.ezan);
      expect(b.vakit(NamazVakti.ikindi).onceDk, 10);
      expect(b.vakit(NamazVakti.ikindi).sesId, 'misir_rifat');
      expect(b.vakit(NamazVakti.sabah).sesId, kVarsayilanEzan);
    });
  });

  group('Uyarı planı (Mekke, cihazda hesap)', () {
    final svc = EzanAlarmService.instance;

    test('vaktinde, önce ve çıkış uyarıları doğru anda', () async {
      svc.ayar.value = EzanAlarmService.varsayilan(EzanKonumu.mekke).vakitDegistir(
        NamazVakti.sabah,
        const VakitAyari(
          vaktinde: UyariTuru.ezan,
          onceTur: UyariTuru.bildirim,
          onceDk: 15,
          cikisTur: UyariTuru.bildirim,
          cikisDk: 30,
        ),
      );
      // Mekke'de 10 Ocak 2027 gece yarısı (UTC+3) = 9 Ocak 21:00 UTC.
      final simdi = DateTime.utc(2027, 1, 9, 21);
      final l = await svc.uyarilar(simdi: simdi);
      final v = EzanHesap.hesapla(EzanSehri.mekke, DateTime(2027, 1, 10));
      DateTime an(String hhmm) {
        final p = hhmm.split(':');
        return DateTime.utc(2027, 1, 10, int.parse(p[0]), int.parse(p[1])).subtract(const Duration(hours: 3));
      }

      final sabah = l.where((u) => u.vakit == NamazVakti.sabah && u.zaman.toUtc().day == an(v.imsak).day).toList();
      final once = sabah.firstWhere((u) => u.an == UyariAni.once);
      final vaktinde = sabah.firstWhere((u) => u.an == UyariAni.vaktinde);
      final cikis = sabah.firstWhere((u) => u.an == UyariAni.cikis);
      expect(vaktinde.zaman.toUtc(), an(v.imsak));
      expect(vaktinde.tur, UyariTuru.ezan);
      expect(once.zaman.toUtc(), an(v.imsak).subtract(const Duration(minutes: 15)));
      expect(cikis.zaman.toUtc(), an(v.gunes).subtract(const Duration(minutes: 30)));

      // Hepsi gelecekte, sıralı ve 7 günü aşmıyor.
      for (var i = 0; i < l.length; i++) {
        expect(l[i].zaman.isAfter(simdi), isTrue);
        expect(l[i].zaman.isAfter(simdi.add(const Duration(days: 7))), isFalse);
        if (i > 0) expect(!l[i].zaman.isBefore(l[i - 1].zaman), isTrue);
      }
      // Varsayılan: 5 vakit × 7 gün ezan + sabahın fazladan 2 uyarısı.
      expect(l.where((u) => u.an == UyariAni.vaktinde).length, inInclusiveRange(34, 36));
    });

    test('kapalı uyarı plana girmez', () async {
      svc.ayar.value = EzanAyar(
        konum: EzanKonumu.mekke,
        vakitler: {for (final v in NamazVakti.values) v: const VakitAyari(vaktinde: UyariTuru.kapali)},
      );
      final l = await svc.uyarilar(simdi: DateTime.utc(2027, 1, 9, 21));
      expect(l, isEmpty);
    });
  });
}
