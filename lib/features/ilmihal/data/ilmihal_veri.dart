import 'dart:convert';

import 'package:flutter/services.dart';

/// İlmihal konusunun bir içerik bloğu (`t` alanına göre).
///
/// p: paragraf · baslik: ara başlık · adim: numaralı adımlar · liste: madde işaretli
/// not: bilgi kutusu · safii: Şâfiî mezhebi notu · tablo · dua (Arapça, okunuş, anlam).
class IlmihalBlok {
  const IlmihalBlok({
    required this.tur,
    this.metin = '',
    this.maddeler = const [],
    this.basliklar = const [],
    this.satirlar = const [],
    this.ad = '',
    this.ar = '',
    this.okunus = '',
    this.anlam = '',
  });

  final String tur;
  final String metin;
  final List<String> maddeler;
  final List<String> basliklar;
  final List<List<String>> satirlar;
  final String ad;
  final String ar;
  final String okunus;
  final String anlam;

  factory IlmihalBlok.fromJson(Map<String, dynamic> j) {
    final t = j['t'] as String;
    final m = j['m'];
    return IlmihalBlok(
      tur: t,
      metin: m is String ? m : '',
      maddeler: m is List ? [for (final x in m) x as String] : const [],
      basliklar: [for (final x in (j['basliklar'] as List?) ?? const []) x as String],
      satirlar: [
        for (final r in (j['satirlar'] as List?) ?? const []) [for (final x in r as List) x as String],
      ],
      ad: (j['ad'] as String?) ?? '',
      ar: (j['ar'] as String?) ?? '',
      okunus: (j['okunus'] as String?) ?? '',
      anlam: (j['anlam'] as String?) ?? '',
    );
  }
}

class IlmihalKonu {
  const IlmihalKonu({
    required this.id,
    required this.baslik,
    required this.alt,
    required this.ikon,
    required this.bloklar,
  });

  final String id;
  final String baslik;
  final String alt;
  final String ikon;
  final List<IlmihalBlok> bloklar;

  factory IlmihalKonu.fromJson(Map<String, dynamic> j) => IlmihalKonu(
    id: j['id'] as String,
    baslik: j['baslik'] as String,
    alt: (j['alt'] as String?) ?? '',
    ikon: (j['ikon'] as String?) ?? '',
    bloklar: [for (final b in j['bloklar'] as List) IlmihalBlok.fromJson(b as Map<String, dynamic>)],
  );
}

/// `assets/ilmihal/<ad>_tr.json` (konular + kaynak notu).
class IlmihalKitap {
  const IlmihalKitap({required this.kaynak, required this.konular});

  final String kaynak;
  final List<IlmihalKonu> konular;

  static final _onbellek = <String, IlmihalKitap>{};

  static Future<IlmihalKitap> yukle(String ad) async {
    final hazir = _onbellek[ad];
    if (hazir != null) return hazir;
    final j = jsonDecode(await rootBundle.loadString('assets/ilmihal/${ad}_tr.json')) as Map<String, dynamic>;
    return _onbellek[ad] = coz(j);
  }

  static IlmihalKitap coz(Map<String, dynamic> j) => IlmihalKitap(
    kaynak: (j['_kaynak'] as String?) ?? '',
    konular: [for (final k in j['konular'] as List) IlmihalKonu.fromJson(k as Map<String, dynamic>)],
  );
}

// ---------------------------------------------------------------------------
// Dört mezhep karşılaştırması
// ---------------------------------------------------------------------------

class Mezhep {
  const Mezhep({required this.id, required this.ad, required this.imam, required this.yayginlik, required this.ozet});

  /// h, m, s, hb
  final String id;
  final String ad;
  final String imam;
  final String yayginlik;
  final String ozet;
}

class MezhepMadde {
  const MezhepMadde({required this.soru, required this.gorusler});

  final String soru;

  /// mezhep id → görüş
  final Map<String, String> gorusler;

  /// Dört mezhep aynı görüşteyse (ör. hepsi "Bozmaz.") vurgulanmaz.
  bool get ittifak => gorusler.values.toSet().length == 1;
}

class MezhepKonu {
  const MezhepKonu({required this.id, required this.baslik, required this.maddeler});

  final String id;
  final String baslik;
  final List<MezhepMadde> maddeler;
}

class MezhepVeri {
  const MezhepVeri({required this.kaynak, required this.mezhepler, required this.konular});

  final String kaynak;
  final List<Mezhep> mezhepler;
  final List<MezhepKonu> konular;

  static MezhepVeri? _onbellek;

  static Future<MezhepVeri> yukle() async {
    if (_onbellek != null) return _onbellek!;
    final j = jsonDecode(await rootBundle.loadString('assets/ilmihal/mezhepler_tr.json')) as Map<String, dynamic>;
    return _onbellek = coz(j);
  }

  static MezhepVeri coz(Map<String, dynamic> j) {
    final mezhepler = [
      for (final m in j['mezhepler'] as List)
        Mezhep(
          id: m['id'] as String,
          ad: m['ad'] as String,
          imam: m['imam'] as String,
          yayginlik: m['yayginlik'] as String,
          ozet: m['ozet'] as String,
        ),
    ];
    return MezhepVeri(
      kaynak: (j['_kaynak'] as String?) ?? '',
      mezhepler: mezhepler,
      konular: [
        for (final k in j['konular'] as List)
          MezhepKonu(
            id: k['id'] as String,
            baslik: k['baslik'] as String,
            maddeler: [
              for (final m in k['maddeler'] as List)
                MezhepMadde(
                  soru: m['soru'] as String,
                  gorusler: {for (final mz in mezhepler) mz.id: m[mz.id] as String},
                ),
            ],
          ),
      ],
    );
  }
}
