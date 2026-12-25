/// Mesajlaşma modelleri (arka uçtan bağımsız). Firestore dönüşümü `firestore_mesaj_backend.dart`,
/// API (`/v1/sohbetler`) dönüşümü [Sohbet.fromApi] / [Mesaj.fromApi].
library;

/// Sohbet türü: acente grubu, acente içi birebir ya da arkadaş (acenteden bağımsız).
enum SohbetTuru { grup, dm, arkadas }

SohbetTuru sohbetTuruOf(Object? v) => switch (v) {
  'dm' => SohbetTuru.dm,
  'arkadas' => SohbetTuru.arkadas,
  _ => SohbetTuru.grup,
};

DateTime? _zaman(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Sohbet.
///
/// - Grup: `ag_<acenteId>`; acentedeki herkes okur ve yazar.
/// - Birebir: `dm_<küçükUid>_<büyükUid>`; yalnız iki üye; ikisi de aynı acentede.
/// - Arkadaş: `ar_<küçükUid>_<büyükUid>`; yalnız iki üye; acente alanı yoktur.
/// Okundu bilgisi [okundu] haritasında (uid → son okuma zamanı).
class Sohbet {
  const Sohbet({
    required this.id,
    required this.tur,
    required this.agencyId,
    required this.uyeler,
    required this.adlar,
    required this.sonMetin,
    required this.sonGonderen,
    required this.guncellendi,
    required this.okundu,
    this.okunmamisSayi,
    this.yazilabilir = true,
  });

  final String id;
  final SohbetTuru tur;
  final String agencyId;
  final List<String> uyeler;
  final Map<String, String> adlar;
  final String sonMetin;
  final String sonGonderen;
  final DateTime? guncellendi;
  final Map<String, DateTime> okundu;

  /// Sunucunun saydığı okunmamış mesaj (API; Firestore'da null).
  final int? okunmamisSayi;

  /// Yeni mesaj yazılabilir mi (arkadaş sohbetinde arkadaşlık sürüyor mu; API).
  final bool yazilabilir;

  bool get grup => tur == SohbetTuru.grup;

  /// Birebirde karşı tarafın uid'i.
  String digeri(String ben) => uyeler.firstWhere((u) => u != ben, orElse: () => '');

  String baslik(String ben, String grupAdi) => grup ? grupAdi : (adlar[digeri(ben)] ?? '');

  bool okunmadi(String ben) {
    final n = okunmamisSayi;
    if (n != null) return n > 0 && sonGonderen != ben;
    final g = guncellendi;
    if (g == null || sonGonderen == ben || sonGonderen.isEmpty) return false;
    final o = okundu[ben];
    return o == null || o.isBefore(g);
  }

  /// `GET /v1/sohbetler` öğesi (API_SOZLESME §P4.2).
  factory Sohbet.fromApi(Map<String, dynamic> j) {
    final son = j['son_mesaj'] is Map ? j['son_mesaj'] as Map : const {};
    final ok = <String, DateTime>{};
    final rawOk = j['okundu'];
    if (rawOk is Map) {
      rawOk.forEach((k, v) {
        final z = _zaman(v);
        if (z != null) ok['$k'] = z;
      });
    }
    final n = j['okunmamis'];
    return Sohbet(
      id: '${j['id'] ?? ''}',
      tur: sohbetTuruOf(j['tur']),
      agencyId: '${j['agency_id'] ?? ''}',
      uyeler: [for (final u in (j['uyeler'] as List? ?? const [])) '$u'],
      adlar: {for (final e in ((j['adlar'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      sonMetin: '${son['metin'] ?? ''}',
      sonGonderen: '${son['gonderen'] ?? ''}',
      guncellendi: _zaman(j['guncellendi']),
      okundu: ok,
      okunmamisSayi: n is num ? n.toInt() : null,
      yazilabilir: j['yazilabilir'] != false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Sohbet &&
      other.id == id &&
      other.sonMetin == sonMetin &&
      other.sonGonderen == sonGonderen &&
      other.guncellendi == guncellendi &&
      other.okunmamisSayi == okunmamisSayi &&
      other.yazilabilir == yazilabilir &&
      _mapEq(other.okundu, okundu) &&
      _mapEq(other.adlar, adlar);

  @override
  int get hashCode => Object.hash(id, sonMetin, guncellendi, okunmamisSayi);
}

bool _mapEq<K, V>(Map<K, V> a, Map<K, V> b) => a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// Sohbet mesajı.
class Mesaj {
  const Mesaj({
    required this.id,
    required this.gonderen,
    required this.gonderenAd,
    required this.tur,
    required this.metin,
    this.lat,
    this.lng,
    this.zaman,
    this.seq,
  });

  final String id;
  final String gonderen;
  final String gonderenAd;

  /// 'yazi' ya da 'konum'.
  final String tur;
  final String metin;
  final double? lat;
  final double? lng;
  final DateTime? zaman;

  /// Sunucu sıra numarası (API; Firestore'da null).
  final int? seq;

  bool get konum => tur == 'konum' && lat != null && lng != null;

  factory Mesaj.fromApi(Map<String, dynamic> j) => Mesaj(
    id: '${j['id'] ?? ''}',
    gonderen: '${j['gonderen'] ?? ''}',
    gonderenAd: '${j['gonderen_ad'] ?? ''}',
    tur: '${j['tur'] ?? 'yazi'}',
    metin: '${j['metin'] ?? ''}',
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
    zaman: _zaman(j['zaman']),
    seq: (j['seq'] as num?)?.toInt(),
  );
}
