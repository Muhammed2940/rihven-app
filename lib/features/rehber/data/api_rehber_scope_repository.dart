import '../../../core/backend/api_client.dart';
import '../../auth/models/user_model.dart';
import 'rehber_scope.dart';
import 'rehber_scope_repository.dart';

/// [RehberScopeRepository]'nin PHP API uygulaması (API_SOZLESME §7.1, §7.4).
///
/// - `GET /v1/trip-managers?user_id=&agency_id=` : rehber yalnız kendi kayıtlarını görür.
/// - `GET /v1/users?agency_id=&trip_id=`         : Mekke ya da Medine seferi (tek istek).
/// - `GET /v1/users?agency_id=&rehber_uid=`      : kişi bazlı atananlar.
/// Rehber için sunucu zaten yalnız atandığı hacıları döner.
class ApiRehberScopeRepository implements RehberScopeRepository {
  ApiRehberScopeRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static const _limit = 5000;
  static const _dates = ['created_at', 'updated_at', 'kvkk_accepted_at', 'last_active_at'];

  static UserModel _user(Map<String, dynamic> m) {
    final out = Map<String, dynamic>.from(m);
    for (final k in _dates) {
      final v = out[k];
      if (v is String && v.isNotEmpty) out[k] = DateTime.tryParse(v)?.toLocal();
    }
    return UserModel.fromJson(out);
  }

  @override
  Future<List<String>> tripIds(String uid, String agencyId) async {
    final ids = <String>{};
    for (final m in await _api.getList('/trip-managers', query: {'user_id': uid, 'agency_id': agencyId})) {
      final trip = m['trip_id']?.toString() ?? '';
      final id = m['id']?.toString();
      if (trip.isEmpty || m['user_id']?.toString() != uid) continue;
      if (id != null && id.isNotEmpty && id != RehberScope.tripManagerDocId(trip, uid)) continue;
      ids.add(trip);
    }
    return ids.toList();
  }

  @override
  Future<List<UserModel>> tripGuests(String tripId, String agencyId) async =>
      (await _api.getList('/users', query: {'agency_id': agencyId, 'trip_id': tripId, 'limit': _limit}))
          .map(_user)
          // Sunucu süzgecine ek güvence: yalnız bu sefere atanmış olanlar.
          .where((u) => u.mekkeSeferiId == tripId || u.medineSeferiId == tripId)
          .toList();

  @override
  Future<List<UserModel>> directGuests(String uid, String agencyId) async => (await _api.getList(
    '/users',
    query: {'agency_id': agencyId, 'rehber_uid': uid, 'limit': _limit},
  )).map(_user).where((u) => u.rehberUid == uid).toList();
}
