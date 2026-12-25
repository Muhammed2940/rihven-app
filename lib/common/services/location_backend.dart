import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/backend/backend_config.dart';
import 'location_api_service.dart';
import 'location_firebase_service.dart';

/// Canlı konum verisi (P5, `docs/POSTGRES_GECIS.md`). Firebase'de RTDB `locations/{acente}/{uid}` ve
/// `personal_locations/{uid}`, API'de `/v1/locations*`. Seçim `BackendConfig`
/// (`BACKEND_API_FEATURES=location`).
///
/// Okuma akışları RTDB biçiminde ham harita yayar: `{latitude, longitude, accuracy, userName, timestamp(ms)}`
/// (API'de ayrıca `userType`). Böylece `UserLocationModel.fromRtdb` ve ekranlar iki modda aynı kalır.
abstract class LocationBackend {
  static LocationBackend instance = BackendConfig.pick<LocationBackend>(
    BackendFeature.location,
    firebase: FirebaseLocationBackend.new,
    api: ApiLocationBackend.new,
  );

  Future<void> updateUserLocation({
    required String agencyId,
    required String uid,
    required String userName,
    required Position position,
  });

  /// Paylaşım kapatıldığında kayıt silinir (haritada eski konum görünmesin). Hata yutulur.
  Future<void> removeUserLocation({required String agencyId, required String uid});

  /// Aile Takibi (bireysel, acentesiz) konumu.
  Future<void> updatePersonalLocation({required String uid, required Position position});

  Future<void> removePersonalLocation(String uid);

  /// Acentenin görülebilen tüm konumları: uid → ham kayıt.
  Stream<Map<String, Map<String, dynamic>>> watchAgency(String agencyId);

  /// Tek kişinin konumu; kayıt yoksa ya da görülemiyorsa null.
  Stream<Map<String, dynamic>?> watchUser(String agencyId, String uid);
}

/// RTDB uygulaması: [LocationFirebaseService]'e aktarır.
class FirebaseLocationBackend implements LocationBackend {
  @override
  Future<void> updateUserLocation({
    required String agencyId,
    required String uid,
    required String userName,
    required Position position,
  }) => LocationFirebaseService.updateUserLocation(agencyId: agencyId, uid: uid, userName: userName, position: position);

  @override
  Future<void> removeUserLocation({required String agencyId, required String uid}) =>
      LocationFirebaseService.removeUserLocation(agencyId: agencyId, uid: uid);

  @override
  Future<void> updatePersonalLocation({required String uid, required Position position}) =>
      LocationFirebaseService.updatePersonalLocation(uid: uid, position: position);

  @override
  Future<void> removePersonalLocation(String uid) => LocationFirebaseService.removePersonalLocation(uid);

  static Map<String, dynamic>? _asMap(Object? v) => v is Map ? {for (final e in v.entries) '${e.key}': e.value} : null;

  @override
  Stream<Map<String, Map<String, dynamic>>> watchAgency(String agencyId) =>
      LocationFirebaseService.agencyRef(agencyId).onValue.map((DatabaseEvent e) {
        final v = e.snapshot.value;
        final out = <String, Map<String, dynamic>>{};
        if (v is Map) {
          for (final x in v.entries) {
            final m = _asMap(x.value);
            if (m != null) out['${x.key}'] = m;
          }
        }
        return out;
      });

  @override
  Stream<Map<String, dynamic>?> watchUser(String agencyId, String uid) =>
      LocationFirebaseService.userRef(agencyId, uid).onValue.map((e) => _asMap(e.snapshot.value));
}
