import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/backend/backend_config.dart';
import '../../features/telsiz/models/telsiz_broadcast.dart';
import 'telsiz_status_api_service.dart';

/// `telsiz/{id}/talk_requests/{uid}`: misafirin "söz iste" kaydı.
class TelsizTalkRequest {
  final String uid;
  final String name;
  final DateTime? requestedAt;
  const TelsizTalkRequest({required this.uid, required this.name, this.requestedAt});
}

/// Telsiz "yayında" durumu ve söz istekleri (P5). Firebase'de Firestore `telsiz`, API'de
/// `/v1/telsiz*`. Seçim `BackendConfig` (`BACKEND_API_FEATURES=telsiz`).
abstract class TelsizStatusService {
  static TelsizStatusService instance = BackendConfig.pick<TelsizStatusService>(
    BackendFeature.telsiz,
    firebase: FirestoreTelsizStatusService.new,
    api: ApiTelsizStatusService.new,
  );

  /// Acentenin tüm yayınları (misafir kendi seferlerine göre süzer).
  Stream<List<TelsizBroadcast>> watchAgency(String agencyId);

  /// Tek yayın; silinmişse null.
  Stream<TelsizBroadcast?> watchBroadcast(String broadcastId);

  Future<void> goLive({required String agencyId, required String tripId, required String guideId, required String guideName});

  /// 60 sn'de bir çağrılır; misafir 3 dk'dan eski kaydı yayında saymaz.
  Future<void> heartbeat(String agencyId, String tripId);
  Future<void> end(String agencyId, String tripId);

  /// Rehber: bekleyen söz istekleri (eskiden yeniye).
  Stream<List<TelsizTalkRequest>> watchRequests(String broadcastId);

  /// Misafir: kendi isteği var mı.
  Stream<bool> watchMyRequest(String broadcastId, String uid);
  Future<void> requestTalk(String broadcastId, String uid, String name);

  /// Misafir isteğini geri çeker ya da rehber reddeder.
  Future<void> deleteRequest(String broadcastId, String uid);

  /// Rehber yayına başlarken önceki oturumdan kalan istekleri temizler.
  Future<void> clearRequests(String broadcastId);

  /// Rehber: söz verir (öncekinin sözü kalkar) ve isteği siler.
  Future<void> grantTalk(String broadcastId, String uid, String name);

  /// Rehber sözü geri alır.
  Future<void> clearSpeaker(String broadcastId);

  /// Söz verilen misafir sözü bırakır.
  Future<void> releaseSpeaker(String broadcastId);
}

/// Firestore `telsiz` koleksiyonu.
/// Kurallar: aynı acentedeki herkes okur (sorgu `agency_id` filtresi içermeli),
/// yalnız yönetici/süper admin yazar.
class FirestoreTelsizStatusService implements TelsizStatusService {

  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('telsiz');

  @override
  Stream<TelsizBroadcast?> watchBroadcast(String broadcastId) =>
      _col.doc(broadcastId).snapshots().map((s) => s.exists ? TelsizBroadcast.fromFirestore(s) : null);

  @override
  Stream<List<TelsizBroadcast>> watchAgency(String agencyId) => _col
      .where('agency_id', isEqualTo: agencyId)
      .snapshots()
      .map((s) => s.docs.map(TelsizBroadcast.fromFirestore).toList());

  @override
  Future<void> goLive({
    required String agencyId,
    required String tripId,
    required String guideId,
    required String guideName,
  }) {
    return _col.doc(TelsizBroadcast.docId(agencyId, tripId)).set({
      'agency_id': agencyId,
      'trip_id': tripId,
      'room': TelsizBroadcast.roomName(agencyId, tripId),
      'guide_id': guideId,
      'guide_name': guideName,
      'live': true,
      'speaker_uid': '',
      'speaker_name': '',
      'started_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// 60 sn'de bir çağrılır; misafir 3 dk'dan eski belgeyi yayında saymaz.
  @override
  Future<void> heartbeat(String agencyId, String tripId) => _col
      .doc(TelsizBroadcast.docId(agencyId, tripId))
      .update({'updated_at': FieldValue.serverTimestamp(), 'live': true});

  @override
  Future<void> end(String agencyId, String tripId) => _col.doc(TelsizBroadcast.docId(agencyId, tripId)).update({
        'live': false,
        'speaker_uid': '',
        'speaker_name': '',
        'updated_at': FieldValue.serverTimestamp(),
      });

  // ------------------------------------------------------------ Söz isteme

  CollectionReference<Map<String, dynamic>> _requests(String broadcastId) =>
      _col.doc(broadcastId).collection('talk_requests');

  /// Rehber: bekleyen söz istekleri (eskiden yeniye).
  @override
  Stream<List<TelsizTalkRequest>> watchRequests(String broadcastId) =>
      _requests(broadcastId).snapshots().map((s) {
        final list = s.docs.map((d) {
          final m = d.data();
          final at = m['requested_at'];
          return TelsizTalkRequest(
            uid: d.id,
            name: m['name'] as String? ?? '',
            requestedAt: at is Timestamp ? at.toDate() : null,
          );
        }).toList()
          ..sort((a, b) => (a.requestedAt ?? DateTime.now()).compareTo(b.requestedAt ?? DateTime.now()));
        return list;
      });

  /// Misafir: kendi isteği var mı.
  @override
  Stream<bool> watchMyRequest(String broadcastId, String uid) =>
      _requests(broadcastId).doc(uid).snapshots().map((s) => s.exists);

  @override
  Future<void> requestTalk(String broadcastId, String uid, String name) => _requests(broadcastId)
      .doc(uid)
      .set({'uid': uid, 'name': name, 'requested_at': FieldValue.serverTimestamp()});

  /// Misafir isteğini geri çeker ya da rehber reddeder.
  @override
  Future<void> deleteRequest(String broadcastId, String uid) => _requests(broadcastId).doc(uid).delete();

  /// Rehber yayına başlarken önceki oturumdan kalan istekleri temizler.
  @override
  Future<void> clearRequests(String broadcastId) async {
    final snap = await _requests(broadcastId).get();
    for (final d in snap.docs) {
      await d.reference.delete();
    }
  }

  /// Rehber: söz verir (öncekinin sözü kalkar) ve isteği siler.
  @override
  Future<void> grantTalk(String broadcastId, String uid, String name) async {
    final batch = FirebaseFirestore.instance.batch()
      ..update(_col.doc(broadcastId), {'speaker_uid': uid, 'speaker_name': name})
      ..delete(_requests(broadcastId).doc(uid));
    await batch.commit();
  }

  /// Rehber sözü alır ya da söz verilen misafir sözü bırakır.
  @override
  Future<void> clearSpeaker(String broadcastId) =>
      _col.doc(broadcastId).update({'speaker_uid': '', 'speaker_name': ''});

  @override
  Future<void> releaseSpeaker(String broadcastId) => clearSpeaker(broadcastId);
}
