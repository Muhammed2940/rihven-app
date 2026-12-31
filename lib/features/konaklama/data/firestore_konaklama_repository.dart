import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/konaklama_model.dart';
import 'konaklama_repository.dart';

/// `users/{uid}/konaklama/bilgi` (firestore.rules: sahibi okur/yazar, süper admin ve destek okur).
class FirestoreKonaklamaRepository implements KonaklamaRepository {
  DocumentReference<Map<String, dynamic>> _ref(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection('konaklama').doc('bilgi');

  @override
  Future<KonaklamaBilgisi?> getir(String uid) async {
    final d = (await _ref(uid).get()).data();
    return d == null ? null : KonaklamaBilgisi.fromJson(d);
  }

  @override
  Future<void> kaydet(String uid, KonaklamaBilgisi bilgi) =>
      _ref(uid).set({...bilgi.toJson(), 'updated_at': FieldValue.serverTimestamp()});

  @override
  Future<void> sil(String uid) => _ref(uid).delete();
}
