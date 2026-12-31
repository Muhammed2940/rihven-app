import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/takip_konumlari.dart';
import '../data/takip_metinleri.dart';
import '../services/takip_mantigi.dart';
import 'sahne_3b.dart';
import 'tavaf_sahnesi.dart';

const _mermer = Color(0xFFFDFCF8);

/// Yeşil ışık rengi (uygulamanın "success" yeşili, parlak tonu).
const _yesilIsik = Color(0xFF3FBF7F);

/// Sa'y sahnesi: Safa–Merve koridoru, sütunlar, yeşil ışıklar, tepeler ve Kâbe.
Sahne3B saySahnesiOlustur() {
  final hg = HaremGeometrisi.varsayilan;
  final g = SayGeometri.varsayilan;
  final L = g.uzunluk;
  const yari = 12.0; // koridor yarı genişliği (çizim için)

  Vec3 p(double t, double y, [double z = 0]) => v3(g.nokta(t, y), z);

  // Zemin: koridor + iki ucunda tepeler için genişlik
  final zemin = <Yuz3B>[
    Yuz3B([p(-30, -yari - 4), p(L + 30, -yari - 4), p(L + 30, yari + 4), p(-30, yari + 4)], _mermer,
        tekYuz: false, golge: false),
    // Hervele bölgesi zemin tonu
    Yuz3B([p(g.yesilBas, -yari, 0.02), p(g.yesilSon, -yari, 0.02), p(g.yesilSon, yari, 0.02), p(g.yesilBas, yari, 0.02)],
        _yesilIsik.withValues(alpha: 0.18), tekYuz: false, golge: false),
  ];

  // Sütunlar
  final cisimler = <Yuz3B>[];
  List<Vec3> kare(double t, double y, double s) => [p(t - s, y - s), p(t + s, y - s), p(t + s, y + s), p(t - s, y + s)];
  for (double t = 0; t <= L; t += 18) {
    final yesil = (t - g.yesilBas).abs() < 9 || (t - g.yesilSon).abs() < 9;
    if (yesil) continue;
    for (final y in [-yari, yari]) {
      cisimler.addAll(prizma(_ccw(kare(t, y, 0.6)), 8, AppColors.krem, tavanRengi: AppColors.goldLight, kenar: AppColors.divider));
    }
  }
  // Yeşil ışıklar: iki yanda yeşil sütun ve üstte yeşil kiriş
  for (final t in [g.yesilBas, g.yesilSon]) {
    for (final y in [-yari, yari]) {
      cisimler.addAll(prizma(_ccw(kare(t, y, 0.7)), 8, _yesilIsik, kenar: AppColors.success));
    }
    cisimler.addAll(prizma(
      _ccw([p(t - 0.5, -yari), p(t + 0.5, -yari), p(t + 0.5, yari), p(t - 0.5, yari)]).map((v) => v + const Vec3(0, 0, 7.4)).toList(),
      0.6,
      _yesilIsik,
      kenar: AppColors.success,
    ));
  }

  // Tepeler (kademeli kaya): Safa daha büyük
  cisimler.addAll(_tepe(g, -10, 11, 3));
  cisimler.addAll(_tepe(g, L + 9, 9, 2));

  // Kâbe (yön için, sade)
  cisimler.addAll(kabeCismi(hg, sade: true));

  final cizgiler = <Cizgi3B>[
    Cizgi3B([p(0, 0, 0.03), p(L, 0, 0.03)], AppColors.sage, kalinlik: 1.2, kesikli: true),
    Cizgi3B([p(-30, -yari - 4, 0.03), p(L + 30, -yari - 4, 0.03)], AppColors.goldDark.withValues(alpha: 0.5)),
    Cizgi3B([p(-30, yari + 4, 0.03), p(L + 30, yari + 4, 0.03)], AppColors.goldDark.withValues(alpha: 0.5)),
    // Kâbe'ye bakış çizgisi (Safa'dan)
    Cizgi3B([p(0, 0, 0.05), v3(hg.merkez, 0.05)], AppColors.gold.withValues(alpha: 0.6), kalinlik: 1.4, kesikli: true),
  ];
  // Metrelik işaretler (her 50 m)
  for (double t = 50; t < L; t += 50) {
    cizgiler.add(Cizgi3B([p(t, -2, 0.03), p(t, 2, 0.03)], AppColors.sage.withValues(alpha: 0.7), kalinlik: 1.2));
  }

  final etiketler = <Etiket3B>[
    Etiket3B(p(-10, 0, 5), 'Safa', anahtar: 'safa', oncelik: 3),
    Etiket3B(p(L + 9, 0, 4), 'Merve', anahtar: 'merve', oncelik: 3),
    Etiket3B(p(g.yesilBas, 0, 9), TakipMetin.etYesil, anahtar: 'yesil'),
    Etiket3B(p(g.yesilSon, 0, 9), TakipMetin.etYesil, anahtar: 'yesil'),
    Etiket3B(p((g.yesilBas + g.yesilSon) / 2, 0, 1), 'Hervele', anahtar: 'yesil'),
    Etiket3B(v3(hg.merkez, HaremKonumlari.kabeYuksekligi + 3), TakipMetin.etKabe),
    Etiket3B(p(L / 2, 0, 0.5), '${L.round()} m'),
  ];

  return Sahne3B(zemin: zemin, zeminCizgileri: cizgiler, cisimler: cisimler, etiketler: etiketler);
}

/// Taban yönünü saat yönünün tersine çevirir (dış normaller için).
List<Vec3> _ccw(List<Vec3> t) {
  double alan = 0;
  for (var i = 0; i < t.length; i++) {
    final a = t[i], b = t[(i + 1) % t.length];
    alan += a.x * b.y - b.x * a.y;
  }
  return alan >= 0 ? t : t.reversed.toList();
}

List<Yuz3B> _tepe(SayGeometri g, double t, double r, int kat) {
  final yuzler = <Yuz3B>[];
  final merkez = g.nokta(t);
  for (var k = 0; k < kat; k++) {
    final rr = r * (1 - k * 0.3);
    final taban = <Vec3>[
      for (var i = 0; i < 9; i++)
        () {
          final a = 2 * math.pi * i / 9 + k * 0.4;
          final d = rr * (0.8 + 0.2 * math.sin(i * 2.3 + k));
          return Vec3(merkez.x + d * math.cos(a), merkez.y + d * math.sin(a), k * 1.3);
        }(),
    ];
    final c = k.isEven ? AppColors.paperDark : AppColors.paperGold;
    yuzler.addAll(prizma(taban, 1.3, c, kenar: AppColors.goldDark.withValues(alpha: 0.6)));
  }
  return yuzler;
}
