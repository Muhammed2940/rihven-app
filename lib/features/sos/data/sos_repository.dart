import 'package:cloud_firestore/cloud_firestore.dart';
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

  static List<SosAlert> sorted(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map(SosAlert.fromDoc).where((a) => a.isActive).toList()
      ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
    return list;
  }
}
