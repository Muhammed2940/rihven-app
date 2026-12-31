import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../common/services/staff_public_service.dart';
import '../models/user_model.dart';
import 'user_repository.dart';

/// [UserRepository]'nin Firestore uygulaması (eski `FirestoreService` kullanıcı bölümü).
class FirebaseUserRepository implements UserRepository {
  CollectionReference<Map<String, dynamic>> get _users => FirebaseFirestore.instance.collection('users');

  @override
  Future<UserModel?> getUserById(String id) async {
    try {
      final doc = await _users.doc(id).get();
      return doc.exists ? UserModel.fromFirestore(doc) : null;
    } on FirebaseException catch (e) {
      // Misafir personelin users belgesini okuyamaz; açık kartını (ad, telefon) okur.
      if (e.code != 'permission-denied') rethrow;
      return StaffPublicService.read(id);
    }
  }

  @override
  Future<UserModel?> getUserByTc(String tc, {String? agencyId}) async {
    Query<Map<String, dynamic>> q = _users.where('user_tc', isEqualTo: tc);
    if (agencyId != null) q = q.where('agency_id', isEqualTo: agencyId);
    final snap = await q.limit(1).get();
    return snap.docs.isEmpty ? null : UserModel.fromFirestore(snap.docs.first);
  }

  @override
  Future<List<UserModel>> getAllUsers() async {
    final snap = await _users.get();
    return snap.docs.map(UserModel.fromFirestore).toList();
  }

  @override
  Future<List<UserModel>> getUsersByAgency(String agencyId) async {
    final snap = await _users.where('agency_id', isEqualTo: agencyId).get();
    return snap.docs.map(UserModel.fromFirestore).toList();
  }

  @override
  Future<String> createOrUpdateUser(UserModel user, {bool? isNew}) async {
    final create = isNew ?? user.id.isEmpty;
    final ref = user.id.isEmpty ? _users.doc() : _users.doc(user.id);
    await ref.set(user.toFirestore(isNew: create), SetOptions(merge: true));
    return ref.id;
  }

  @override
  Future<void> updateUserFields(String userId, Map<String, dynamic> fields) =>
      _users.doc(userId).set({...fields, 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  @override
  Future<void> clearUserFields(String userId, Iterable<String> keys) =>
      updateUserFields(userId, {for (final k in keys) k: FieldValue.delete()});

  @override
  Future<void> updateUserAssignments(
    String userId, {
    required String city,
    String? tripId,
    String? hotelId,
    String? roomId,
  }) {
    final p = city == 'Mekke' ? 'mekke' : 'medine';
    return _users.doc(userId).set({
      '${p}_seferi_id': tripId,
      '${p}_otel_id': hotelId,
      '${p}_oda_id': roomId,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> deleteUser(String userId) => _users.doc(userId).delete();

  @override
  Future<void> updateUserFcmToken(String userId, String token) =>
      _users.doc(userId).set({'fcm_token': token, 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  @override
  Future<void> logoutUserFcmToken(String userId) =>
      _users.doc(userId).set({'fcm_token': null, 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
}
