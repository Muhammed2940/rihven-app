import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/takip_konumlari.dart';
import '../data/takip_metinleri.dart';
import 'sahne_3b.dart';

Vec3 v3(Vec2 p, [double z = 0]) => Vec3(p.x, p.y, z);

/// Kiswe siyahı ve mermer tonları (AppColors türevleri).
const _kiswe = Color(0xFF141614);
const _mermer = Color(0xFFFDFCF8);
const _gumus = Color(0xFFCFCFC8);

/// Kâbe prizması (kiswe, altın kuşak, kapı, Hacerü'l-Esved işareti) ve Şâzervan.
/// [sade] ise yalnız gövde ve kuşak (uzak sahneler için).
List<Yuz3B> kabeCismi(HaremGeometrisi g, {bool sade = false}) {
  const h = HaremKonumlari.kabeYuksekligi;
  final k = g.kabeKoseleri;
  final yuzler = <Yuz3B>[];

  // Şâzervan (mermer kaide)
  if (!sade) {
    final kaide = [for (final p in k) v3(p + (p - g.merkez).birim * 0.55)];
    yuzler.addAll(prizma(kaide, 0.35, AppColors.paperDark, kenar: AppColors.paperGold.withValues(alpha: 0.5)));
  }

  for (var i = 0; i < 4; i++) {
    final a = k[i];
    final b = k[(i + 1) % 4];
    final e = b - a;
    final uz = e.uzunluk;
    final yon = e.birim;
    final dis = Vec2(yon.y, -yon.x) * 0.04; // dışa küçük öteleme (süsler duvarın önünde kalsın)

    Yuz3B serit(double s0, double s1, double z0, double z1, Color c) {
      final p0 = a + yon * s0 + dis;
      final p1 = a + yon * s1 + dis;
      return Yuz3B([v3(p0, z0), v3(p1, z0), v3(p1, z1), v3(p0, z1)], c);
    }

    final ekler = <Yuz3B>[
      serit(0, uz, h * 0.63, h * 0.71, AppColors.gold), // hizam (altın kuşak)
    ];
    if (!sade) {
      ekler.add(serit(0, uz, h * 0.645, h * 0.655, AppColors.goldDark));
      if (i == 0) {
        // Kapı: Hacerü'l-Esved köşesinden ~2,4–4,3 m, yerden 2,2 m yukarıda.
        ekler.add(serit(2.4, 4.3, 2.2, 5.3, AppColors.gold));
        ekler.add(serit(2.6, 4.1, 2.4, 5.1, AppColors.goldLight));
        // Hacerü'l-Esved işareti (kapı tarafı)
        ekler.add(serit(0, 0.6, 1.05, 1.65, _gumus));
      }
      if (i == 3) ekler.add(serit(uz - 0.6, uz, 1.05, 1.65, _gumus));
    }
    yuzler.add(Yuz3B([v3(a), v3(b), v3(b, h), v3(a, h)], _kiswe, ekler: ekler));
  }
  yuzler.add(Yuz3B([for (final p in k) v3(p, h)], AppColors.antrasit, kenar: AppColors.goldDark));

  if (!sade) {
    // Mîzâb (Altın Oluk): Hicr tarafı duvarının ortasında, çatıdan dışarı.
    final m = Vec2.lerp(g.iraki, g.sami, 0.5);
    final yon = (g.sami - g.iraki).birim;
    final dis = Vec2(yon.y, -yon.x);
    final t = [
      v3(m - yon * 0.2, h - 0.5),
      v3(m + yon * 0.2, h - 0.5),
      v3(m + yon * 0.2 + dis * 1.6, h - 0.5),
      v3(m - yon * 0.2 + dis * 1.6, h - 0.5),
    ];
    yuzler.addAll(prizma(t, 0.3, AppColors.gold));
  }
  return yuzler;
}

/// Tavaf sahnesi: metaf zemini, tavaf halkası, başlangıç çizgisi, Kâbe,
/// Hicr-i İsmail yayı, Makam-ı İbrahim ve etiketler.
Sahne3B tavafSahnesiOlustur({double halkaYaricap = 20}) {
  final g = HaremGeometrisi.varsayilan;
  final c = g.merkez;
  const metafR = 55.0;

  // --- Hicr-i İsmail ---
  final m = Vec2.lerp(g.iraki, g.sami, 0.5);
  final w = (g.sami - g.iraki).birim;
  final n = Vec2(w.y, -w.x); // dışa (kuzeybatı)
  final bDis = (g.hicrDis - m).dot(n);
  const kalinlik = 1.5;
  final bIc = bDis - kalinlik;
  final aIc = g.iraki.mesafe(g.sami) / 2 * 0.95;
  final aDis = aIc + kalinlik;
  const hicrH = 1.3;
  final ic = <Vec2>[];
  final dis = <Vec2>[];
  const adim = 16;
  for (var i = 0; i <= adim; i++) {
    final th = (12 + (180 - 24) * i / adim) * math.pi / 180;
    ic.add(m + w * (-math.cos(th) * aIc) + n * (math.sin(th) * bIc));
    dis.add(m + w * (-math.cos(th) * aDis) + n * (math.sin(th) * bDis));
  }
  final hicr = <Yuz3B>[];
  for (var i = 0; i < adim; i++) {
    final a0 = ic[i], a1 = ic[i + 1], b0 = dis[i], b1 = dis[i + 1];
    hicr.add(Yuz3B([v3(b0), v3(b1), v3(b1, hicrH), v3(b0, hicrH)], AppColors.paperDark, tekYuz: false));
    hicr.add(Yuz3B([v3(a1), v3(a0), v3(a0, hicrH), v3(a1, hicrH)], AppColors.paperDark, tekYuz: false));
    hicr.add(Yuz3B([v3(a0, hicrH), v3(b0, hicrH), v3(b1, hicrH), v3(a1, hicrH)], AppColors.krem,
        tekYuz: false, kenar: AppColors.paperGold));
  }
  final hicrZemin = Yuz3B([v3(g.iraki, 0.03), for (final p in ic) v3(p, 0.03), v3(g.sami, 0.03)],
      AppColors.mint, tekYuz: false, golge: false);

  // --- Makam-ı İbrahim ---
  final mk = g.makam;
  const yarim = 0.7;
  final makamTaban = [
    v3(mk + const Vec2(-yarim, -yarim)),
    v3(mk + const Vec2(yarim, -yarim)),
    v3(mk + const Vec2(yarim, yarim)),
    v3(mk + const Vec2(-yarim, yarim)),
  ];
  final makam = <Yuz3B>[
    ...prizma(makamTaban, 2.3, AppColors.gold, tavanRengi: AppColors.goldDark, kenar: AppColors.goldDark),
  ];
  final tepe = v3(mk, 3.2);
  for (var i = 0; i < 4; i++) {
    final a = makamTaban[i] + const Vec3(0, 0, 2.3);
    final b = makamTaban[(i + 1) % 4] + const Vec3(0, 0, 2.3);
    makam.add(Yuz3B([a, b, tepe], AppColors.goldLight, kenar: AppColors.goldDark));
  }

  // --- Zemin çizgileri ---
  final cizgiler = <Cizgi3B>[
    for (final r in [12.0, 30.0, 40.0, 50.0])
      Cizgi3B(daire(c.x, c.y, r, z: 0.02, n: 96), AppColors.sage.withValues(alpha: 0.45), kalinlik: 1, kapali: true, kesikli: true),
    Cizgi3B(daire(c.x, c.y, halkaYaricap, z: 0.03, n: 96), AppColors.gold, kalinlik: 2.6, kapali: true),
    Cizgi3B(daire(c.x, c.y, metafR, z: 0.02, n: 96), AppColors.goldDark.withValues(alpha: 0.6), kalinlik: 1.4, kapali: true),
  ];
  // Başlangıç çizgisi: Hacerü'l-Esved'den yeşil ışığa ve metaf kenarına.
  final bYon = (g.baslangicIsigi - g.hacer).birim;
  cizgiler.add(Cizgi3B([v3(g.hacer + bYon * 0.6, 0.04), v3(g.hacer + bYon * (metafR - 6), 0.04)], AppColors.success,
      kalinlik: 3.2));
  // Tavaf yönü okları (saat yönünün tersine)
  for (var i = 0; i < 10; i++) {
    final a = 2 * math.pi * i / 10 + 0.3;
    final rad = Vec2(math.cos(a), math.sin(a));
    final tan = rad.sol;
    final p = c + rad * halkaYaricap;
    cizgiler.add(Cizgi3B([
      v3(p - tan * 0.9 + rad * 1.1, 0.04),
      v3(p + tan * 0.9, 0.04),
      v3(p - tan * 0.9 - rad * 1.1, 0.04),
    ], AppColors.goldDark, kalinlik: 2.2));
  }

  // --- Etiketler ---
  const h = HaremKonumlari.kabeYuksekligi;
  final rabbenaNokta = Vec2.lerp(g.yemani, g.hacer, 0.5);
  final multezemNokta = Vec2.lerp(g.hacer, g.kapi, 0.5);
  final etiketler = <Etiket3B>[
    Etiket3B(v3(c, h + 2), TakipMetin.etKabe, oncelik: 2),
    Etiket3B(v3(g.hacer + (g.hacer - c).birim * 0.8, 1.4), TakipMetin.etHacer, anahtar: 'hacer', oncelik: 3),
    Etiket3B(v3(multezemNokta + (multezemNokta - c).birim * 1.5, 2.0), TakipMetin.etMultezem, anahtar: 'multezem'),
    Etiket3B(v3(g.iraki + (g.iraki - c).birim * 1.0, 2.5), TakipMetin.etIraki),
    Etiket3B(v3(g.sami + (g.sami - c).birim * 1.0, 2.5), TakipMetin.etSami),
    Etiket3B(v3(g.yemani + (g.yemani - c).birim * 1.0, 2.5), TakipMetin.etYemani, anahtar: 'yemani'),
    Etiket3B(v3(m + n * (bDis + 0.5), 1.8), TakipMetin.etHicr, anahtar: 'hicr'),
    Etiket3B(v3(mk, 3.6), TakipMetin.etMakam, anahtar: 'makam'),
    Etiket3B(v3(rabbenaNokta + (rabbenaNokta - c).birim * 9, 0.5), 'Rabbenâ âtinâ…', anahtar: 'rabbena'),
    Etiket3B(v3(g.hacer + bYon * (metafR - 6), 0.5), TakipMetin.etBaslangic),
  ];

  return Sahne3B(
    zemin: [
      Yuz3B(daire(c.x, c.y, metafR + 25, n: 72), AppColors.primaryLight, tekYuz: false, golge: false),
      Yuz3B(daire(c.x, c.y, metafR, n: 96), _mermer, tekYuz: false, golge: false),
      hicrZemin,
    ],
    zeminCizgileri: cizgiler,
    cisimler: [...kabeCismi(g), ...hicr, ...makam],
    etiketler: etiketler,
  );
}
