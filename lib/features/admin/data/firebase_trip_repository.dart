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

  /// Seferi ve ona bağlı her şeyi siler: hacıların atamaları temizlenir; sefer yöneticileri,
  /// oteller ve odaları, etkinlikler, duyurular ve telsiz durumu silinir. SOS kayıtları
  /// geçmiş olarak kalır. Sefer belgesi en son silinir (yarıda kalırsa tekrar denenebilir).
  @override
  Future<void> deleteTrip(String tripId, {String? agencyId}) async {
    // Acente admininin sorguları kurallar gereği agency_id süzgeci içermelidir.
    Query<Map<String, dynamic>> scoped(Query<Map<String, dynamic>> q) =>
        agencyId == null ? q : q.where('agency_id', isEqualTo: agencyId);
    Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> byTrip(String col) async =>
        (await scoped(_db.collection(col).where('trip_id', isEqualTo: tripId)).get()).docs;

    final updates = <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};
    for (final city in ['mekke', 'medine']) {
      final s = await scoped(_users.where('${city}_seferi_id', isEqualTo: tripId)).get();
      for (final d in s.docs) {
        (updates[d.reference] ??= {}).addAll({
          '${city}_seferi_id': FieldValue.delete(),
          '${city}_otel_id': FieldValue.delete(),
          '${city}_oda_id': FieldValue.delete(),
        });
      }
    }

    final deletes = <DocumentReference<Map<String, dynamic>>>[];
    for (final hotel in await byTrip('hotels')) {
      final rooms = await scoped(_db.collection('rooms').where('hotel_id', isEqualTo: hotel.id)).get();
      deletes
        ..addAll(rooms.docs.map((d) => d.reference))
        ..add(hotel.reference);
    }
    for (final col in ['events', 'notifications', 'telsiz', 'trip_managers']) {
      deletes.addAll((await byTrip(col)).map((d) => d.reference));
    }
    deletes.add(_trips.doc(tripId));

    // Batch sınırı 500 yazım.
    var batch = _db.batch();
    var count = 0;
    Future<void> step(void Function(WriteBatch b) write) async {
      write(batch);
      if (++count < 400) return;
      await batch.commit();
      batch = _db.batch();
      count = 0;
    }

    for (final e in updates.entries) {
      await step((b) => b.update(e.key, e.value));
    }
    for (final ref in deletes) {
      await step((b) => b.delete(ref));
    }
    if (count > 0) await batch.commit();
  }

  // ---------------------------------------------------------------- sefer yöneticileri
  @override
  Future<List<String>> getTripManagerIds(String tripId, {String? agencyId}) async {
    Query<Map<String, dynamic>> q = _managers.where('trip_id', isEqualTo: tripId);
    if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
    final snap = await q.get();
    return [
      for (final d in snap.docs)
        if (d.data()['user_id'] case final String uid) uid,
    ];
  }

  @override
  Future<Map<String, List<String>>> getAllTripManagers({String? agencyId}) async {
    Query<Map<String, dynamic>> q = _managers;
    if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
    final out = <String, List<String>>{};
    for (final d in (await q.get()).docs) {
      if (d.data() case {'trip_id': final String trip, 'user_id': final String uid}) {
        out.putIfAbsent(trip, () => []).add(uid);
      }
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
