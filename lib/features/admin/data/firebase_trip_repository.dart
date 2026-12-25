import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/trip_model.dart';
import 'trip_repository.dart';

class FirebaseTripRepository implements TripRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _trips => _db.collection('trips');
  CollectionReference<Map<String, dynamic>> get _managers => _db.collection('trip_managers');
  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');

  @override
  Future<List<TripModel>> getTrips() async {
    final snap = await _trips.orderBy('start_date').get();
    return snap.docs.map(TripModel.fromFirestore).toList();
  }

  @override
  Future<List<TripModel>> getTripsByAgency(String agencyId) async {
    final snap = await _trips.where('agency_id', isEqualTo: agencyId).orderBy('start_date').get();
    return snap.docs.map(TripModel.fromFirestore).toList();
  }

  @override
  Future<TripModel?> getTripById(String id) async {
    final doc = await _trips.doc(id).get();
    return doc.exists ? TripModel.fromFirestore(doc) : null;
  }

  @override
  Future<String> createTrip(TripModel trip) async {
    final ref = _trips.doc();
    await ref.set(trip.toFirestore(isNew: true));
    return ref.id;
  }

  @override
  Future<void> updateTrip(TripModel trip) => _trips.doc(trip.id).update(trip.toFirestore());

  @override
  Future<void> deleteTrip(String tripId, {String? agencyId}) async {
    await _unlinkUsersFromTrip(tripId, agencyId: agencyId);
    Query<Map<String, dynamic>> q = _managers.where('trip_id', isEqualTo: tripId);
    if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
    for (final d in (await q.get()).docs) {
      await d.reference.delete();
    }
    await _trips.doc(tripId).delete();
  }

  Future<void> _unlinkUsersFromTrip(String tripId, {String? agencyId}) async {
    for (final city in ['mekke', 'medine']) {
      Query<Map<String, dynamic>> q = _users.where('${city}_seferi_id', isEqualTo: tripId);
      if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
      for (final d in (await q.get()).docs) {
        await d.reference.update({
          '${city}_seferi_id': FieldValue.delete(),
          '${city}_otel_id': FieldValue.delete(),
          '${city}_oda_id': FieldValue.delete(),
        });
      }
    }
  }

  // ---------------------------------------------------------------- sefer yöneticileri
  @override
  Future<List<String>> getTripManagerIds(String tripId, {String? agencyId}) async {
    Query<Map<String, dynamic>> q = _managers.where('trip_id', isEqualTo: tripId);
    if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
    final snap = await q.get();
    return snap.docs.map((d) => d.get('user_id') as String).toList();
  }

  @override
  Future<Map<String, List<String>>> getAllTripManagers({String? agencyId}) async {
    Query<Map<String, dynamic>> q = _managers;
    if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
    final out = <String, List<String>>{};
    for (final d in (await q.get()).docs) {
      out.putIfAbsent(d.get('trip_id') as String, () => []).add(d.get('user_id') as String);
    }
    return out;
  }

  /// Belge kimliği SABİT: `${tripId}_${userId}` (tool/REHBER_SEMA.md; rehber yetkisi kurallarda
  /// `exists()` ile bu belgeden doğar). Eski rastgele kimlikli belge varsa dokunulmaz, yanına sabit
  /// kimlikli belge yazılır.
  @override
  Future<void> assignTripManager(String tripId, String userId, {required String agencyId}) async {
    final id = '${tripId}_$userId';
    final existing = await _managers
        .where('agency_id', isEqualTo: agencyId)
        .where('trip_id', isEqualTo: tripId)
        .where('user_id', isEqualTo: userId)
        .get();
    if (existing.docs.any((d) => d.id == id)) return;
    await _managers.doc(id).set({
      'id': id,
      'trip_id': tripId,
      'user_id': userId,
      'agency_id': agencyId,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> removeTripManager(String tripId, String userId, {required String agencyId}) async {
    final snap = await _managers
        .where('agency_id', isEqualTo: agencyId)
        .where('trip_id', isEqualTo: tripId)
        .where('user_id', isEqualTo: userId)
        .get();
    for (final d in snap.docs) {
      await d.reference.delete();
    }
  }
}
