import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../../auth/models/user_model.dart';

/// Acenteye katılım talebi (`agency_link_requests/{uid}`).
class KatilimTalebi {
  final String uid;
  final String agencyId;
  final String agencyName;
  final String userName;
  final String email;
  final DateTime? createdAt;

  const KatilimTalebi({
    required this.uid,
    required this.agencyId,
    required this.agencyName,
    required this.userName,
    required this.email,
    this.createdAt,
  });

  factory KatilimTalebi.fromMap(String id, Map<String, dynamic> m) => KatilimTalebi(
        uid: id,
        agencyId: m['agency_id'] as String? ?? '',
        agencyName: m['agency_name'] as String? ?? '',
        userName: m['user_name'] as String? ?? '',
        email: m['email'] as String? ?? '',
        createdAt: (m['created_at'] as Timestamp?)?.toDate(),
      );
}

/// Bireysel kullanıcının (Google/Apple) acente ONAYIYLA acenteye katılması.
///
/// 1. Acente admini katılım kodu açar (`agency_codes/{kod}`), umreciye verir.
/// 2. Umreci kodu girer, acente adını görür, talep açar (`agency_link_requests/{uid}`).
/// 3. Acente admini onaylar: `users/{uid}.agency_id` + talep silinir (tek yazım) ve RTDB
///    `roles/{uid}` (konum paylaşımı) yazılır. Sefer/otel/oda ataması her zamanki gibi yapılır.
/// Kurallar: firestore.rules (agency_codes, agency_link_requests, linkApproveOk, unlinkOk).
class AcenteKatilimService {
  AcenteKatilimService._();
  static final instance = AcenteKatilimService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _codes => _db.collection('agency_codes');
  CollectionReference<Map<String, dynamic>> get _reqs => _db.collection('agency_link_requests');

  /// Karışmayan harfler (0/O, 1/I yok); kuraldaki biçimle aynı.
  static const _harfler = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final kodBicimi = RegExp(r'^[A-HJ-NP-Z2-9]{6}$');

  // ------------------------------------------------------------------ acente admini

  /// Acentenin geçerli katılım kodu (yoksa null).
  Future<String?> acenteKodu(String agencyId) async {
    final s = await _codes.where('agency_id', isEqualTo: agencyId).limit(5).get();
    if (s.docs.isEmpty) return null;
    final docs = s.docs.toList()
      ..sort((a, b) => ((b.data()['created_at'] as Timestamp?)?.millisecondsSinceEpoch ?? 0)
          .compareTo((a.data()['created_at'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));
    return docs.first.id;
  }

  /// Yeni kod üretir; eski kodlar silinir (eski kod artık işe yaramaz).
  Future<String> kodOlustur(String agencyId, String agencyName) async {
    final eski = await _codes.where('agency_id', isEqualTo: agencyId).get();
    final rnd = Random.secure();
    for (var deneme = 0; deneme < 8; deneme++) {
      final kod = List.generate(6, (_) => _harfler[rnd.nextInt(_harfler.length)]).join();
      final ref = _codes.doc(kod);
      try {
        await _db.runTransaction((tx) async {
          final var_ = await tx.get(ref);
          if (var_.exists) throw StateError('kod kullanımda');
          tx.set(ref, {
            'agency_id': agencyId,
            'agency_name': agencyName.length > 80 ? agencyName.substring(0, 80) : agencyName,
            'created_at': FieldValue.serverTimestamp(),
          });
        });
      } on StateError {
        continue;
      } on FirebaseException catch (e) {
        // Başka acentenin kodu: okunabilir ama üzerine yazılamaz (izin hatası) → yeni kod dene.
        if (e.code == 'permission-denied') continue;
        rethrow;
      }
      for (final d in eski.docs) {
        if (d.id != kod) await d.reference.delete();
      }
      return kod;
    }
    throw StateError('kod üretilemedi');
  }

  Stream<List<KatilimTalebi>> bekleyenler(String agencyId) => _reqs
      .where('agency_id', isEqualTo: agencyId)
      .snapshots()
      .map((s) => s.docs.map((d) => KatilimTalebi.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => (a.createdAt ?? DateTime.now()).compareTo(b.createdAt ?? DateTime.now())));

  /// Onay: kullanıcı acenteye bağlanır, talep kapanır; konum paylaşımı için RTDB rolü yazılır.
  Future<void> onayla(KatilimTalebi t, String agencyId) async {
    final batch = _db.batch()
      ..update(_db.collection('users').doc(t.uid), {
        'agency_id': agencyId,
        'updated_at': FieldValue.serverTimestamp(),
      })
      ..delete(_reqs.doc(t.uid));
    await batch.commit();
    await FirebaseDatabase.instanceFor(app: Firebase.app())
        .ref('roles')
        .child(t.uid)
        .set({'role': UserType.misafir, 'agencyId': agencyId});
  }

  Future<void> reddet(String uid) => _reqs.doc(uid).delete();

  // ------------------------------------------------------------------ bireysel kullanıcı

  /// Kodun acentesi (yoksa null).
  Future<({String agencyId, String agencyName})?> kodBul(String kod) async {
    if (!kodBicimi.hasMatch(kod)) return null;
    final d = await _codes.doc(kod).get();
    final m = d.data();
    if (m == null) return null;
    return (agencyId: m['agency_id'] as String? ?? '', agencyName: m['agency_name'] as String? ?? '');
  }

  Future<void> talepEt(UserModel u, {required String kod, required String agencyId, required String agencyName}) {
    return _reqs.doc(u.id).set({
      'uid': u.id,
      'agency_id': agencyId,
      'agency_name': agencyName,
      'code': kod,
      'user_name': u.userName.length > 60 ? u.userName.substring(0, 60) : u.userName,
      'email': (u.email ?? '').length > 120 ? u.email!.substring(0, 120) : (u.email ?? ''),
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Stream<KatilimTalebi?> talebim(String uid) =>
      _reqs.doc(uid).snapshots().map((s) => s.exists ? KatilimTalebi.fromMap(s.id, s.data()!) : null);

  Future<void> geriCek(String uid) => _reqs.doc(uid).delete();

  /// Kullanıcının acente alanı (onay gelince dolar).
  Stream<String> acentem(String uid) =>
      _db.collection('users').doc(uid).snapshots().map((s) => s.data()?['agency_id'] as String? ?? '');

  /// Acenteden ayrılma: acente ve sefer/otel/oda atamaları temizlenir.
  Future<void> ayril(String uid) => _db.collection('users').doc(uid).update({
        'agency_id': '',
        'mekke_seferi_id': null,
        'medine_seferi_id': null,
        'mekke_otel_id': null,
        'medine_otel_id': null,
        'mekke_oda_id': null,
        'medine_oda_id': null,
        'updated_at': FieldValue.serverTimestamp(),
      });
}
