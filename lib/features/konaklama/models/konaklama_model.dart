import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// Bireysel (acentesiz) kullanıcının kendi girdiği profil ve konaklama bilgileri.
/// Firestore: `users/{uid}/konaklama/bilgi`. Kimlik/pasaport numarası TUTULMAZ (KVKK).
/// Alanlar ve uzunluk sınırları firestore.rules ile birebir aynıdır.
@immutable
class KonaklamaBilgisi {
  const KonaklamaBilgisi({
    this.telefon = '',
    this.sehir = '',
    this.ulke = '',
    this.acilAd = '',
    this.acilTelefon = '',
    this.gidis,
    this.donus,
    this.mekke = const SehirKonaklama(),
    this.medine = const SehirKonaklama(),
  });

  static const telefonMax = 20;
  static const sehirMax = 60;
  static const kisiAdMax = 60;
  static const otelAdMax = 80;
  static const adresMax = 200;
  static const odaMax = 10;

  final String telefon;
  final String sehir;
  final String ulke;

  /// Acil durumda aranacak kişi.
  final String acilAd;
  final String acilTelefon;

  /// Seyahat tarihleri (yalnız gün).
  final DateTime? gidis;
  final DateTime? donus;

  final SehirKonaklama mekke;
  final SehirKonaklama medine;

  bool get bos =>
      [telefon, sehir, ulke, acilAd, acilTelefon].every((s) => s.isEmpty) &&
      gidis == null &&
      donus == null &&
      mekke.bos &&
      medine.bos;

  factory KonaklamaBilgisi.fromJson(Object? j) {
    if (j is! Map) return const KonaklamaBilgisi();
    return KonaklamaBilgisi(
      telefon: _s(j['telefon']),
      sehir: _s(j['sehir']),
      ulke: _s(j['ulke']),
      acilAd: _s(j['acil_ad']),
      acilTelefon: _s(j['acil_telefon']),
      gidis: _d(j['gidis']),
      donus: _d(j['donus']),
      mekke: SehirKonaklama.fromJson(j['mekke']),
      medine: SehirKonaklama.fromJson(j['medine']),
    );
  }

  Map<String, dynamic> toJson() => {
    'telefon': telefon,
    'sehir': sehir,
    'ulke': ulke,
    'acil_ad': acilAd,
    'acil_telefon': acilTelefon,
    'gidis': gunMetni(gidis),
    'donus': gunMetni(donus),
    'mekke': mekke.toJson(),
    'medine': medine.toJson(),
  };

  /// `yyyy-MM-dd`; tarih yoksa boş metin. Saat dilimi kayması olmasın diye metin saklanır.
  static String gunMetni(DateTime? d) => d == null
      ? ''
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _s(Object? v) => v is String ? v : '';
  static DateTime? _d(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
}

/// Bir şehirdeki (Mekke ya da Medine) otel.
@immutable
class SehirKonaklama {
  const SehirKonaklama({
    this.ad = '',
    this.adres = '',
    this.telefon = '',
    this.oda = '',
    this.konum,
    this.giris,
    this.cikis,
  });

  final String ad;
  final String adres;
  final String telefon;
  final String oda;
  final LatLng? konum;
  final DateTime? giris;
  final DateTime? cikis;

  bool get bos =>
      ad.isEmpty && adres.isEmpty && telefon.isEmpty && oda.isEmpty && konum == null && giris == null && cikis == null;

  factory SehirKonaklama.fromJson(Object? j) {
    if (j is! Map) return const SehirKonaklama();
    final lat = j['lat'], lng = j['lng'];
    return SehirKonaklama(
      ad: KonaklamaBilgisi._s(j['ad']),
      adres: KonaklamaBilgisi._s(j['adres']),
      telefon: KonaklamaBilgisi._s(j['telefon']),
      oda: KonaklamaBilgisi._s(j['oda']),
      konum: lat is num && lng is num ? LatLng(lat.toDouble(), lng.toDouble()) : null,
      giris: KonaklamaBilgisi._d(j['giris']),
      cikis: KonaklamaBilgisi._d(j['cikis']),
    );
  }

  Map<String, dynamic> toJson() => {
    'ad': ad,
    'adres': adres,
    'telefon': telefon,
    'oda': oda,
    'lat': konum?.latitude,
    'lng': konum?.longitude,
    'giris': KonaklamaBilgisi.gunMetni(giris),
    'cikis': KonaklamaBilgisi.gunMetni(cikis),
  };
}
