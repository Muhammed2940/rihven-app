import 'package:cloud_firestore/cloud_firestore.dart';

import 'paket_repository.dart';

class FirebasePaketRepository implements PaketRepository {
  @override
  Stream<List<Map<String, dynamic>>> izle() => FirebaseFirestore.instance
      .collection('paketler')
      .snapshots()
      .map((q) => [for (final d in q.docs) {...d.data(), 'id': d.id}]);
}
