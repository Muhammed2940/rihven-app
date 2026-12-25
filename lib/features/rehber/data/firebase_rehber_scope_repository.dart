import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../auth/models/user_model.dart';
import 'rehber_scope.dart';
import 'rehber_scope_repository.dart';

/// [RehberScopeRepository]'nin Firestore uygulaması.
///
/// Sorgular firestore.rules'taki rehber kurallarına göre yazılmıştır; hepsi yalnız eşitlik
/// filtresi kullanır (bileşik indeks gerekmez):
/// - `trip_managers` : user_id == uid, agency_id == acente
/// - `users`         : mekke_seferi_id == sefer, agency_id == acente  (ve medine_seferi_id)
/// - `users`         : rehber_uid == uid, agency_id == acente
class FirebaseRehberScopeRepository implements RehberScopeRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  @override
  Future<List<String>> tripIds(String uid, String agencyId) async {
    final snap = await _db
        .collection('trip_managers')
        .where('user_id', isEqualTo: uid)
        .where('agency_id', isEqualTo: agencyId)
        .get();
    final ids = <String>{};
    for (final d in snap.docs) {
      final trip = d.data()['trip_id']?.toString() ?? '';
      if (trip.isNotEmpty && d.id == RehberScope.tripManagerDocId(trip, uid)) ids.add(trip);
    }
    return ids.toList();
  }

  /// Şehir sorguları ayrı ayrı denenir: biri hata verirse öbürünün sonucu yine döner.
  @override
  Future<List<UserModel>> tripGuests(String tripId, String agencyId) async {
    final byId = <String, UserModel>{};
    for (final city in const ['mekke', 'medine']) {
      try {
        final snap = await _db
            .collection('users')
            .where('${city}_seferi_id', isEqualTo: tripId)
            .where('agency_id', isEqualTo: agencyId)
            .get()
            .timeout(const Duration(seconds: 7)); // iki şehir, çağıranın 15 sn sınırına sığsın
        for (final d in snap.docs) {
          byId[d.id] = UserModel.fromFirestore(d);
        }
      } catch (e) {
        debugPrint('RehberScope.tripGuests($city): $e');
      }
    }
    return byId.values.toList();
  }

  @override
  Future<List<UserModel>> directGuests(String uid, String agencyId) async {
    final snap = await _db
        .collection('users')
        .where('rehber_uid', isEqualTo: uid)
        .where('agency_id', isEqualTo: agencyId)
        .get();
    return snap.docs.map(UserModel.fromFirestore).toList();
  }
}
