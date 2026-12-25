import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/cami.dart';
import 'cami_bilgi_repository.dart';

class FirebaseCamiBilgiRepository implements CamiBilgiRepository {
  FirebaseFirestore get _fs => FirebaseFirestore.instance;

  @override
  Stream<CamiBilgisi?> bilgiIzle(String camiId) => _fs
      .collection('cami_bilgileri')
      .doc(camiId)
      .snapshots()
      .map((s) => s.exists ? CamiBilgisi.fromMap(s.data()!) : null);

  @override
  Future<void> bilgiKaydet(Cami c, CamiBilgisi b) => _fs.collection('cami_bilgileri').doc(c.id).set({
    ...CamiBilgiRepository.govde(c, b),
    'updated_by': FirebaseAuth.instance.currentUser?.uid ?? '',
    'updated_at': FieldValue.serverTimestamp(),
  });

  @override
  Future<void> oneriGonder(Cami c, CamiBilgisi b) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Giriş gerekli');
    return _fs.collection('cami_bilgi_onerileri').add({
      ...CamiBilgiRepository.govde(c, b),
      'cami_id': c.id,
      'uid': uid,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<List<CamiOnerisi>> onerileriIzle(String camiId) => _fs
      .collection('cami_bilgi_onerileri')
      .where('cami_id', isEqualTo: camiId)
      .snapshots()
      .map(
        (q) => [
          for (final d in q.docs)
            CamiOnerisi(id: d.id, uid: '${d.data()['uid'] ?? ''}', bilgi: CamiBilgisi.fromMap(d.data())),
        ],
      );

  @override
  Future<void> oneriyiUygula(Cami c, CamiOnerisi o) async {
    await bilgiKaydet(c, o.bilgi);
    await oneriyiSil(o);
  }

  @override
  Future<void> oneriyiSil(CamiOnerisi o) => _fs.collection('cami_bilgi_onerileri').doc(o.id).delete();
}
