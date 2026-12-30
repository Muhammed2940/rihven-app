import 'dart:async';

import '../../../core/backend/api_client.dart';
import 'genel_bildirim.dart';

/// `GET/POST /v1/genel-bildirimler`, `DELETE /v1/genel-bildirimler/{id}`.
///
/// Sunucu ucu henüz yazılmadı (server/umre-api'ye eklenecek: herkes okur, yalnız süper admin
/// yazar; gönderimde FCM `genel` topic'ine push). Uç yokken (404) liste boş döner, uygulama bozulmaz.
class ApiGenelBildirimBackend implements GenelBildirimBackend {
  ApiGenelBildirimBackend({ApiClient? client, this.yoklama = const Duration(seconds: 60)}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  /// Canlı liste için yoklama aralığı (gerçek zaman kanalı gelene kadar).
  final Duration yoklama;

  @override
  Future<List<GenelBildirim>> son({int limit = 30}) async {
    try {
      final l = await _api.getList('/genel-bildirimler', query: {'limit': limit}, auth: false);
      return [for (final j in l) GenelBildirim.fromMap('${j['id'] ?? ''}', j)];
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
  }

  @override
  Stream<List<GenelBildirim>> izle({int limit = 5}) async* {
    while (true) {
      try {
        yield await son(limit: limit);
      } catch (_) {
        // Bağlantı yok: bir sonraki yoklamada yine denenir.
      }
      await Future<void>.delayed(yoklama);
    }
  }

  @override
  Future<bool> gonder({required String title, required String message, required GenelBildirimTuru tur}) async {
    // Push'u sunucu gönderir (FCM `genel` konusu).
    await _api.post('/genel-bildirimler', body: {'title': title, 'message': message, 'tur': tur.name});
    return true;
  }

  @override
  Future<void> sil(String id) => _api.delete('/genel-bildirimler/${Uri.encodeComponent(id)}');
}
