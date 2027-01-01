import '../../../core/backend/backend_config.dart';
import '../models/konaklama_model.dart';
import 'api_konaklama_repository.dart';
import 'firestore_konaklama_repository.dart';

/// Bireysel konaklama bilgisinin veri erişimi.
///
/// API kipinde `/v1/me/konaklama` ([ApiKonaklamaRepository], `docs/gecis/ISTEKLER.md` U2), Firebase
/// kipinde `users/{uid}/konaklama/bilgi`. Kullanıcının cihazındaki kopya (KonaklamaProvider) her iki
/// kipte de çalışır.
abstract class KonaklamaRepository {
  static KonaklamaRepository instance = BackendConfig.pick<KonaklamaRepository>(
    BackendFeature.users,
    firebase: FirestoreKonaklamaRepository.new,
    api: ApiKonaklamaRepository.new,
  );

  /// Kayıt yoksa null.
  Future<KonaklamaBilgisi?> getir(String uid);

  Future<void> kaydet(String uid, KonaklamaBilgisi bilgi);

  Future<void> sil(String uid);
}
