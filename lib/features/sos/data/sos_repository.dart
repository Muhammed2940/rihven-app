import 'package:geolocator/geolocator.dart';

import '../mesh/sos_mesh.dart';
import '../models/sos_alert.dart';
import 'sos_backend.dart';

export 'sos_backend.dart' show SosAlertState;

/// SOS uyarıları için ekranların kullandığı cephe. Asıl iş [SosBackend.instance]'ta
/// (Firestore `sos_alerts` ya da PHP API `/v1/sos`).
class SosRepository {
  SosRepository._();

  static SosBackend get _b => SosBackend.instance;

  /// Kimlik hemen döner; [committed] sunucu onayını bekler ve sunucudaki gerçek kimliği verir.
  static ({String id, Future<String> committed}) create({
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
  }) => _b.create(
    uid: uid,
    agencyId: agencyId,
    userName: userName,
    userTel: userTel,
    tripId: tripId,
    tripName: tripName,
    hotelName: hotelName,
    position: position,
    meshId: meshId,
    sosType: sosType,
    battery: battery,
  );

  static Future<void> updateLocation(String id, Position? p, {String? sosType, int? battery}) =>
      _b.updateLocation(id, p, sosType: sosType, battery: battery);

  /// Aracı personel (rehber / acente yöneticisi): internetsiz hacının imzası doğrulanmış SOS'unu taşır.
  static Future<bool> relayFromMesh(
    MeshSosAlert a, {
    required bool cancelled,
    required String agencyId,
    required String staffUid,
    required String staffName,
  }) => _b.relayFromMesh(a, cancelled: cancelled, agencyId: agencyId, staffUid: staffUid, staffName: staffName);

  /// Misafirin kendi kapatması: [resolution] 'found' ya da 'cancelled'.
  static Future<void> closeBySelf(String id, {required String uid, required String name, required String resolution}) =>
      _b.closeBySelf(id, uid: uid, name: name, resolution: resolution);

  static Future<void> acknowledge(String id, {required String uid, required String name}) =>
      _b.acknowledge(id, uid: uid, name: name);

  static Future<void> resolveByStaff(String id, {required String uid, required String name}) =>
      _b.resolveByStaff(id, uid: uid, name: name);

  /// Misafirin kendi aktif uyarıları (yeniden eskiye).
  static Future<List<SosAlert>> myActiveOnce(String uid) => _b.myActiveOnce(uid);

  /// Acentenin aktif uyarıları (yeniden eskiye). [agencyId] null ise (yalnız genel admin) tüm acenteler.
  static Stream<List<SosAlert>> watchActiveFor(String? agencyId) => _b.watchActiveFor(agencyId);

  /// Rehber: seferlerinin ve kişi bazlı hacılarının aktif uyarıları, tek listede (yeniden eskiye).
  static Stream<List<SosAlert>> activeForGuide({
    required String agencyId,
    required Iterable<String> tripIds,
    Iterable<String> guestUids = const [],
  }) => _b.activeForGuide(agencyId: agencyId, tripIds: tripIds, guestUids: guestUids);

  static Stream<SosAlertState> watchAlert(String id) => _b.watchAlert(id);
}
