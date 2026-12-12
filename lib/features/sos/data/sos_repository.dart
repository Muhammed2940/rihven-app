import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/sos_alert.dart';

/// `sos_alerts` okuma/yazma. Alan adları ve izinli değişiklikler firestore.rules ile birebir.
class SosRepository {
  SosRepository._();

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
  static ({String id, Future<void> committed}) create({
    required String uid,
    required String agencyId,
    required String userName,
    required String userTel,
    required String tripId,
    required String tripName,
    required String hotelName,
    Position? position,
  }) {
    final doc = _col.doc();
    String cut(String s, int n) => s.length <= n ? s : s.substring(0, n);
    final committed = doc.set({
      'uid': uid,
      'agency_id': agencyId,
      'user_name': cut(userName, 100),
      'user_tel': cut(userTel, 30),
      'trip_id': cut(tripId, 100),
      'trip_name': cut(tripName, 150),
      'hotel_name': cut(hotelName, 150),
      'status': SosAlert.statusActive,
      ..._loc(position),
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
    return (id: doc.id, committed: committed);
  }

  static Future<void> updateLocation(String id, Position p) => ref(id).update({
        ..._loc(p),
        'updated_at': FieldValue.serverTimestamp(),
      });

  /// Misafirin kendi kapatması: [resolution] 'found' ya da 'cancelled'.
  static Future<void> closeBySelf(String id, {required String uid, required String name, required String resolution}) =>
      ref(id).update({
        'status': SosAlert.statusResolved,
        'resolved_by': uid,
        'resolved_by_name': name.length <= 100 ? name : name.substring(0, 100),
        'resolved_at': FieldValue.serverTimestamp(),
        'resolution': resolution,
        'updated_at': FieldValue.serverTimestamp(),
      });

  static Future<void> acknowledge(String id, {required String uid, required String name}) => ref(id).update({
        'acked_by': uid,
        'acked_by_name': name.length <= 100 ? name : name.substring(0, 100),
        'acked_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });

  static Future<void> resolveByStaff(String id, {required String uid, required String name}) => ref(id).update({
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
  static Stream<List<SosAlert>> activeForGuide({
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
          subs.add(e.value.snapshots().listen((snap) {
            parts[e.key] = sorted(snap);
            emit();
          }, onError: (Object err) {
            debugPrint('SosRepository.activeForGuide (${e.key}): $err');
            parts[e.key] = const [];
            emit();
          }));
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

  static List<SosAlert> sorted(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map(SosAlert.fromDoc).where((a) => a.isActive).toList()
      ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
    return list;
  }
}
