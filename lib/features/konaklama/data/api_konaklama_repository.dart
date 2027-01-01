import '../../../core/backend/api_client.dart';
import '../../../core/backend/session_store.dart';
import '../models/konaklama_model.dart';
import 'konaklama_repository.dart';

/// API: kendi kaydı `/v1/me/konaklama`, başkasınınki (süper admin, destek) `/v1/users/{uid}/konaklama`.
/// Sözleşme: `docs/gecis/ISTEKLER.md` U2. Yanıt `{"konaklama": {...} | null}`.
class ApiKonaklamaRepository implements KonaklamaRepository {
  ApiKonaklamaRepository({ApiClient? client, String? Function()? sessionUid})
    : _client = client,
      _sessionUid = sessionUid;

  final ApiClient? _client;
  final String? Function()? _sessionUid;

  ApiClient get _api => _client ?? ApiClient.instance;
  String? get _me => _sessionUid != null ? _sessionUid() : SessionStore.instance.uid;

  String _path(String uid) => uid == _me ? '/me/konaklama' : '/users/$uid/konaklama';

  @override
  Future<KonaklamaBilgisi?> getir(String uid) async {
    try {
      final k = (await _api.getMap(_path(uid)))['konaklama'];
      return k is Map ? KonaklamaBilgisi.fromJson(Map<String, dynamic>.from(k)) : null;
    } on ApiException catch (e) {
      // Kayıt yok ya da uç henüz sunucuda yok: cihaz kopyası kullanılır.
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<void> kaydet(String uid, KonaklamaBilgisi bilgi) =>
      _api.put('/me/konaklama', body: {'konaklama': bilgi.toJson()});

  @override
  Future<void> sil(String uid) async {
    try {
      await _api.delete('/me/konaklama');
    } on ApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }
}
