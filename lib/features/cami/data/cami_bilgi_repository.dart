import '../models/cami.dart';
import 'firebase_cami_bilgi_repository.dart';

/// OSM'de olmayan cami bilgileri ve kullanıcı önerileri. Firestore `cami_bilgileri` /
/// `cami_bilgi_onerileri`, API `/v1/cami/{id}`, `/v1/cami/{id}/oneriler`, `/v1/cami-oneriler/{id}`
/// (API_SOZLESME §P2.7). Okuma herkes; yayınlama, öneri okuma/silme genel admin; öneri oturumlu herkes.
abstract class CamiBilgiRepository {
  static CamiBilgiRepository instance = FirebaseCamiBilgiRepository();

  Stream<CamiBilgisi?> bilgiIzle(String camiId);

  /// Yönetici: bilgiyi doğrudan yayınlar.
  Future<void> bilgiKaydet(Cami c, CamiBilgisi b);

  /// Kullanıcı: yönetici onayına öneri gönderir.
  Future<void> oneriGonder(Cami c, CamiBilgisi b);

  /// Yönetici: bu caminin bekleyen önerileri.
  Stream<List<CamiOnerisi>> onerileriIzle(String camiId);

  /// Yönetici: öneriyi yayınlar ve siler.
  Future<void> oneriyiUygula(Cami c, CamiOnerisi o);

  Future<void> oneriyiSil(CamiOnerisi o);

  /// Yazılan alanlar (bilgi + caminin adı ve konumu).
  static Map<String, dynamic> govde(Cami c, CamiBilgisi b) => {
    ...b.toMap(),
    'cami_adi': c.ad,
    'lat': c.lat,
    'lng': c.lng,
  };
}
