import '../../../core/backend/backend_config.dart';
import '../models/konaklama_model.dart';
import 'firestore_konaklama_repository.dart';

/// Bireysel konaklama bilgisinin veri erişimi.
///
/// TODO: PHP API ucu henüz yok; API kipinde de Firestore uygulaması seçilir ([BackendConfig.pick]).
/// Kullanıcının cihazındaki kopya (KonaklamaProvider) her iki kipte de çalışır.
abstract class KonaklamaRepository {
  static KonaklamaRepository instance = BackendConfig.pick<KonaklamaRepository>(
    BackendFeature.users,
    firebase: FirestoreKonaklamaRepository.new,
  );

  /// Kayıt yoksa null.
  Future<KonaklamaBilgisi?> getir(String uid);

  Future<void> kaydet(String uid, KonaklamaBilgisi bilgi);

  Future<void> sil(String uid);
}
