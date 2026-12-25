import 'firebase_paket_repository.dart';

/// Paket fiyat/metin belgeleri: Firestore `paketler`, API `GET /v1/public/paketler`
/// (API_SOZLESME §P2.6; herkes okur, süper admin yazar). Belge yoksa istemci uygulama metnine düşer.
abstract class PaketRepository {
  static PaketRepository instance = FirebasePaketRepository();

  /// Canlı liste; her öğede belge kimliği `id` alanındadır (`ucretsiz|umre|aile|full`).
  Stream<List<Map<String, dynamic>>> izle();
}
