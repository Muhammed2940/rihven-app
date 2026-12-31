import '../config/site_config.dart';

/// Çevrimdışı harita paketlerinin manifest adresi. Derleme sırasında
/// `--dart-define=OFFLINE_MAP_MANIFEST=https://...` ile değiştirilebilir.
///
/// Paketler yalnızca kendi sunucumuzdan indirilir; OSM karo sunucusundan (tile.openstreetmap.org)
/// toplu indirme OSM Tile Usage Policy gereği yapılmaz.
const String kOfflineMapManifestUrl = String.fromEnvironment(
  'OFFLINE_MAP_MANIFEST',
  defaultValue: '$kSiteUrl/maps/manifest.json',
);
