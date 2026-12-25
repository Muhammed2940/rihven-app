import 'dart:convert';
import 'dart:math' as math;

/// Harita sınırları (derece).
class MapBounds {
  final double minLat, minLon, maxLat, maxLon;
  const MapBounds(this.minLat, this.minLon, this.maxLat, this.maxLon);

  /// `[minLat, minLon, maxLat, maxLon]`
  static MapBounds? fromList(Object? v) {
    if (v is! List || v.length != 4) return null;
    final n = <double>[];
    for (final e in v) {
      if (e is! num || !e.isFinite) return null;
      n.add(e.toDouble());
    }
    if (n[0] >= n[2] || n[1] >= n[3]) return null;
    if (n[0] < -90 || n[2] > 90 || n[1] < -180 || n[3] > 180) return null;
    return MapBounds(n[0], n[1], n[2], n[3]);
  }

  List<double> toList() => [minLat, minLon, maxLat, maxLon];

  /// XYZ karosu ([z]/[x]/[y]) bu sınırlarla kesişiyor mu?
  bool intersectsTile(int z, int x, int y) {
    final n = math.pow(2, z).toDouble();
    final west = x / n * 360 - 180;
    final east = (x + 1) / n * 360 - 180;
    double lat(int ty) {
      final r = math.pi - 2 * math.pi * ty / n;
      return 180 / math.pi * math.atan((math.exp(r) - math.exp(-r)) / 2);
    }

    final north = lat(y);
    final south = lat(y + 1);
    return east >= minLon && west <= maxLon && north >= minLat && south <= maxLat;
  }
}

/// Manifest girdisi: sunucuda hazır duran bir harita paketi.
class OfflineMapPack {
  final String id;
  final Map<String, String> names; // dil -> ad ('' anahtarı düz metin)
  final int version;
  final int bytes;
  final String url;
  final String sha256;
  final MapBounds bounds;
  final int minZoom;
  final int maxZoom;
  final String attribution;

  const OfflineMapPack({
    required this.id,
    required this.names,
    required this.version,
    required this.bytes,
    required this.url,
    required this.sha256,
    required this.bounds,
    required this.minZoom,
    required this.maxZoom,
    required this.attribution,
  });

  static final _idRe = RegExp(r'^[a-z0-9][a-z0-9_-]{0,39}$');

  /// Geçersiz girdide null döner (manifestin geri kalanı yine kullanılır).
  static OfflineMapPack? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final version = raw['version'];
    final bytes = raw['bytes'];
    final url = raw['url'];
    final sha = raw['sha256'];
    final minZoom = raw['minZoom'];
    final maxZoom = raw['maxZoom'];
    final bounds = MapBounds.fromList(raw['bounds']);
    if (id is! String || !_idRe.hasMatch(id)) return null;
    if (version is! int || version < 1) return null;
    if (bytes is! int || bytes < 0) return null;
    if (url is! String || url.isEmpty) return null;
    if (sha is! String || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(sha)) return null;
    if (minZoom is! int || maxZoom is! int || minZoom < 0 || maxZoom > 22 || minZoom > maxZoom) return null;
    if (bounds == null) return null;

    final name = raw['name'];
    final names = <String, String>{};
    if (name is String) {
      names[''] = name;
    } else if (name is Map) {
      name.forEach((k, v) {
        if (k is String && v is String) names[k] = v;
      });
    }
    if (names.isEmpty) names[''] = id;
    final attr = raw['attribution'];
    return OfflineMapPack(
      id: id,
      names: names,
      version: version,
      bytes: bytes,
      url: url,
      sha256: sha.toLowerCase(),
      bounds: bounds,
      minZoom: minZoom,
      maxZoom: maxZoom,
      attribution: attr is String && attr.isNotEmpty ? attr : '© OpenStreetMap contributors',
    );
  }

  /// [lang] yoksa İngilizce, o da yoksa düz metin / ilk ad.
  String localizedName(String lang) => names[lang] ?? names['en'] ?? names[''] ?? names.values.first;

  /// Manifest gövdesini ayrıştırır. Biçim bozuksa [FormatException] fırlatır.
  static List<OfflineMapPack> parseManifest(String body) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      throw const FormatException('manifest json');
    }
    if (json is! Map || json['schema'] != 1 || json['packs'] is! List) {
      throw const FormatException('manifest schema');
    }
    return [
      for (final p in json['packs'] as List) OfflineMapPack.tryParse(p),
    ].whereType<OfflineMapPack>().toList();
  }
}

/// Cihaza kurulu paket bilgisi (`installed.json`).
class InstalledMapPack {
  final String id;
  final int version;
  final int bytes; // indirilen zip boyutu
  final int diskBytes; // açılmış karoların disk boyutu
  final DateTime installedAt;
  final MapBounds bounds;
  final int minZoom;
  final int maxZoom;
  final String attribution;

  const InstalledMapPack({
    required this.id,
    required this.version,
    required this.bytes,
    required this.diskBytes,
    required this.installedAt,
    required this.bounds,
    required this.minZoom,
    required this.maxZoom,
    required this.attribution,
  });

  Map<String, Object?> toJson() => {
        'id': id,
        'version': version,
        'bytes': bytes,
        'diskBytes': diskBytes,
        'installedAt': installedAt.toIso8601String(),
        'bounds': bounds.toList(),
        'minZoom': minZoom,
        'maxZoom': maxZoom,
        'attribution': attribution,
      };

  static InstalledMapPack? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final bounds = MapBounds.fromList(raw['bounds']);
    final id = raw['id'];
    final version = raw['version'];
    final minZoom = raw['minZoom'];
    final maxZoom = raw['maxZoom'];
    if (bounds == null || id is! String || !OfflineMapPack._idRe.hasMatch(id)) return null;
    if (version is! int || minZoom is! int || maxZoom is! int) return null;
    return InstalledMapPack(
      id: id,
      version: version,
      bytes: raw['bytes'] is int ? raw['bytes'] as int : 0,
      diskBytes: raw['diskBytes'] is int ? raw['diskBytes'] as int : 0,
      installedAt: DateTime.tryParse('${raw['installedAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
      bounds: bounds,
      minZoom: minZoom,
      maxZoom: maxZoom,
      attribution: raw['attribution'] is String ? raw['attribution'] as String : '© OpenStreetMap contributors',
    );
  }
}
