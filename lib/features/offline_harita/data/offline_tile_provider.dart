import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import 'offline_map_store.dart';

/// Önce indirilmiş harita paketine bakar; karo yoksa ağdan yükler.
/// İnternet de yoksa hata sessizce yutulur (karo boş kalır, harita çökmez).
class OfflineTileProvider extends TileProvider {
  OfflineTileProvider({Map<String, String>? headers, OfflineMapStore? store})
      : this._(headers ?? <String, String>{}, store ?? OfflineMapStore.instance);

  // Aynı başlık nesnesi paylaşılır; TileLayer User-Agent'ı buraya yazar ve ağ sağlayıcısı da görür.
  OfflineTileProvider._(Map<String, String> h, this._store)
      : _network = NetworkTileProvider(headers: h, silenceExceptions: true),
        super(headers: h);

  final OfflineMapStore _store;
  final NetworkTileProvider _network;

  @override
  bool get supportsCancelLoading => true;

  @override
  ImageProvider getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) {
    final File? local = _store.tileFile(coordinates.z, coordinates.x, coordinates.y);
    if (local != null) return FileImage(local);
    return _network.getImageWithCancelLoadingSupport(coordinates, options, cancelLoading);
  }

  @override
  Future<void> dispose() async {
    await _network.dispose();
    super.dispose();
  }
}
