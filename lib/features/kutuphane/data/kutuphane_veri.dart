import 'dart:convert';

import 'package:flutter/services.dart';

/// Kütüphane: telif hakkı bulunmayan klasik eserler (Arapça asıl + Rıhven tercümesi).
///
/// Veri `assets/kutuphane/` altında: `kitaplar.json` (liste ve tanıtım) ve her kitap için ayrı dosya.
class Kitap {
  const Kitap({
    required this.id,
    required this.dosya,
    required this.ad,
    required this.arapcaAd,
    required this.muellif,
    required this.vefat,
    required this.ozet,
    required this.tanitim,
    required this.kaynakNotu,
    required this.renk,
    required this.numarali,
    required this.secme,
  });

  final String id;
  final String dosya;
  final String ad;
  final String arapcaAd;
  final String muellif;
  final String vefat;
  final String ozet;
  final String tanitim;
  final String kaynakNotu;

  /// Kapak rengi: `petrol`, `bordo` veya `zumrut`.
  final String renk;

  /// Bab ve hadis numaraları gösterilsin mi (Şemâil'de baskılar farklı olduğu için gösterilmez).
  final bool numarali;

  /// Kitabın tamamı değil, bazı bablardan seçmeler mi.
  final bool secme;

  factory Kitap.fromJson(Map<String, dynamic> j) => Kitap(
    id: j['id'] as String,
    dosya: j['dosya'] as String,
    ad: j['ad'] as String,
    arapcaAd: j['arapcaAd'] as String,
    muellif: j['muellif'] as String,
    vefat: (j['vefat'] as String?) ?? '',
    ozet: (j['ozet'] as String?) ?? '',
    tanitim: (j['tanitim'] as String?) ?? '',
    kaynakNotu: (j['kaynakNotu'] as String?) ?? '',
    renk: (j['renk'] as String?) ?? 'petrol',
    numarali: (j['numarali'] as bool?) ?? true,
    secme: (j['secme'] as bool?) ?? false,
  );
}

/// Bab başındaki ayet (Riyâzü's-Sâlihîn).
class KitapAyet {
  const KitapAyet({required this.sure, required this.sureAd, required this.ayet, required this.ar, required this.tr});

  final int sure;
  final String sureAd;
  final String ayet;
  final String ar;
  final String tr;

  /// Ör. "Beyyine 98/5".
  String get yer => '$sureAd $sure/$ayet';

  factory KitapAyet.fromJson(Map<String, dynamic> j) => KitapAyet(
    sure: (j['sure'] as num).toInt(),
    sureAd: j['sureAd'] as String,
    ayet: '${j['ayet']}',
    ar: j['ar'] as String,
    tr: j['tr'] as String,
  );
}

class Hadis {
  const Hadis({
    required this.no,
    required this.baslik,
    required this.ar,
    required this.tr,
    required this.ravi,
    required this.kaynak,
    required this.aciklama,
  });

  /// Kitaptaki hadis numarası; numarasız kitapta null.
  final int? no;
  final String baslik;
  final String ar;
  final String tr;
  final String ravi;
  final String kaynak;
  final String aciklama;

  factory Hadis.fromJson(Map<String, dynamic> j) => Hadis(
    no: (j['no'] as num?)?.toInt(),
    baslik: (j['baslik'] as String?) ?? '',
    ar: j['ar'] as String,
    tr: j['tr'] as String,
    ravi: (j['ravi'] as String?) ?? '',
    kaynak: (j['kaynak'] as String?) ?? '',
    aciklama: (j['aciklama'] as String?) ?? '',
  );
}

class Bab {
  const Bab({
    required this.no,
    required this.ad,
    required this.arapcaAd,
    required this.ayetler,
    required this.hadisler,
  });

  final int? no;
  final String ad;
  final String arapcaAd;
  final List<KitapAyet> ayetler;
  final List<Hadis> hadisler;

  factory Bab.fromJson(Map<String, dynamic> j) => Bab(
    no: (j['no'] as num?)?.toInt(),
    ad: j['ad'] as String,
    arapcaAd: (j['arapcaAd'] as String?) ?? '',
    ayetler: [for (final a in (j['ayetler'] as List?) ?? const []) KitapAyet.fromJson(a as Map<String, dynamic>)],
    hadisler: [for (final h in j['hadisler'] as List) Hadis.fromJson(h as Map<String, dynamic>)],
  );
}

/// Bir kitabın içeriği (bablar).
class KitapIcerik {
  const KitapIcerik({required this.id, required this.bablar});

  final String id;
  final List<Bab> bablar;

  /// Tüm hadisler, kitap sırasıyla.
  List<Hadis> get hadisler => [for (final b in bablar) ...b.hadisler];

  static KitapIcerik coz(Map<String, dynamic> j) => KitapIcerik(
    id: j['id'] as String,
    bablar: [for (final b in j['bablar'] as List) Bab.fromJson(b as Map<String, dynamic>)],
  );
}

class KutuphaneVeri {
  KutuphaneVeri._();

  static Future<List<Kitap>>? _liste;
  static final Map<String, Future<KitapIcerik>> _icerik = {};

  static List<Kitap> kitaplariCoz(Map<String, dynamic> j) => [
    for (final k in j['kitaplar'] as List) Kitap.fromJson(k as Map<String, dynamic>),
  ];

  static Future<List<Kitap>> kitaplar() => _liste ??= rootBundle
      .loadString('assets/kutuphane/kitaplar.json')
      .then((s) => kitaplariCoz(jsonDecode(s) as Map<String, dynamic>))
      .catchError((Object e) {
        _liste = null; // hata önbellekte kalmasın, sonraki açılışta yeniden denensin
        throw e;
      });

  static Future<KitapIcerik> kitap(Kitap k) => _icerik[k.id] ??= rootBundle
      .loadString('assets/kutuphane/${k.dosya}')
      .then((s) => KitapIcerik.coz(jsonDecode(s) as Map<String, dynamic>))
      .catchError((Object e) {
        _icerik.remove(k.id);
        throw e;
      });
}
