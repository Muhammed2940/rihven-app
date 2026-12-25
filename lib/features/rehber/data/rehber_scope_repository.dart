import '../../../core/backend/backend_config.dart';
import '../../auth/models/user_model.dart';
import 'api_rehber_scope_repository.dart';
import 'firebase_rehber_scope_repository.dart';

/// Rehberin görebildiği kapsamın veri katmanı (bkz. [RehberScope] cephesi).
///
/// Arka plan servis isolate'inde (NotificationWatcher / SosWatcher) `configureBackends()`
/// çağrılmadığı için örnek ilk erişimde `BACKEND` / `BACKEND_API_FEATURES` ayarından seçilir
/// (`users` özelliği; sefer yöneticileri ve hacılar aynı arka uçtan okunur).
abstract class RehberScopeRepository {
  static RehberScopeRepository instance = BackendConfig.pick<RehberScopeRepository>(
    BackendFeature.users,
    firebase: FirebaseRehberScopeRepository.new,
    api: ApiRehberScopeRepository.new,
  );

  /// Rehberin atandığı sefer kimlikleri (tekil). Yalnız sabit kimlikli (`{tripId}_{uid}`)
  /// kayıtlar sayılır.
  Future<List<String>> tripIds(String uid, String agencyId);

  /// Seferdeki hacılar (Mekke ya da Medine ataması). Türe göre süzülmez.
  Future<List<UserModel>> tripGuests(String tripId, String agencyId);

  /// Kişi bazlı (`rehber_uid == uid`) atanmış hacılar.
  Future<List<UserModel>> directGuests(String uid, String agencyId);
}
