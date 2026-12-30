import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/services/local_notification_service.dart';
import '../../../core/backend/backend_config.dart';
import '../../../core/utils/firestore_utils.dart';
import 'api_genel_bildirim_backend.dart';
import 'firestore_genel_bildirim_backend.dart';

/// Genel bildirimin türü (ekranda simge ve etiket).
enum GenelBildirimTuru {
  duyuru,
  guncelleme,
  degisiklik,
  bakim;

  static GenelBildirimTuru of(Object? v) =>
      GenelBildirimTuru.values.firstWhere((t) => t.name == v, orElse: () => GenelBildirimTuru.duyuru);
}

/// Uygulamanın (Rıhven merkezinin) bütün kullanıcılara gönderdiği bildirim: güncelleme,
/// değişiklik, bakım vb. Acente duyurularından (`notifications`) AYRI tutulur; ekranda aynı
/// Bildirimler sayfasında görünür.
class GenelBildirim {
  const GenelBildirim({
    required this.id,
    required this.title,
    required this.message,
    required this.tur,
    this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final GenelBildirimTuru tur;
  final DateTime? createdAt;

  factory GenelBildirim.fromMap(String id, Map<String, dynamic> d) => GenelBildirim(
    id: id,
    title: toStr(d['title'], ''),
    message: toStr(d['message'], ''),
    tur: GenelBildirimTuru.of(d['tur']),
    createdAt: toDateTime(d['created_at']),
  );
}

/// Genel bildirimlerin veri erişimi. Ekranlar yalnız bu arayüzü kullanır. Firestore ya da PHP API
/// (`/v1/genel-bildirimler`; sunucu ucu henüz yazılmadı, yokken liste boş döner).
abstract class GenelBildirimBackend {
  static GenelBildirimBackend instance = BackendConfig.usesApi(BackendFeature.notifications)
      ? ApiGenelBildirimBackend()
      : FirestoreGenelBildirimBackend();

  /// En yeni üstte.
  Future<List<GenelBildirim>> son({int limit = 30});

  /// Canlı liste (en yeni üstte).
  Stream<List<GenelBildirim>> izle({int limit = 5});

  /// Yalnız süper admin. Uygulaması kapalı olanlara push da gittiyse true.
  Future<bool> gonder({required String title, required String message, required GenelBildirimTuru tur});

  /// Yalnız süper admin.
  Future<void> sil(String id);
}

/// Sunucusuz genel bildirim: uygulama çalışırken `genel_bildirimler`i dinler, son görülenden
/// yeni olanları yerel bildirim olarak gösterir (acentedeki [NotificationWatcher] gibi).
/// Herkes için (bireysel, girişsiz, acenteli) ana isolate'te çalışır.
class GenelBildirimWatcher {
  GenelBildirimWatcher._();
  static final instance = GenelBildirimWatcher._();

  static const lastSeenKey = 'last_seen_genel_bildirim_ms';

  StreamSubscription<List<GenelBildirim>>? _sub;

  /// Yeni bildirim geldiğinde (rozetin yenilenmesi için).
  VoidCallback? onYeni;

  void start() {
    if (_sub != null) return;
    _sub = GenelBildirimBackend.instance.izle().listen(_onList, onError: (Object e) {
      debugPrint('GenelBildirimWatcher: $e');
    });
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  Future<void> _onList(List<GenelBildirim> all) async {
    try {
      final docs = [for (final b in all) if (b.createdAt != null) b];
      final p = await SharedPreferences.getInstance();
      final lastSeen = p.getInt(lastSeenKey);
      if (docs.isEmpty) {
        if (lastSeen == null) await p.setInt(lastSeenKey, DateTime.now().millisecondsSinceEpoch);
        return;
      }
      final newest = docs.map((b) => b.createdAt!.millisecondsSinceEpoch).reduce((a, b) => a > b ? a : b);
      // İlk açılış: eski bildirimler yerel bildirim yapılmaz.
      if (lastSeen == null) {
        await p.setInt(lastSeenKey, newest);
        return;
      }
      if (newest <= lastSeen) return;
      await p.setInt(lastSeenKey, newest);
      final fresh = docs.where((b) => b.createdAt!.millisecondsSinceEpoch > lastSeen).toList()
        ..sort((a, b) => a.createdAt!.compareTo(b.createdAt!));
      for (final b in fresh) {
        await LocalNotificationService.show(b.title, b.message, key: 'genel_${b.id}');
      }
      onYeni?.call();
    } catch (e) {
      debugPrint('GenelBildirimWatcher._onList: $e');
    }
  }
}
