import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/dualar/data/dua_models.dart';
import 'package:umrerehberim/features/hac/data/hac_hazirlik.dart';
import 'package:umrerehberim/features/ihram/data/ihram_asamalari.dart';
import 'package:umrerehberim/features/info_screen/data/l10n_text.dart';
import 'package:umrerehberim/features/simulasyon/data/umre_adimlari.dart';
import 'package:umrerehberim/features/tavaf_takip/data/takip_dualari.dart';
import 'package:umrerehberim/features/tercuman/data/cumle_olusturucu.dart';
import 'package:umrerehberim/features/tercuman/data/hazir_cumleler.dart';

/// İhram, simülasyon, takip, Hac hazırlık ve tercüman içeriklerinde tr/en/ar eksiği kalmamalı.
void main() {
  void dolu(L10nText t) {
    for (final m in [t.tr, t.en, t.ar]) {
      expect((m ?? '').trim(), isNotEmpty, reason: t.tr);
    }
  }

  // Okunuş ve anlam Arapça arayüzde bilerek gizlenir (yalnız notlarda dolu).
  void dua(DuaMetni d) {
    for (final lang in ['tr', 'en']) {
      expect(d.okunusFor(lang), isNotNull, reason: d.okunus);
      expect(d.anlamFor(lang), isNotNull, reason: d.anlam);
    }
    if (d.arapca == null) {
      expect(d.okunusAr, isNotNull, reason: d.okunus);
      expect(d.anlamAr, isNotNull, reason: d.anlam);
    }
    if (d.baslik != null) {
      expect([d.baslikEn, d.baslikAr], everyElement(isNotNull), reason: d.baslik);
    }
    if (d.kaynak != null) {
      expect([d.kaynakEn, d.kaynakAr], everyElement(isNotNull), reason: d.kaynak);
    }
  }

  test('ihram aşamaları, durum ve demo metinleri', () {
    for (final a in ihramAsamalari) {
      [a.baslik, a.ozet, ...a.notlar, ...a.uyarilar].forEach(dolu);
      for (final g in a.gruplar) {
        if (g.baslik != null) dolu(g.baslik!);
        g.maddeler.forEach(dolu);
      }
    }
    for (final m in kDurumMetinleri.values) {
      [m.baslik, m.aciklama].forEach(dolu);
    }
    for (final d in kDemoKonumlari) {
      [d.ad, d.aciklama].forEach(dolu);
    }
    [kUcakNotu, kUcaktaUyari, kMescidiHaramYakin].forEach(dolu);
    [kBildirimBaslik, kBildirimMetin, kBildirimMikattaBaslik, kBildirimMikattaMetin].forEach(dolu);
  });

  test('umre adımları', () {
    for (final a in umreAdimlari) {
      [a.baslik, a.kisaBaslik, a.yer, ...a.yapilacaklar, ...a.dikkat].forEach(dolu);
      dua(a.dua);
    }
  });

  test('takip konum duaları', () {
    for (final k in [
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
    ]) {
      dolu(k.yer);
      if (k.aciklama != null) dolu(k.aciklama!);
      k.dualar.forEach(dua);
    }
  });

  test('Hac hazırlık listesi', () {
    for (final g in kHacHazirlik) {
      dolu(g.baslik);
      for (final m in g.maddeler) {
        dolu(m.metin);
      }
    }
  });

  test('tercüman: İngilizce anlam ve ad çevirileri; cinsiyet kalıbı anlamı korur', () {
    final cumleler = [
      for (final k in kHazirCumleler) ...k.cumleler,
      for (final t in kCumleTablosu.values) ...t.values,
    ];
    for (final c in cumleler) {
      expect(c.en.trim(), isNotEmpty, reason: c.tr);
      expect(c.icin(Cinsiyet.kadin, Cinsiyet.kadin).en, c.en);
    }
    kHazirCumleler.map((k) => k.ad).forEach(dolu);
    kNiyetAdlari.values.forEach(dolu);
    kNesneler.values.map((n) => n.$1).forEach(dolu);
  });
}
