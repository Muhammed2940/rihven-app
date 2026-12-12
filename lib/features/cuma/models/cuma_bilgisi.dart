/// Cuma namazı bilgisi: Firestore `content/cuma` belgesi.
///
/// ```
/// content/cuma = {
///   mekke:  {tarih: '2026-12-11', imam, imam_ar, hutbe_baslik, hutbe_ozet, hutbe_url},
///   medine: {...},
///   updated_at: Timestamp,
/// }
/// ```
/// Yalnız süper admin yazar (firestore.rules: content → isSuper).
library;

enum CumaSehir { mekke, medine }

class CumaSehirBilgisi {
  const CumaSehirBilgisi({
    this.tarih = '',
    this.imam = '',
    this.imamAr = '',
    this.hutbeBaslik = '',
    this.hutbeOzet = '',
    this.hutbeUrl = '',
  });

  /// Bilginin ait olduğu Cuma (yyyy-MM-dd, Suudi tarihi).
  final String tarih;
  final String imam;
  final String imamAr;
  final String hutbeBaslik;
  final String hutbeOzet;
  final String hutbeUrl;

  bool get bos => imam.isEmpty && imamAr.isEmpty && hutbeBaslik.isEmpty && hutbeOzet.isEmpty;
  bool get hutbeVar => hutbeBaslik.isNotEmpty || hutbeOzet.isNotEmpty || hutbeUrl.isNotEmpty;

  /// Girilen tarih bu haftanın Cuma'sından önceyse bilgi eskidir.
  bool get eski => tarih.isNotEmpty && tarih.compareTo(cumaAnahtari(buCuma())) < 0;

  factory CumaSehirBilgisi.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const CumaSehirBilgisi();
    String s(String k) => (m[k] as String?)?.trim() ?? '';
    return CumaSehirBilgisi(
      tarih: s('tarih'),
      imam: s('imam'),
      imamAr: s('imam_ar'),
      hutbeBaslik: s('hutbe_baslik'),
      hutbeOzet: s('hutbe_ozet'),
      hutbeUrl: s('hutbe_url'),
    );
  }

  Map<String, dynamic> toMap() => {
        'tarih': tarih,
        'imam': imam,
        'imam_ar': imamAr,
        'hutbe_baslik': hutbeBaslik,
        'hutbe_ozet': hutbeOzet,
        'hutbe_url': hutbeUrl,
      };
}

class CumaBilgisi {
  const CumaBilgisi({this.mekke = const CumaSehirBilgisi(), this.medine = const CumaSehirBilgisi()});

  final CumaSehirBilgisi mekke;
  final CumaSehirBilgisi medine;

  CumaSehirBilgisi of(CumaSehir s) => s == CumaSehir.mekke ? mekke : medine;

  factory CumaBilgisi.fromMap(Map<String, dynamic>? m) => CumaBilgisi(
        mekke: CumaSehirBilgisi.fromMap((m?['mekke'] as Map?)?.cast<String, dynamic>()),
        medine: CumaSehirBilgisi.fromMap((m?['medine'] as Map?)?.cast<String, dynamic>()),
      );
}

/// Bu haftanın Cuma'sı (Suudi saati, UTC+3): bugün Cuma ise bugün, değilse gelecek Cuma.
DateTime buCuma([DateTime? simdi]) {
  final s = (simdi ?? DateTime.now()).toUtc().add(const Duration(hours: 3));
  final gun = (DateTime.friday - s.weekday + 7) % 7;
  return DateTime(s.year, s.month, s.day + gun);
}

String cumaAnahtari(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? cumaTarihi(String anahtar) => DateTime.tryParse(anahtar);
