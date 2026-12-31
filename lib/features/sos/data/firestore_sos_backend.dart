import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../mesh/sos_mesh.dart';
import '../models/sos_alert.dart';
import 'sos_backend.dart';
import 'sos_push_service.dart';

/// [SosBackend]'in Firestore uygulaması: `sos_alerts`. Alan adları ve izinli değişiklikler
/// firestore.rules ile birebir.
class FirestoreSosBackend implements SosBackend {
  static CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection(SosAlert.collection);

  static DocumentReference<Map<String, dynamic>> ref(String id) => _col.doc(id);

  static Map<String, dynamic> _loc(Position? p) => {
    'latitude': p?.latitude,
    'longitude': p?.longitude,
    'accuracy': p?.accuracy,
    'location_at': p == null ? null : Timestamp.fromDate(p.timestamp),
  };

  /// Belge kimliği hemen döner; yazma çevrimdışıysa Firestore kuyruğunda bekler.
  /// [committed] sunucu onayını bekler (zaman aşımı çağıranda).
  @override
  ({String id, Future<String> committed}) create({
    required String uid,
    required String agencyId,
    required String userName,
    required String userTel,
    required String tripId,
    required String tripName,
    required String hotelName,
    Position? position,
    String? meshId,
    String? sosType,
    int? battery,
  }) {
    // İnternetsiz ağla aynı kimlik: aracı rehberin taşıdığı belge ile hacının yazdığı aynı olsun.
    final doc = meshId == null ? _col.doc() : _col.doc('sos_$meshId');
    String cut(String s, int n) => s.length <= n ? s : s.substring(0, n);
    final write = doc.set({
      'uid': uid,
      'agency_id': agencyId,
      'user_name': cut(userName, 100),
      'user_tel': cut(userTel, 30),
      'trip_id': cut(tripId, 100),
      'trip_name': cut(tripName, 150),
      'hotel_name': cut(hotelName, 150),
      'status': SosAlert.statusActive,
      ..._loc(position),
      'mesh_id': ?meshId,
      'sos_type': ?sosType,
      if (battery != null) 'battery': battery.clamp(0, 100),
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
    return (id: doc.id, committed: write.then((_) => doc.id));
  }

  @override
  Future<void> updateLocation(String id, Position? p, {String? sosType, int? battery}) => ref(id).update({
    if (p != null) ..._loc(p),
    'sos_type': ?sosType,
    if (battery != null) 'battery': battery.clamp(0, 100),
    'updated_at': FieldValue.serverTimestamp(),
  });

  /// Aracı personel (rehber / acente yöneticisi): internetsiz hacının Bluetooth ya da yerel
  /// ağla gelen, imzası doğrulanmış SOS'unu `sos_alerts`'e taşır. Belge yoksa oluşturur, varsa
  /// konumunu günceller, iptal paketinde kapatır. Kurallar: firestore.rules → sosRelay*.
  @override
  Future<bool> relayFromMesh(
    MeshSosAlert a, {
    required bool cancelled,
    required String agencyId,
    required String staffUid,
    required String staffName,
  }) async {
    final doc = ref('sos_${a.id}');
    String cut(String s, int n) => s.length <= n ? s : s.substring(0, n);
    final p = a.plain;
    final loc = <String, dynamic>{
      'latitude': p.lat,
      'longitude': p.lon,
      'accuracy': p.hasLocation ? p.accuracy.toDouble() : null,
      'location_at': p.fixAt == null ? null : Timestamp.fromDate(p.fixAt!),
    };
    DocumentSnapshot<Map<String, dynamic>>? snap;
    try {
      snap = await doc.get().timeout(const Duration(seconds: 10));
    } catch (_) {
      snap = null; // okunamadı (izin ya da ağ): oluşturmayı dene
    }
    if (snap == null || !snap.exists) {
      if (cancelled && snap != null) return true; // hiç sunucuya çıkmamış ve iptal: taşımaya gerek yok
      if (snap == null) {
        // Belgeyi okuyamadık (kapsam dışı rehber): varsa yalnız güncelleme kuralı geçer.
        // Sunucudaki konumun yaşını bilemediğimiz için konumsuz pakette alan silinmez.
        if (!cancelled && !p.hasLocation) return false;
        try {
          await doc
              .update(
                cancelled
                    ? {
                        'status': SosAlert.statusResolved,
                        'resolved_by': staffUid,
                        'resolved_by_name': cut(staffName, 100),
                        'resolved_at': FieldValue.serverTimestamp(),
                        'resolution': 'cancelled',
                        'updated_at': FieldValue.serverTimestamp(),
                      }
                    : {
                        ...loc,
                        'sos_type': p.kind.code,
                        'battery': ?p.battery,
                        'relayed_by': staffUid,
                        'relayed_by_name': cut(staffName, 100),
                        'updated_at': FieldValue.serverTimestamp(),
                      },
              )
              .timeout(const Duration(seconds: 10));
          return true;
        } catch (_) {
          if (cancelled) return false;
        }
      }
      final write = doc.set({
        'uid': p.uid,
        'agency_id': agencyId,
        'user_name': cut(p.name, 100),
        'user_tel': '',
        'trip_id': '',
        'trip_name': '',
        'hotel_name': '',
        'status': SosAlert.statusActive,
        ...loc,
        'mesh_id': a.id,
        'sos_type': p.kind.code,
        'battery': p.battery,
        'relayed_by': staffUid,
        'relayed_by_name': cut(staffName, 100),
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      // Yeni uyarı: sunucuya ulaşınca (süre aşılsa da) diğer personele push.
      unawaited(write.then((_) => SosPushService.gonder(doc.id), onError: (Object _) => false));
      await write.timeout(const Duration(seconds: 10));
      return true;
    }
    final d = snap.data() ?? const {};
    if (d['status'] != SosAlert.statusActive) return true;
    if (cancelled) {
      await doc
          .update({
            'status': SosAlert.statusResolved,
            'resolved_by': staffUid,
            'resolved_by_name': cut(staffName, 100),
            'resolved_at': FieldValue.serverTimestamp(),
            'resolution': 'cancelled',
            'updated_at': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 10));
      return true;
    }
    // Sunucudaki konum daha yeniyse (hacı internetle yazmış) dokunma.
    final at = d['location_at'];
    if (at is Timestamp && p.fixAt != null && !p.fixAt!.isAfter(at.toDate())) return true;
    if (!p.hasLocation) return true;
    await doc
        .update({
          ...loc,
          'sos_type': p.kind.code,
          'battery': ?p.battery,
          'relayed_by': staffUid,
          'relayed_by_name': cut(staffName, 100),
          'updated_at': FieldValue.serverTimestamp(),
        })
        .timeout(const Duration(seconds: 10));
    return true;
  }

  /// Misafirin kendi kapatması: [resolution] 'found' ya da 'cancelled'.
  @override
  Future<void> closeBySelf(String id, {required String uid, required String name, required String resolution}) =>
      ref(id).update({
        'status': SosAlert.statusResolved,
        'resolved_by': uid,
        'resolved_by_name': name.length <= 100 ? name : name.substring(0, 100),
        'resolved_at': FieldValue.serverTimestamp(),
        'resolution': resolution,
        'updated_at': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> acknowledge(String id, {required String uid, required String name}) => ref(id).update({
    'acked_by': uid,
    'acked_by_name': name.length <= 100 ? name : name.substring(0, 100),
    'acked_at': FieldValue.serverTimestamp(),
    'updated_at': FieldValue.serverTimestamp(),
  });

  @override
  Future<void> resolveByStaff(String id, {required String uid, required String name}) => ref(id).update({
    'status': SosAlert.statusResolved,
    'resolved_by': uid,
    'resolved_by_name': name.length <= 100 ? name : name.substring(0, 100),
    'resolved_at': FieldValue.serverTimestamp(),
    'resolution': 'resolved',
    'updated_at': FieldValue.serverTimestamp(),
  });

  /// Misafirin kendi aktif uyarıları (kural: where uid == kendi uid).
  static Query<Map<String, dynamic>> myActive(String uid) =>
      _col.where('uid', isEqualTo: uid).where('status', isEqualTo: SosAlert.statusActive);

  /// Acentenin aktif uyarıları. [agencyId] null ise (yalnız genel admin) tüm acenteler.
  /// orderBy yok: bileşik indeks gerektirmesin, sıralama istemcide.
  static Query<Map<String, dynamic>> activeFor(String? agencyId) {
    Query<Map<String, dynamic>> q = _col.where('status', isEqualTo: SosAlert.statusActive);
    if (agencyId != null && agencyId.isNotEmpty) q = q.where('agency_id', isEqualTo: agencyId);
    return q;
  }

  /// Rehber: atandığı seferin aktif uyarıları (kural: `trip_id` atandığı sefer).
  /// Yalnız eşitlik filtreleri; bileşik indeks gerekmez.
  static Query<Map<String, dynamic>> activeForTrip(String agencyId, String tripId) => _col
      .where('status', isEqualTo: SosAlert.statusActive)
      .where('agency_id', isEqualTo: agencyId)
      .where('trip_id', isEqualTo: tripId);

  /// Rehber: kişi bazlı bağlı hacının aktif uyarıları (kural: sahibinin `rehber_uid`'si rehber).
  static Query<Map<String, dynamic>> activeForUser(String agencyId, String uid) => _col
      .where('status', isEqualTo: SosAlert.statusActive)
      .where('agency_id', isEqualTo: agencyId)
      .where('uid', isEqualTo: uid);

  /// Rehber: seferlerinin ve kişi bazlı hacılarının aktif uyarıları, tek listede (yeniden eskiye).
  /// Acente geneli liste okuma rehbere kapalı olduğundan her sefer/hacı ayrı sorgulanır.
  /// Sorgulardan biri hata verirse diğerleri çalışmaya devam eder.
  @override
  Stream<List<SosAlert>> activeForGuide({
    required String agencyId,
    required Iterable<String> tripIds,
    Iterable<String> guestUids = const [],
  }) {
    final queries = <String, Query<Map<String, dynamic>>>{
      for (final t in tripIds.toSet())
        if (t.isNotEmpty) 'trip:$t': activeForTrip(agencyId, t),
      for (final u in guestUids.toSet())
        if (u.isNotEmpty) 'uid:$u': activeForUser(agencyId, u),
    };
    if (agencyId.isEmpty || queries.isEmpty) return Stream.value(const []);
    final parts = <String, List<SosAlert>>{};
    final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    late final StreamController<List<SosAlert>> ctrl;
    void emit() {
      final byId = <String, SosAlert>{};
      for (final list in parts.values) {
        for (final a in list) {
          byId[a.id] = a;
        }
      }
      final all = byId.values.toList()
        ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
      if (!ctrl.isClosed) ctrl.add(all);
    }

    ctrl = StreamController<List<SosAlert>>.broadcast(
      onListen: () {
        if (subs.isNotEmpty) return;
        for (final e in queries.entries) {
          subs.add(
            e.value.snapshots().listen(
              (snap) {
                parts[e.key] = sorted(snap);
                emit();
              },
              onError: (Object err) {
                debugPrint('SosRepository.activeForGuide (${e.key}): $err');
                parts[e.key] = const [];
                emit();
              },
            ),
          );
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
        subs.clear();
        parts.clear();
      },
    );
    return ctrl.stream;
  }

  @override
  Future<List<SosAlert>> myActiveOnce(String uid) async => sorted(await myActive(uid).get());

  @override
  Stream<List<SosAlert>> watchActiveFor(String? agencyId) => activeFor(agencyId).snapshots().map(sorted);

  @override
  Stream<SosAlertState> watchAlert(String id) => ref(id)
      .snapshots(includeMetadataChanges: true)
      .map(
        (doc) => SosAlertState(
          doc.exists ? SosAlert.fromDoc(doc) : null,
          // Kuyruktaki yeni belge yerelde henüz yoksa "yok" kesin değil; sunucudan gelirse kesin.
          serverConfirmed: !doc.metadata.isFromCache,
        ),
      );

  static List<SosAlert> sorted(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map(SosAlert.fromDoc).where((a) => a.isActive).toList()
      ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
    return list;
  }
}
