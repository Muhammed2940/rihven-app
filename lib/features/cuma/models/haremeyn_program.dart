import 'cuma_bilgisi.dart';

/// Haremeyn imam programı ve Cuma hutbeleri (kaynak: thegatetoharamain.com, WordPress API).
/// Site, Haremeyn Diyanet İşleri Başkanlığı'nın haftalık duyurusunu (Cumartesi) yayımlar.
enum Vakit { sabah, ogle, ikindi, aksam, yatsi }

class VakitImami {
  const VakitImami({required this.vakit, required this.imam, this.yedek = ''});

  final Vakit vakit;
  final String imam;
  final String yedek;

  factory VakitImami.fromJson(Map<String, dynamic> j) => VakitImami(
        vakit: Vakit.values.byName(j['v'] as String),
        imam: j['i'] as String? ?? '',
        yedek: j['y'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'v': vakit.name, 'i': imam, 'y': yedek};
}

/// Hutbe metninin bir bloğu: başlık (h), paragraf (p) ya da madde (li).
class HutbeBlok {
  const HutbeBlok(this.tur, this.metin);

  final String tur;
  final String metin;
}

class CumaHutbesi {
  const CumaHutbesi({
    required this.sehir,
    required this.tarih,
    required this.baslik,
    required this.ozet,
    required this.link,
    this.hatip = '',
    this.bloklar = const [],
  });

  final CumaSehir sehir;

  /// Hutbenin okunduğu Cuma (yerel tarih, saat 00:00).
  final DateTime tarih;
  final String baslik;
  final String ozet;
  final String link;
  final String hatip;

  /// Uygulama içinde okunacak tam metin (kaynak dili: İngilizce).
  final List<HutbeBlok> bloklar;

  /// Bu haftanın Cuma'sına mı ait?
  bool get buHafta => cumaAnahtari(tarih) == cumaAnahtari(buCuma());

  factory CumaHutbesi.fromJson(Map<String, dynamic> j) => CumaHutbesi(
        sehir: CumaSehir.values.byName(j['s'] as String),
        tarih: DateTime.parse(j['t'] as String),
        baslik: j['b'] as String? ?? '',
        ozet: j['o'] as String? ?? '',
        link: j['l'] as String? ?? '',
        hatip: j['h'] as String? ?? '',
        bloklar: [
          for (final b in (j['k'] as List? ?? const [])) HutbeBlok((b as List)[0] as String, b[1] as String),
        ],
      );

  Map<String, dynamic> toJson() =>
      {
        's': sehir.name,
        't': cumaAnahtari(tarih),
        'b': baslik,
        'o': ozet,
        'l': link,
        'h': hatip,
        'k': [for (final b in bloklar) [b.tur, b.metin]],
      };
}

class HaremeynProgram {
  const HaremeynProgram({
    required this.mekke,
    required this.medine,
    required this.hutbeler,
    required this.cekildi,
    this.baslangic,
    this.bitis,
    this.guncellendi,
  });

  final List<VakitImami> mekke;
  final List<VakitImami> medine;

  /// En yeni başta.
  final List<CumaHutbesi> hutbeler;

  /// Program haftası (Pazar–Cumartesi), sayfadaki metinden.
  final DateTime? baslangic;
  final DateTime? bitis;

  /// Kaynak sayfanın son güncellenme zamanı.
  final DateTime? guncellendi;

  /// Uygulamanın veriyi çektiği an.
  final DateTime cekildi;

  List<VakitImami> of(CumaSehir s) => s == CumaSehir.mekke ? mekke : medine;

  CumaHutbesi? sonHutbe(CumaSehir s) {
    for (final h in hutbeler) {
      if (h.sehir == s) return h;
    }
    return null;
  }

  factory HaremeynProgram.fromJson(Map<String, dynamic> j) {
    List<VakitImami> l(String k) =>
        [for (final x in (j[k] as List? ?? const [])) VakitImami.fromJson((x as Map).cast<String, dynamic>())];
    DateTime? d(String k) => j[k] == null ? null : DateTime.tryParse(j[k] as String);
    return HaremeynProgram(
      mekke: l('mekke'),
      medine: l('medine'),
      hutbeler: [
        for (final x in (j['hutbeler'] as List? ?? const [])) CumaHutbesi.fromJson((x as Map).cast<String, dynamic>()),
      ],
      baslangic: d('baslangic'),
      bitis: d('bitis'),
      guncellendi: d('guncellendi'),
      cekildi: d('cekildi') ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toJson() => {
        'mekke': [for (final v in mekke) v.toJson()],
        'medine': [for (final v in medine) v.toJson()],
        'hutbeler': [for (final h in hutbeler) h.toJson()],
        'baslangic': baslangic?.toIso8601String(),
        'bitis': bitis?.toIso8601String(),
        'guncellendi': guncellendi?.toIso8601String(),
        'cekildi': cekildi.toIso8601String(),
      };
}
