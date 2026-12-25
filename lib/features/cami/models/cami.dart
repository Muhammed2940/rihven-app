import 'package:cloud_firestore/cloud_firestore.dart';

/// OpenStreetMap'teki bir cami/mescit (amenity=place_of_worship, religion=muslim).
class Cami {
  const Cami({
    required this.id,
    required this.ad,
    required this.lat,
    required this.lng,
    required this.tags,
    this.mesafe = 0,
  });

  /// "node_123" / "way_456" (Firestore belge kimliği olarak da kullanılır).
  final String id;
  final String ad;
  final double lat;
  final double lng;
  final Map<String, String> tags;

  /// Kullanıcıya uzaklık (metre).
  final double mesafe;

  Cami copyWith({double? mesafe}) =>
      Cami(id: id, ad: ad, lat: lat, lng: lng, tags: tags, mesafe: mesafe ?? this.mesafe);

  String? tag(String k) {
    final v = tags[k];
    return v == null || v.trim().isEmpty ? null : v.trim();
  }

  /// Adres satırı: sokak + no, mahalle, ilçe, il (OSM'de ne varsa).
  String? get adres {
    final sokak = [tag('addr:street'), tag('addr:housenumber')].whereType<String>().join(' ');
    final parts = <String>[
      if (sokak.isNotEmpty) sokak,
      ?tag('addr:neighbourhood') ?? tag('addr:suburb'),
      ?tag('addr:district'),
      ?tag('addr:city') ?? tag('addr:province'),
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// "yes" / "no" / "limited" gibi OSM evet-hayır alanı.
  bool? evetMi(String k) {
    final v = tag(k);
    if (v == null) return null;
    if (v == 'no') return false;
    return true;
  }
}

enum TesisTuru { otopark, kutuphane, kuranKursu, genclikMerkezi, vakifDernek, tuvalet, cesme }

/// Caminin çevresinde OSM'de kayıtlı bir tesis.
class CamiTesis {
  const CamiTesis({
    required this.tur,
    required this.ad,
    required this.lat,
    required this.lng,
    required this.mesafe,
    this.ek,
  });
  final TesisTuru tur;
  final String? ad;
  final double lat;
  final double lng;

  /// Camiye uzaklık (metre).
  final double mesafe;

  /// Kısa ek bilgi (ör. otopark: "Ücretsiz • 120 araç").
  final String? ek;
}

/// Topluluk/yönetici tarafından girilen, OSM'de olmayan cami bilgileri
/// (`cami_bilgileri/{camiId}`).
class CamiBilgisi {
  const CamiBilgisi({
    this.vakifAdi = '',
    this.vakifTelefon = '',
    this.vakifIban = '',
    this.vakifWeb = '',
    this.otoparkBilgi = '',
    this.kuranKursuBilgi = '',
    this.genclikBilgi = '',
    this.kutuphaneBilgi = '',
    this.aciklama = '',
    this.ozellikler = const {},
    this.guncellendi,
  });

  final String vakifAdi;
  final String vakifTelefon;
  final String vakifIban;
  final String vakifWeb;
  final String otoparkBilgi;
  final String kuranKursuBilgi;
  final String genclikBilgi;
  final String kutuphaneBilgi;
  final String aciklama;

  /// [ozellikAnahtarlari] içindeki anahtarlar → var/yok.
  final Map<String, bool> ozellikler;
  final DateTime? guncellendi;

  static const ozellikAnahtarlari = [
    'kadin_bolumu',
    'abdesthane',
    'engelli_erisim',
    'otopark',
    'kuran_kursu',
    'genclik_merkezi',
    'kutuphane',
    'cocuk_alani',
    'klima',
    'gasilhane',
  ];

  bool get bos =>
      vakifAdi.isEmpty &&
      vakifTelefon.isEmpty &&
      vakifIban.isEmpty &&
      vakifWeb.isEmpty &&
      otoparkBilgi.isEmpty &&
      kuranKursuBilgi.isEmpty &&
      genclikBilgi.isEmpty &&
      kutuphaneBilgi.isEmpty &&
      aciklama.isEmpty &&
      ozellikler.isEmpty;

  factory CamiBilgisi.fromMap(Map<String, dynamic> d) {
    String s(String k) => (d[k] is String) ? (d[k] as String).trim() : '';
    final oz = <String, bool>{};
    final raw = d['ozellikler'];
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is bool && ozellikAnahtarlari.contains(k)) oz['$k'] = v;
      });
    }
    final t = d['updated_at'] ?? d['created_at'];
    return CamiBilgisi(
      vakifAdi: s('vakif_adi'),
      vakifTelefon: s('vakif_telefon'),
      vakifIban: s('vakif_iban'),
      vakifWeb: s('vakif_web'),
      otoparkBilgi: s('otopark_bilgi'),
      kuranKursuBilgi: s('kuran_kursu_bilgi'),
      genclikBilgi: s('genclik_bilgi'),
      kutuphaneBilgi: s('kutuphane_bilgi'),
      aciklama: s('aciklama'),
      ozellikler: oz,
      // Firestore Timestamp ya da API'nin ISO-8601 metni.
      guncellendi: t is Timestamp ? t.toDate() : (t is String ? DateTime.tryParse(t)?.toLocal() : (t is DateTime ? t : null)),
    );
  }

  /// Firestore'a yazılan alanlar (zaman damgası ve kimlik hariç).
  Map<String, dynamic> toMap() => {
    'vakif_adi': vakifAdi,
    'vakif_telefon': vakifTelefon,
    'vakif_iban': vakifIban,
    'vakif_web': vakifWeb,
    'otopark_bilgi': otoparkBilgi,
    'kuran_kursu_bilgi': kuranKursuBilgi,
    'genclik_bilgi': genclikBilgi,
    'kutuphane_bilgi': kutuphaneBilgi,
    'aciklama': aciklama,
    'ozellikler': ozellikler,
  };
}

/// Kullanıcının gönderdiği, yönetici onayı bekleyen öneri (`cami_bilgi_onerileri`).
class CamiOnerisi {
  const CamiOnerisi({required this.id, required this.uid, required this.bilgi, this.gonderen = ''});
  final String id;
  final String uid;
  final String gonderen;
  final CamiBilgisi bilgi;
}
