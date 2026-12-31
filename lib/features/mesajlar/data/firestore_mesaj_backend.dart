import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../auth/data/firebase_user_repository.dart';
import '../../auth/models/user_model.dart';
import 'mesaj_backend.dart';
import 'mesaj_models.dart';

/// `sohbetler/{id}` belgesi → [Sohbet].
Sohbet sohbetFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final d = doc.data() ?? const {};
  DateTime? t(Object? v) => v is Timestamp ? v.toDate() : null;
  final ok = <String, DateTime>{};
  final rawOk = d['okundu'];
  if (rawOk is Map) {
    rawOk.forEach((k, v) {
      final z = t(v);
      if (z != null) ok['$k'] = z;
    });
  }
  final son = d['son_mesaj'] is Map ? d['son_mesaj'] as Map : const {};
  return Sohbet(
    id: doc.id,
    tur: sohbetTuruOf(d['tur']),
    agencyId: '${d['agency_id'] ?? ''}',
    uyeler: [for (final u in (d['uyeler'] as List? ?? const [])) '$u'],
    adlar: {for (final e in ((d['adlar'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
    sonMetin: '${son['metin'] ?? ''}',
    sonGonderen: '${son['gonderen'] ?? ''}',
    guncellendi: t(d['guncellendi']),
    okundu: ok,
  );
}

/// `sohbetler/{id}/mesajlar/{mid}` belgesi → [Mesaj].
Mesaj mesajFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final d = doc.data() ?? const {};
  final z = d['zaman'];
  return Mesaj(
    id: doc.id,
    gonderen: '${d['gonderen'] ?? ''}',
    gonderenAd: '${d['gonderen_ad'] ?? ''}',
    tur: '${d['tur'] ?? 'yazi'}',
    metin: '${d['metin'] ?? ''}',
    lat: (d['lat'] as num?)?.toDouble(),
    lng: (d['lng'] as num?)?.toDouble(),
    // Sunucu zamanı yazılana kadar (bekleyen yazma) yerel saat.
    zaman: z is Timestamp ? z.toDate() : (doc.metadata.hasPendingWrites ? DateTime.now() : null),
    yazildi: d['yazildi'] is Timestamp ? (d['yazildi'] as Timestamp).toDate() : null,
  );
}

/// [MesajBackend]'in Firestore uygulaması (Spark planı, Functions yok). Kurallar: firestore.rules `sohbetler`.
class FirestoreMesajBackend implements MesajBackend {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _sohbetler => _db.collection('sohbetler');

  static String _grupId(String agencyId) => 'ag_$agencyId';

  static String _dmId(String a, String b) {
    final l = [a, b]..sort();
    return 'dm_${l[0]}_${l[1]}';
  }

  @override
  Stream<void> oturumKapandi() => FirebaseAuth.instance.authStateChanges().where((u) => u == null);

  @override
  Stream<Sohbet?> grup(String agencyId) => sohbet(_grupId(agencyId));

  @override
  Stream<Sohbet?> sohbet(String sohbetId) =>
      _sohbetler.doc(sohbetId).snapshots().map((s) => s.exists ? sohbetFromDoc(s) : null);

  @override
  Stream<List<Sohbet>> arkadasSohbetleri(String uid) =>
      _sirali(_sohbetler.where('uyeler', arrayContains: uid).where('tur', isEqualTo: 'arkadas'));

  @override
  Stream<List<Sohbet>> uyesiOldugum(String uid) => _sirali(_sohbetler.where('uyeler', arrayContains: uid));

  Stream<List<Sohbet>> _sirali(Query<Map<String, dynamic>> q) => q.snapshots().map(
    (s) =>
        [for (final d in s.docs) sohbetFromDoc(d)]
          ..sort((a, b) => (b.guncellendi ?? DateTime(2000)).compareTo(a.guncellendi ?? DateTime(2000))),
  );

  @override
  Stream<List<Mesaj>> mesajlar(String sohbetId, {int limit = 200}) => _sohbetler
      .doc(sohbetId)
      .collection('mesajlar')
      .orderBy('zaman', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => [for (final d in q.docs) mesajFromDoc(d)]);

  @override
  Future<void> grubuHazirla(String agencyId) async {
    final ref = _sohbetler.doc(_grupId(agencyId));
    final s = await ref.get();
    if (s.exists) return;
    await ref.set({
      'tur': 'grup',
      'agency_id': agencyId,
      'guncellendi': FieldValue.serverTimestamp(),
      'son_mesaj': {'metin': '', 'gonderen': ''},
      'okundu': <String, Object>{},
    });
  }

  @override
  Future<String> dmAc({
    required String ben,
    required String benAd,
    required String diger,
    required String digerAd,
    required String agencyId,
  }) async {
    final id = _dmId(ben, diger);
    final ref = _sohbetler.doc(id);
    final s = await ref.get();
    if (!s.exists) {
      await ref.set({
        'tur': 'dm',
        'agency_id': agencyId,
        'uyeler': [ben, diger]..sort(),
        'adlar': {ben: benAd, diger: digerAd},
        'guncellendi': FieldValue.serverTimestamp(),
        'son_mesaj': {'metin': '', 'gonderen': ''},
        'okundu': <String, Object>{},
      });
    }
    return id;
  }

  @override
  Future<void> gonder({
    required String sohbetId,
    required String ben,
    required String benAd,
    required String metin,
    double? lat,
    double? lng,
    required String onizleme,
    String? id,
    DateTime? yazildi,
  }) async {
    final ref = _sohbetler.doc(sohbetId);
    final b = _db.batch();
    final mesajlar = ref.collection('mesajlar');
    b.set(id == null ? mesajlar.doc() : mesajlar.doc(id), {
      'gonderen': ben,
      'gonderen_ad': benAd,
      'tur': lat != null ? 'konum' : 'yazi',
      'metin': metin,
      'lat': ?lat,
      'lng': ?lng,
      'zaman': FieldValue.serverTimestamp(),
      if (yazildi != null) 'yazildi': Timestamp.fromDate(yazildi),
    });
    b.update(ref, {
      'son_mesaj': {'metin': onizleme, 'gonderen': ben},
      'guncellendi': FieldValue.serverTimestamp(),
      'okundu.$ben': FieldValue.serverTimestamp(),
    });
    await b.commit();
  }

  @override
  Future<void> okundu(String sohbetId, String ben) async {
    try {
      await _sohbetler.doc(sohbetId).update({'okundu.$ben': FieldValue.serverTimestamp()});
    } catch (e) {
      debugPrint('Okundu yazılamadı: $e');
    }
  }

  @override
  Future<void> sil(String sohbetId, String mesajId) =>
      _sohbetler.doc(sohbetId).collection('mesajlar').doc(mesajId).delete();

  @override
  Future<List<UserModel>> kisiler(UserModel b) async {
    final ag = b.agencyId ?? '';
    final users = _db.collection('users');
    final sonuc = <UserModel>[];
    if (b.isAgencyAdmin || b.isGlobalAdmin) {
      final q = await users.where('agency_id', isEqualTo: ag).limit(500).get();
      sonuc.addAll(q.docs.map(UserModel.fromFirestore));
    } else if (b.isRehber) {
      // Kural rehberden rehber_uid süzgecini ister.
      final q = await users.where('agency_id', isEqualTo: ag).where('rehber_uid', isEqualTo: b.id).get();
      sonuc.addAll(q.docs.map(UserModel.fromFirestore));
    }
    final r = b.rehberUid ?? '';
    if (r.isNotEmpty) {
      // Misafir users belgesini okuyamaz; depo staff_public kartına düşer.
      final u = await FirebaseUserRepository().getUserById(r);
      if (u != null) sonuc.insert(0, u);
    }
    return sonuc;
  }
}
