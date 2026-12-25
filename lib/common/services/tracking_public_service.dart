import '../../features/aile_takibi/data/tracking_backend.dart';
import '../../features/aile_takibi/models/tracking_link.dart';

/// Aile Takibi: web sayfasında görünen konum. Firebase'de RTDB `tracking_public/{hash}` (ara mod),
/// API'de bağlantının kendi konumu (`/v1/tracking-links/{hash}/position`). Asıl iş [TrackingBackend]'te.
class TrackingPublicService {
  TrackingPublicService._();

  /// Web'de görünen ad: `user_name` ilk kelimesi.
  static String displayName(String userName) {
    final first = userName.trim().split(RegExp(r'\s+')).first;
    if (first.isEmpty) return 'Hacı';
    return first.length > 40 ? first.substring(0, 40) : first;
  }

  /// Yaklaşık konum: ~1 km (2 ondalık), doğruluk en az 1500 m.
  static ({double lat, double lng, double accuracy}) approxOf(double lat, double lng, double accuracy) => (
    lat: (lat * 100).roundToDouble() / 100,
    lng: (lng * 100).roundToDouble() / 100,
    accuracy: accuracy < 1500 ? 1500 : accuracy,
  );

  /// [lat]/[lng] null ise ya da bağlantı gizliyse konum yayınlanmaz (temizlenir).
  static Future<void> publish({
    required TrackingLink link,
    required String ownerUid,
    required String userName,
    double? lat,
    double? lng,
    double? accuracy,
    int? updatedAtMs,
  }) => TrackingBackend.instance.publish(
    link: link,
    ownerUid: ownerUid,
    userName: userName,
    lat: lat,
    lng: lng,
    accuracy: accuracy,
    updatedAtMs: updatedAtMs,
  );

  /// Konumu koruyarak yalnız ayarları günceller (gizle, yaklaşık, süre).
  static Future<void> refreshMeta({required TrackingLink link, required String ownerUid, required String userName}) =>
      TrackingBackend.instance.refreshMeta(link: link, ownerUid: ownerUid, userName: userName);

  static Future<void> remove(String hash) => TrackingBackend.instance.removePublic(hash);

  /// Paylaşım kapatılınca: bağlantılar kalır ama konumları silinir (web "paylaşım kapalı" der).
  static Future<void> clearLocationsFor(String uid, String userName) =>
      TrackingBackend.instance.clearLocationsFor(uid, userName);

  /// Sahibin tüm web kayıtları (paket bitti, hesap silme).
  static Future<void> removeAllFor(String uid) => TrackingBackend.instance.removeAllPublicFor(uid);
}
