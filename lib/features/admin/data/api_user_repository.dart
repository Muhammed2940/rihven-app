import '../../../core/backend/api_client.dart';
import '../../auth/data/user_repository.dart';
import '../../auth/models/user_model.dart';
import 'api_data_utils.dart';

/// Kullanıcı yönetimi: [UserRepository]'nin PHP API uygulaması (`/v1/users`, API_SOZLESME §7.1).
///
/// Hesap `POST /v1/admin/accounts` ile sunucuda TAM oluşur ([AuthAccountService.createApiAccount]);
/// [createOrUpdateUser] burada var olan kaydı düzenler. Yetki sunucuda; izinsiz alan 403/400 döner.
class ApiUserRepository implements UserRepository {
  ApiUserRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static const _dates = ['created_at', 'updated_at', 'kvkk_accepted_at', 'last_active_at'];
  static UserModel _model(Map<String, dynamic> m) => UserModel.fromJson(ApiData.localDates(m, _dates));

  /// Sunucunun kabul ettiği alanlar (PATCH). Push jetonu `push_devices` (P6), konum ayrı uçlarda.
  static const patchable = {
    'user_name', 'user_tel', 'user_tc', 'user_type', 'cinsiyet', 'dogum_tarihi', 'agency_id', 'rehber_uid',
    'mekke_seferi_id', 'medine_seferi_id', 'mekke_otel_id', 'medine_otel_id', 'mekke_oda_id', 'medine_oda_id',
    'email', 'account_kind', 'disabled', 'location_consent', 'last_active_at',
  };

  static Map<String, dynamic> _filter(Map<String, dynamic> fields) => {
    for (final e in fields.entries)
      if (patchable.contains(e.key))
        e.key: e.key == 'last_active_at' ? true : ApiData.jsonValue(e.value),
  };

  String _path(String id) => '/users/${ApiData.seg(id)}';

  @override
  Future<UserModel?> getUserById(String id) =>
      ApiData.orNull(() async => _model(ApiData.obj(await _api.get(_path(id)), 'user')));

  @override
  Future<UserModel?> getUserByTc(String tc, {String? agencyId}) async {
    if (tc.trim().isEmpty) return null;
    final l = await _api.getList('/users', query: {'tc': tc.trim(), 'agency_id': agencyId, 'limit': 1});
    return l.isEmpty ? null : _model(l.first);
  }

  @override
  Future<List<UserModel>> getAllUsers() async => (await _api.getList('/users', query: {'limit': 5000})).map(_model).toList();

  @override
  Future<List<UserModel>> getUsersByAgency(String agencyId) async =>
      (await _api.getList('/users', query: {'agency_id': agencyId, 'limit': 5000})).map(_model).toList();

  @override
  Future<String> createOrUpdateUser(UserModel user, {bool? isNew}) async {
    if (user.id.isEmpty) {
      // API'de kayıt yalnız /admin/accounts ile açılır (uid sunucuda üretilir).
      throw const ApiException('invalid_request', serverMessage: 'Hesap önce /admin/accounts ile açılmalı.');
    }
    final j = user.toJson();
    final body = _filter({
      for (final k in const ['user_name', 'user_tel', 'user_tc', 'cinsiyet', 'dogum_tarihi']) k: j[k],
      // Tür/acente yalnız değiştiyse gönderilsin (aynı değer de sorun değil, ama yetki dalını gereksiz açmasın).
      if (isNew != true) ...{
        'user_type': j['user_type'],
        if (user.rehberUid != null) 'rehber_uid': user.rehberUid,
        for (final k in const ['mekke_seferi_id', 'medine_seferi_id', 'mekke_otel_id', 'medine_otel_id', 'mekke_oda_id', 'medine_oda_id'])
          k: j[k],
      },
    });
    await _api.patch(_path(user.id), body: body);
    return user.id;
  }

  @override
  Future<void> updateUserFields(String userId, Map<String, dynamic> fields) async {
    final body = _filter(fields);
    if (body.isEmpty) return;
    await _api.patch(_path(userId), body: body);
  }

  @override
  Future<void> clearUserFields(String userId, Iterable<String> keys) =>
      updateUserFields(userId, {for (final k in keys) k: null});

  @override
  Future<void> updateUserAssignments(
    String userId, {
    required String city,
    String? tripId,
    String? hotelId,
    String? roomId,
  }) {
    final p = city == 'Mekke' ? 'mekke' : 'medine';
    return _api.patch(_path(userId), body: {
      '${p}_seferi_id': tripId,
      '${p}_otel_id': hotelId,
      '${p}_oda_id': roomId,
    });
  }

  @override
  Future<void> deleteUser(String userId) => _api.delete(_path(userId));

  /// Push jetonu API'de `POST /v1/push/devices` (P6); burada yok sayılır.
  @override
  Future<void> updateUserFcmToken(String userId, String token) async {}

  @override
  Future<void> logoutUserFcmToken(String userId) async {}

  // ---------------------------------------------------------------- API'ye özgü

  /// Bireysel kullanıcıyı acenteden ayırır (`POST /users/{id}/unlink`; kendisi için `/me/leave-agency`).
  Future<UserModel> unlink(String userId) async => _model(ApiData.obj(await _api.post('${_path(userId)}/unlink'), 'user'));
}
