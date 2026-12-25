import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/room_model.dart';
import 'room_repository.dart';

class FirebaseRoomRepository implements RoomRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _rooms => _db.collection('rooms');
  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');

  @override
  Future<List<RoomModel>> getRooms() async {
    final snap = await _rooms.orderBy('room_number').get();
    return snap.docs.map(RoomModel.fromFirestore).toList();
  }

  @override
  Future<List<RoomModel>> getRoomsByAgency(String agencyId) async {
    final snap = await _rooms.where('agency_id', isEqualTo: agencyId).orderBy('room_number').get();
    return snap.docs.map(RoomModel.fromFirestore).toList();
  }

  /// Rehber: yalnız eşitlik filtresi.
  @override
  Future<List<RoomModel>> getRoomsByHotel(String agencyId, String hotelId) async {
    final snap = await _rooms.where('agency_id', isEqualTo: agencyId).where('hotel_id', isEqualTo: hotelId).get();
    return snap.docs.map(RoomModel.fromFirestore).toList();
  }

  @override
  Future<RoomModel?> getRoomById(String id) async {
    final doc = await _rooms.doc(id).get();
    return doc.exists ? RoomModel.fromFirestore(doc) : null;
  }

  @override
  Future<String> createRoom(RoomModel room) async {
    final ref = _rooms.doc();
    await ref.set(room.toFirestore(isNew: true));
    return ref.id;
  }

  @override
  Future<void> updateRoom(RoomModel room) => _rooms.doc(room.id).set(room.toFirestore(), SetOptions(merge: true));

  @override
  Future<void> deleteRoom(String roomId, {String? agencyId}) async {
    for (final city in ['mekke', 'medine']) {
      Query<Map<String, dynamic>> q = _users.where('${city}_oda_id', isEqualTo: roomId);
      if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
      for (final d in (await q.get()).docs) {
        await d.reference.update({'${city}_oda_id': FieldValue.delete()});
      }
    }
    await _rooms.doc(roomId).delete();
  }
}
