import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Rehberin görebildiği kapsam (tool/REHBER_SEMA.md). Widget içermez: arka plan servis
/// isolate'inde de (NotificationWatcher / SosWatcher) kullanılır.
///
/// Sorgular firestore.rules'taki rehber kurallarına göre yazılmıştır; hepsi yalnız eşitlik
/// filtresi kullanır (bileşik indeks gerekmez):
/// - `trip_managers` : user_id == uid, agency_id == acente
/// - `users`         : mekke_seferi_id == sefer, agency_id == acente  (ve medine_seferi_id)
/// - `users`         : rehber_uid == uid, agency_id == acente
class RehberScope {
  RehberScope._();

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// `trip_managers` belge kimliği (sabit). Kurallar `exists()` ile buna bakar.
  static String tripManagerDocId(String tripId, String userId) => '${tripId}_$userId';

  /// Son yüklenen sefer kimlikleri (çıkışta topic aboneliklerini kaldırmak için).
  static List<String> lastTripIds = const [];

  /// Rehberin atandığı seferler. Yalnız sabit kimlikli (`{tripId}_{uid}`) belgeler yetki verir;
  /// eski rastgele kimlikli belgeler yok sayılır.
  static Future<List<String>> tripIds(String uid, String agencyId) async {
    if (uid.isEmpty || agencyId.isEmpty) return const [];
    final snap = await _db
        .collection('trip_managers')
        .where('user_id', isEqualTo: uid)
        .where('agency_id', isEqualTo: agencyId)
        .get();
    final ids = <String>{};
    for (final d in snap.docs) {
      final trip = d.data()['trip_id']?.toString() ?? '';
      if (trip.isNotEmpty && d.id == tripManagerDocId(trip, uid)) ids.add(trip);
    }
    lastTripIds = ids.toList();
    return lastTripIds;
  }

  /// Seferdeki hacılar ([city] 'mekke' | 'medine').
  static Query<Map<String, dynamic>> tripGuestsQuery(String city, String tripId, String agencyId) =>
      _db.collection('users').where('${city}_seferi_id', isEqualTo: tripId).where('agency_id', isEqualTo: agencyId);

  /// Kişi bazlı atanmış hacılar (`rehber_uid == uid`).
  static Query<Map<String, dynamic>> directGuestsQuery(String uid, String agencyId) =>
      _db.collection('users').where('rehber_uid', isEqualTo: uid).where('agency_id', isEqualTo: agencyId);

  /// Kişi bazlı atanmış hacıların uid'leri (hata olursa boş).
  static Future<List<String>> directGuestIds(String uid, String agencyId) async {
    if (uid.isEmpty || agencyId.isEmpty) return const [];
    try {
      final snap = await directGuestsQuery(uid, agencyId).get();
      return snap.docs.map((d) => d.id).toList();
    } catch (e) {
      debugPrint('RehberScope.directGuestIds: $e');
      return const [];
    }
  }
}
