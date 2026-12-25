import 'package:cloud_firestore/cloud_firestore.dart';

import 'content_repository.dart';

class FirebaseContentRepository implements ContentRepository {
  DocumentReference<Map<String, dynamic>> _doc(String path) =>
      FirebaseFirestore.instance.collection('content').doc(path);

  @override
  Future<Map<String, dynamic>?> get(String path) async => (await _doc(path).get()).data();

  @override
  Stream<Map<String, dynamic>?> watch(String path) => _doc(path).snapshots().map((s) => s.data());

  @override
  Future<void> merge(String path, Map<String, dynamic> data) =>
      _doc(path).set({...data, 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
}
