import 'firebase_content_repository.dart';

/// Genel içerik belgeleri: Firestore `content/{path}`, API `GET/PUT /v1/content/{path}`
/// (API_SOZLESME §P2.6). Okuma oturumlu herkes, yazma süper admin. Kullanılan belgeler:
/// `cuma` (Cuma namazı bilgisi), `canli` (Haremeyn canlı yayın ayarı).
abstract class ContentRepository {
  static ContentRepository instance = FirebaseContentRepository();

  /// Belge verisi; yoksa null.
  Future<Map<String, dynamic>?> get(String path);

  /// Canlı izleme: ilk değer hemen, sonra her değişiklikte.
  Stream<Map<String, dynamic>?> watch(String path);

  /// Üst düzey alanları birleştirerek yazar (Firestore `SetOptions(merge: true)`).
  Future<void> merge(String path, Map<String, dynamic> data);
}
