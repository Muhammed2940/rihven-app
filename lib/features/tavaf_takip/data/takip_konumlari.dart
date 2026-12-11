import 'dart:math' as math;

/// Enlem/boylam çifti (derece).
class GeoNokta {
  const GeoNokta(this.lat, this.lon);

  final double lat;
  final double lon;

  @override
  String toString() => 'GeoNokta($lat, $lon)';
}

/// Düzlem nokta (metre). x doğu, y kuzey.
class Vec2 {
  const Vec2(this.x, this.y);

  final double x;
  final double y;

  static const sifir = Vec2(0, 0);

  Vec2 operator +(Vec2 o) => Vec2(x + o.x, y + o.y);
  Vec2 operator -(Vec2 o) => Vec2(x - o.x, y - o.y);
  Vec2 operator *(double k) => Vec2(x * k, y * k);
  double dot(Vec2 o) => x * o.x + y * o.y;
  double get uzunluk => math.sqrt(x * x + y * y);
  Vec2 get birim {
    final l = uzunluk;
    return l == 0 ? this : Vec2(x / l, y / l);
  }

  /// Saat yönünün tersine 90° döndürülmüş hali.
  Vec2 get sol => Vec2(-y, x);

  double mesafe(Vec2 o) => (this - o).uzunluk;

  static Vec2 lerp(Vec2 a, Vec2 b, double t) => Vec2(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);

  @override
  String toString() => 'Vec2(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)})';
}

/// Küçük alanlar için eşdikdörtgen (equirectangular) yerel çerçeve.
/// Harem birkaç yüz metre olduğundan hata santimetre düzeyindedir.
class YerelCerceve {
  YerelCerceve(this.orijin)
      : mLat = _metrePerDereceEnlem(orijin.lat),
        mLon = _metrePerDereceBoylam(orijin.lat);

  final GeoNokta orijin;

  /// Bir derece enlemin / boylamın metre karşılığı (WGS84 yaklaşık seri).
  final double mLat;
  final double mLon;

  static double _metrePerDereceEnlem(double latDeg) {
    final f = latDeg * math.pi / 180;
    return 111132.954 - 559.822 * math.cos(2 * f) + 1.175 * math.cos(4 * f);
  }

  static double _metrePerDereceBoylam(double latDeg) {
    final f = latDeg * math.pi / 180;
    return 111412.84 * math.cos(f) - 93.5 * math.cos(3 * f) + 0.118 * math.cos(5 * f);
  }

  Vec2 yerel(GeoNokta p) => Vec2((p.lon - orijin.lon) * mLon, (p.lat - orijin.lat) * mLat);

  GeoNokta geo(Vec2 v) => GeoNokta(orijin.lat + v.y / mLat, orijin.lon + v.x / mLon);
}

/// Mescid-i Haram koordinatları.
///
/// Kaynak: OpenStreetMap (© OpenStreetMap katkıcıları, ODbL), Aralık 2026 sorgusu:
/// - Kâbe: way 103914569 (köşeler), Hacerü'l-Esved: node 1199442721
/// - Hicr-i İsmail: way 315911894, Makam-ı İbrahim: way 473301379
/// - Tavaf başlangıç çizgisi: way 671147142 (Hacerü'l-Esved hizasındaki yeşil ışığa uzanır)
/// - Safa: node 4589923995, Merve: node 4589923996 (Mes'a: way 584203412)
/// Safa–Merve arası bu noktalarla ~375 m çıkar; Saudipedia'daki "Mes'a 375 m" değeriyle uyumlu.
class HaremKonumlari {
  HaremKonumlari._();

  /// Kâbe merkezi: OSM köşelerinin ortalaması (görevde verilen 21.422487, 39.826206'ya ~4 m).
  static const kabeMerkezi = GeoNokta(21.422517, 39.8261825);

  /// Kâbe köşeleri, tavaf sırasıyla (yukarıdan bakınca saat yönünün tersine).
  static const hacerulEsved = GeoNokta(21.4224985, 39.8262546); // doğu köşesi
  static const ruknIraki = GeoNokta(21.4225861, 39.8261922); // kuzey köşesi
  static const ruknSami = GeoNokta(21.4225371, 39.8261095); // batı köşesi
  static const ruknYemani = GeoNokta(21.4224468, 39.8261735); // güney köşesi

  /// Kâbe kapısı (OSM'de kapının Hacerü'l-Esved tarafındaki ucu).
  static const kabeKapisi = GeoNokta(21.4225173, 39.8262411);

  static const makamIbrahim = GeoNokta(21.4225789, 39.8263055);

  /// Hicr-i İsmail duvarının en dış noktası (yay tepe noktası).
  static const hicrDisNokta = GeoNokta(21.4226474, 39.8261214);

  /// Tavaf başlangıç çizgisinin dış ucu (Hacerü'l-Esved karşısındaki yeşil ışık).
  static const baslangicIsigi = GeoNokta(21.4222904, 39.8268401);

  static const safa = GeoNokta(21.4217996, 39.8274307);
  static const merve = GeoNokta(21.4251754, 39.8271276);

  /// Yeşil ışıklar (Mîleyn-i Ahdarayn): Safa'dan uzaklık (metre).
  ///
  /// Kesin ölçü yayımlanmış değil. Islamweb hervele bölümünü ~55 m verir; bölüm
  /// Mes'a'nın ortasının Safa tarafındadır. Değerler YAKLAŞIKTIR, sahada doğrulanmalı.
  static const yesilIsikBasMetre = 130.0;
  static const yesilIsikSonMetre = 185.0;

  /// Kâbe yüksekliği (yaklaşık 13,1 m).
  static const kabeYuksekligi = 13.1;
}

/// Tüm hesaplar Kâbe merkezli tek yerel çerçevede yapılır.
final haremCercevesi = YerelCerceve(HaremKonumlari.kabeMerkezi);

/// Yerel çerçevede hazır geometri (metre).
class HaremGeometrisi {
  HaremGeometrisi._(YerelCerceve c)
      : merkez = c.yerel(HaremKonumlari.kabeMerkezi),
        hacer = c.yerel(HaremKonumlari.hacerulEsved),
        iraki = c.yerel(HaremKonumlari.ruknIraki),
        sami = c.yerel(HaremKonumlari.ruknSami),
        yemani = c.yerel(HaremKonumlari.ruknYemani),
        kapi = c.yerel(HaremKonumlari.kabeKapisi),
        makam = c.yerel(HaremKonumlari.makamIbrahim),
        hicrDis = c.yerel(HaremKonumlari.hicrDisNokta),
        baslangicIsigi = c.yerel(HaremKonumlari.baslangicIsigi),
        safa = c.yerel(HaremKonumlari.safa),
        merve = c.yerel(HaremKonumlari.merve);

  static final HaremGeometrisi varsayilan = HaremGeometrisi._(haremCercevesi);

  final Vec2 merkez;
  final Vec2 hacer;
  final Vec2 iraki;
  final Vec2 sami;
  final Vec2 yemani;
  final Vec2 kapi;
  final Vec2 makam;
  final Vec2 hicrDis;
  final Vec2 baslangicIsigi;
  final Vec2 safa;
  final Vec2 merve;

  /// Kâbe köşeleri tavaf sırasıyla: Hacer, Irâkî, Şâmî, Yemânî.
  List<Vec2> get kabeKoseleri => [hacer, iraki, sami, yemani];

  double get mesaUzunlugu => safa.mesafe(merve);
  Vec2 get mesaEkseni => (merve - safa).birim;
}
