import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../common/services/genel_push_service.dart';
import 'genel_bildirim.dart';

/// Firestore `genel_bildirimler` (herkes okur, yalnız süper admin yazar; firestore.rules).
class FirestoreGenelBildirimBackend implements GenelBildirimBackend {
  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('genel_bildirimler');

  Query<Map<String, dynamic>> _q(int limit) => _col.orderBy('created_at', descending: true).limit(limit);

  @override
  Future<List<GenelBildirim>> son({int limit = 30}) async {
    final s = await _q(limit).get();
    return [for (final d in s.docs) GenelBildirim.fromMap(d.id, d.data())];
  }

  @override
  Stream<List<GenelBildirim>> izle({int limit = 5}) =>
      _q(limit).snapshots().map((s) => [for (final d in s.docs) GenelBildirim.fromMap(d.id, d.data())]);

  @override
  Future<bool> gonder({required String title, required String message, required GenelBildirimTuru tur}) async {
    final ref = await _col.add({
      'title': title,
      'message': message,
      'tur': tur.name,
      'created_by': FirebaseAuth.instance.currentUser?.uid ?? '',
      'created_at': FieldValue.serverTimestamp(),
    });
    // Kapalı uygulamalara push (Worker). Olmazsa kayıt yine geçerli.
    return GenelPushService.gonder(ref.id);
  }

  @override
  Future<void> sil(String id) => _col.doc(id).delete();
}
