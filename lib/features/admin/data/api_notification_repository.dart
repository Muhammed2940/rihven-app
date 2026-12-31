import '../../../core/backend/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../models/notification_model.dart';
import 'notification_repository.dart';

/// `GET/POST /v1/notifications`, `DELETE /v1/notifications/{id}` (API_SOZLESME §P2.2).
///
/// Görünürlük sunucuda süzülür (misafir: acente geneli + kendi seferleri + kendisine gelenler).
/// `POST` kaydı, push kuyruğunu ve `rt_events` olayını tek işlemde yazar; telefona bildirim P6'da
/// sunucudan gider.
class ApiNotificationRepository implements NotificationRepository {
  ApiNotificationRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  /// Sunucu sayfa sınırı.
  static const maxLimit = 100;

  static NotificationModel fromApi(Map<String, dynamic> j) => NotificationModel.fromMap(jsonStr(j['id']), {
    ...j,
    // Firestore'daki `user_token` alanının karşılığı: hedef kullanıcı.
    'user_token': j['target_user_id'],
    'created_at': jsonDate(j['created_at']),
  });

  Future<List<NotificationModel>> _list(Map<String, Object?> query, int limit) async {
    final j = await _api.get('/notifications', query: {...query, 'limit': limit.clamp(1, maxLimit)});
    return ApiClient.asList(j).map(fromApi).toList();
  }

  @override
  Future<List<NotificationModel>> getNotificationsByAgency(String agencyId, {int limit = 3, String? misafirUid}) =>
      _list({'agency_id': agencyId}, limit);

  @override
  Future<List<NotificationModel>> getNotificationsByTrips(
    String agencyId,
    Iterable<String> tripIds, {
    int limit = 50,
  }) async {
    final ids = tripIds.where((t) => t.isNotEmpty).toSet();
    if (ids.isEmpty) return [];
    return _list({'agency_id': agencyId, 'trip_id': ids.join(',')}, limit);
  }

  @override
  Future<List<NotificationModel>> getLastNotifications({int limit = 3}) => _list(const {}, limit);

  /// [userTokens] API'de hedef kullanıcı kimlikleridir (`target_user_ids`); boşsa acente/sefer geneli.
  @override
  Future<void> createNotifications({
    required String title,
    required String message,
    required String agencyId,
    List<String> userTokens = const [],
    String? tripId,
  }) async {
    await _api.post(
      '/notifications',
      body: {
        'agency_id': agencyId,
        'title': title,
        'message': message,
        if (tripId != null && tripId.isNotEmpty) 'trip_id': tripId,
        if (userTokens.isNotEmpty) 'target_user_ids': userTokens,
      },
    );
  }
}
