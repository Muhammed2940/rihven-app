import 'package:flutter/foundation.dart';

import '../../auth/models/user_model.dart';
import 'rehber_scope_repository.dart';

/// Rehberin görebildiği kapsam (tool/REHBER_SEMA.md). Widget içermez: arka plan servis
/// isolate'inde de (NotificationWatcher / SosWatcher) kullanılır.
///
/// Okumalar [RehberScopeRepository] üzerinden yapılır (Firestore ya da PHP API).
class RehberScope {
  RehberScope._();

  static RehberScopeRepository get _repo => RehberScopeRepository.instance;

  /// `trip_managers` kayıt kimliği (sabit). Kurallar `exists()` ile buna bakar.
  static String tripManagerDocId(String tripId, String userId) => '${tripId}_$userId';

  /// Son yüklenen sefer kimlikleri (çıkışta topic aboneliklerini kaldırmak için).
  static List<String> lastTripIds = const [];

  /// Rehberin atandığı seferler. Yalnız sabit kimlikli (`{tripId}_{uid}`) kayıtlar yetki verir;
  /// eski rastgele kimlikli kayıtlar yok sayılır.
  static Future<List<String>> tripIds(String uid, String agencyId) async {
    if (uid.isEmpty || agencyId.isEmpty) return const [];
    lastTripIds = await _repo.tripIds(uid, agencyId);
    return lastTripIds;
  }

  /// Seferdeki hacılar (Mekke ve Medine ataması).
  static Future<List<UserModel>> tripGuests(String tripId, String agencyId) async {
    if (tripId.isEmpty || agencyId.isEmpty) return const [];
    return _repo.tripGuests(tripId, agencyId);
  }

  /// Kişi bazlı atanmış hacılar (`rehber_uid == uid`).
  static Future<List<UserModel>> directGuests(String uid, String agencyId) async {
    if (uid.isEmpty || agencyId.isEmpty) return const [];
    return _repo.directGuests(uid, agencyId);
  }

  /// Kişi bazlı atanmış hacıların uid'leri (hata olursa boş).
  static Future<List<String>> directGuestIds(String uid, String agencyId) async {
    try {
      return (await directGuests(uid, agencyId)).map((u) => u.id).toList();
    } catch (e) {
      debugPrint('RehberScope.directGuestIds: $e');
      return const [];
    }
  }
}
