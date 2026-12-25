import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/hotel_model.dart';
import 'hotel_repository.dart';

class FirebaseHotelRepository implements HotelRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _hotels => _db.collection('hotels');
  CollectionReference<Map<String, dynamic>> get _rooms => _db.collection('rooms');
  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');

  @override
  Future<List<HotelModel>> getHotels() async {
    final snap = await _hotels.orderBy('name').get();
    return snap.docs.map(HotelModel.fromFirestore).toList();
  }

  @override
  Future<List<HotelModel>> getHotelsByAgency(String agencyId) async {
    final snap = await _hotels.where('agency_id', isEqualTo: agencyId).orderBy('name').get();
    return snap.docs.map(HotelModel.fromFirestore).toList();
  }

  /// Rehber: yalnız eşitlik filtresi, bileşik indeks gerekmez.
  @override
  Future<List<HotelModel>> getHotelsByTrip(String agencyId, String tripId) async {
    final snap = await _hotels.where('agency_id', isEqualTo: agencyId).where('trip_id', isEqualTo: tripId).get();
    return snap.docs.map(HotelModel.fromFirestore).toList();
  }

  @override
  Future<HotelModel?> getHotelById(String id) async {
    final doc = await _hotels.doc(id).get();
    return doc.exists ? HotelModel.fromFirestore(doc) : null;
  }

  @override
  Future<String> createHotel(HotelModel hotel) async {
    final ref = _hotels.doc();
    await ref.set(hotel.toFirestore(isNew: true));
    return ref.id;
  }

  @override
  Future<void> updateHotel(HotelModel hotel) => _hotels.doc(hotel.id).set(hotel.toFirestore(), SetOptions(merge: true));

  @override
  Future<void> deleteHotel(String hotelId, {String? agencyId}) async {
    await _unlinkUsersFromHotel(hotelId, agencyId: agencyId);
    Query<Map<String, dynamic>> q = _rooms.where('hotel_id', isEqualTo: hotelId);
    if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
    for (final d in (await q.get()).docs) {
      await d.reference.delete();
    }
    await _hotels.doc(hotelId).delete();
  }

  Future<void> _unlinkUsersFromHotel(String hotelId, {String? agencyId}) async {
    for (final city in ['mekke', 'medine']) {
      Query<Map<String, dynamic>> q = _users.where('${city}_otel_id', isEqualTo: hotelId);
      if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
      for (final d in (await q.get()).docs) {
        await d.reference.update({'${city}_otel_id': FieldValue.delete(), '${city}_oda_id': FieldValue.delete()});
      }
    }
  }
}
