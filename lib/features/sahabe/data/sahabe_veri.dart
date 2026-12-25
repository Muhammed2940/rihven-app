import 'dart:convert';

import 'package:flutter/services.dart';

import '../../ilmihal/data/ilmihal_veri.dart';

/// Peygamberimizle yaşanmış bir hatıra (kaynağıyla).
class SahabeAni {
  const SahabeAni({required this.baslik, required this.metin, required this.kaynak});

  final String baslik;
  final String metin;
  final String kaynak;

  factory SahabeAni.fromJson(Map<String, dynamic> j) =>
      SahabeAni(baslik: j['baslik'] as String, metin: j['metin'] as String, kaynak: (j['kaynak'] as String?) ?? '');
}

/// Sahabenin rivayet ettiği bir hadis (kaynağıyla).
class SahabeHadis {
  const SahabeHadis({required this.metin, required this.kaynak});

  final String metin;
  final String kaynak;

  factory SahabeHadis.fromJson(Map<String, dynamic> j) =>
      SahabeHadis(metin: j['metin'] as String, kaynak: (j['kaynak'] as String?) ?? '');
}

class Sahabe {
  const Sahabe({
    required this.id,
    required this.ad,
    required this.ar,
    required this.unvan,
    required this.kisa,
    required this.dogum,
    required this.vefat,
    required this.kabir,
    required this.bolumler,
    required this.hayat,
    required this.dikkat,
    required this.anilar,
    required this.hadisler,
    required this.kaynaklar,
    this.rivayet,
  });

  final String id;

  /// "Hz." olmadan (ekranda [tamAd] kullanılır).
  final String ad;
  final String ar;
  final String unvan;
  final String kisa;
  final String dogum;
  final String vefat;
  final String kabir;

  /// [SahabeVeri.bolumIdleri] içinden; bir sahabe birden fazla bölümde olabilir.
  final List<String> bolumler;
  final List<IlmihalBlok> hayat;
  final List<String> dikkat;
  final List<SahabeAni> anilar;
  final List<SahabeHadis> hadisler;
  final List<String> kaynaklar;

  /// Bakî b. Mahled'in Müsned'ine göre yaklaşık rivayet sayısı.
  final int? rivayet;

  String get tamAd => 'Hz. $ad';
  bool get kadin => bolumler.contains('kadin');
  String get dua => kadin ? 'radıyallâhu anhâ' : 'radıyallâhu anh';

  /// Liste yuvarlağındaki harf.
  String get basHarf {
    if (ad.isEmpty) return '';
    final h = ad.substring(0, 1);
    return h == 'i' ? 'İ' : h.toUpperCase();
  }

  bool eslesir(String sade) =>
      sade.isEmpty || SahabeVeri.sadelestir('$ad $unvan $kisa').contains(sade) || ar.contains(sade);

  factory Sahabe.fromJson(Map<String, dynamic> j) => Sahabe(
    id: j['id'] as String,
    ad: j['ad'] as String,
    ar: (j['ar'] as String?) ?? '',
    unvan: (j['unvan'] as String?) ?? '',
    kisa: (j['kisa'] as String?) ?? '',
    dogum: (j['dogum'] as String?) ?? '',
    vefat: (j['vefat'] as String?) ?? '',
    kabir: (j['kabir'] as String?) ?? '',
    bolumler: [for (final b in j['bolumler'] as List) b as String],
    hayat: [for (final b in (j['hayat'] as List?) ?? const []) IlmihalBlok.fromJson(b as Map<String, dynamic>)],
    dikkat: [for (final d in (j['dikkat'] as List?) ?? const []) d as String],
    anilar: [for (final a in (j['anilar'] as List?) ?? const []) SahabeAni.fromJson(a as Map<String, dynamic>)],
    hadisler: [for (final h in (j['hadisler'] as List?) ?? const []) SahabeHadis.fromJson(h as Map<String, dynamic>)],
    kaynaklar: [for (final k in (j['kaynaklar'] as List?) ?? const []) k as String],
    rivayet: (j['rivayet'] as num?)?.toInt(),
  );
}

/// `assets/sahabe/<parça>_tr.json` dosyalarının birleşimi.
class SahabeVeri {
  const SahabeVeri({required this.kaynak, required this.sahabeler});

  final String kaynak;
  final List<Sahabe> sahabeler;

  /// Bölümler (ekrandaki sırayla).
  static const bolumIdleri = ['hulefa', 'erkek', 'kadin', 'hadis'];

  /// Yüklenen parçalar.
  static const parcalar = ['hulefa', 'erkek', 'kadin', 'hadis'];

  static SahabeVeri? _onbellek;

  static Future<SahabeVeri> yukle() async {
    final hazir = _onbellek;
    if (hazir != null) return hazir;
    final jsonlar = [
      for (final p in parcalar)
        jsonDecode(await rootBundle.loadString('assets/sahabe/${p}_tr.json')) as Map<String, dynamic>,
    ];
    return _onbellek = coz(jsonlar);
  }

  /// Saf çözümleyici (test için). Kaynak notu ilk dolu `_kaynak` alanından alınır.
  static SahabeVeri coz(List<Map<String, dynamic>> jsonlar) {
    var kaynak = '';
    final liste = <Sahabe>[];
    for (final j in jsonlar) {
      if (kaynak.isEmpty) kaynak = (j['_kaynak'] as String?) ?? '';
      for (final s in j['sahabeler'] as List) {
        liste.add(Sahabe.fromJson(s as Map<String, dynamic>));
      }
    }
    return SahabeVeri(kaynak: kaynak, sahabeler: List.unmodifiable(liste));
  }

  /// Bir bölümün sahabeleri. Hadis bölümü rivayet sayısına göre (çoktan aza) sıralanır.
  List<Sahabe> bolum(String id) {
    final l = [
      for (final s in sahabeler)
        if (s.bolumler.contains(id)) s,
    ];
    if (id == 'hadis') l.sort((a, b) => (b.rivayet ?? 0).compareTo(a.rivayet ?? 0));
    return l;
  }

  Sahabe? bul(String id) {
    for (final s in sahabeler) {
      if (s.id == id) return s;
    }
    return null;
  }

  List<Sahabe> ara(String sorgu) {
    final q = sadelestir(sorgu);
    if (q.isEmpty) return const [];
    return [
      for (final s in sahabeler)
        if (s.eslesir(q)) s,
    ];
  }

  /// Arama için: küçük harf, Türkçe ve uzatma işaretleri sadeleşir, kesme işaretleri atılır.
  static String sadelestir(String s) {
    const harita = {
      'I': 'i', 'İ': 'i', 'â': 'a', 'Â': 'a', 'î': 'i', 'Î': 'i', 'û': 'u', 'Û': 'u', //
      'ā': 'a', 'ī': 'i', 'ū': 'u', 'ı': 'i', "'": '', '’': '', 'ʿ': '', 'ʾ': '',
    };
    final b = StringBuffer();
    for (final c in s.split('')) {
      b.write(harita[c] ?? c.toLowerCase());
    }
    return b.toString().trim();
  }
}
