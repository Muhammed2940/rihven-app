import 'dart:convert';

import 'package:flutter/services.dart';

/// Esmâü'l-Hüsnâ ayrıntısı (`assets/esma/esma_detay_*.json`, yalnız Türkçe).
class EsmaAyet {
  const EsmaAyet(this.sure, this.ayet, this.meal);

  final int sure;
  final int ayet;
  final String meal;
}

class EsmaHikaye {
  const EsmaHikaye({required this.tur, required this.baslik, required this.metin, required this.kaynak});

  /// hadis | kissa | siyer | menkibe
  final String tur;
  final String baslik;
  final String metin;
  final String kaynak;
}

class EsmaDetay {
  const EsmaDetay({required this.no, required this.mana, required this.hikmet, this.ayet, this.hikaye, this.not});

  final int no;
  final String mana;
  final String hikmet;
  final EsmaAyet? ayet;
  final EsmaHikaye? hikaye;
  final String? not;

  static EsmaDetay coz(Map<String, dynamic> j) {
    final a = j['ayet'];
    final h = j['hikaye'];
    return EsmaDetay(
      no: (j['no'] as num).toInt(),
      mana: (j['mana'] ?? '') as String,
      hikmet: (j['hikmet'] ?? '') as String,
      ayet: a is Map
          ? EsmaAyet((a['sure'] as num).toInt(), (a['ayet'] as num).toInt(), (a['meal'] ?? '') as String)
          : null,
      hikaye: h is Map
          ? EsmaHikaye(
              tur: (h['tur'] ?? '') as String,
              baslik: (h['baslik'] ?? '') as String,
              metin: (h['metin'] ?? '') as String,
              kaynak: (h['kaynak'] ?? '') as String,
            )
          : null,
      not: (j['not'] as String?)?.trim().isEmpty ?? true ? null : j['not'] as String,
    );
  }
}

class EsmaDetayVeri {
  EsmaDetayVeri._();

  static Map<int, EsmaDetay>? _onbellek;

  static const dosyalar = ['assets/esma/esma_detay_1.json', 'assets/esma/esma_detay_2.json'];

  static Future<Map<int, EsmaDetay>> yukle() async {
    if (_onbellek != null) return _onbellek!;
    final out = <int, EsmaDetay>{};
    for (final d in dosyalar) {
      try {
        final liste = jsonDecode(await rootBundle.loadString(d)) as List;
        for (final j in liste) {
          final e = EsmaDetay.coz((j as Map).cast<String, dynamic>());
          out[e.no] = e;
        }
      } catch (_) {
        // Dosya yoksa ya da bozuksa o kısım boş kalır; ekran temel bilgiyi gösterir.
      }
    }
    return _onbellek = out;
  }
}

/// Ebced hesabı (klasik Arap harf değerleri). Geleneksel zikir sayısı olarak ismin ebced
/// değeri kullanılır; "el-" takısı sayılmaz (ör. Latîf = 129). Lafzatullah (الله) tam sayılır (66).
/// Terkip isimlerde (Mâlikü'l-mülk, Zü'l-celâl...) yalnız baştaki takı düşer; bu, yaygın sayılarla
/// (212, 1100) örtüşür.
int ebced(String arapca) {
  const deger = {
    'ا': 1,
    'أ': 1,
    'إ': 1,
    'آ': 1,
    'ء': 1,
    'ٱ': 1,
    'ب': 2,
    'ج': 3,
    'د': 4,
    'ه': 5,
    'ة': 5,
    'و': 6,
    'ؤ': 6,
    'ز': 7,
    'ح': 8,
    'ط': 9,
    'ي': 10,
    'ى': 10,
    'ئ': 10,
    'ك': 20,
    'ل': 30,
    'م': 40,
    'ن': 50,
    'س': 60,
    'ع': 70,
    'ف': 80,
    'ص': 90,
    'ق': 100,
    'ر': 200,
    'ش': 300,
    'ت': 400,
    'ث': 500,
    'خ': 600,
    'ذ': 700,
    'ض': 800,
    'ظ': 900,
    'غ': 1000,
  };
  var s = arapca.trim();
  if (s != 'الله' && s.startsWith('ال')) s = s.substring(2);
  var t = 0;
  for (final r in s.runes) {
    t += deger[String.fromCharCode(r)] ?? 0;
  }
  return t;
}
