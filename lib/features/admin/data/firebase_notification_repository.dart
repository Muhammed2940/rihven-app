import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/notification_model.dart';
import 'notification_repository.dart';

class FirebaseNotificationRepository implements NotificationRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('notifications');

  @override
  Future<List<NotificationModel>> getNotificationsByAgency(String agencyId, {int limit = 3}) async {
    final snap = await _col
        .where('agency_id', isEqualTo: agencyId)
        .orderBy('created_at', descending: true)
        .limit(limit)
        .get();
    return snap.docs.map(NotificationModel.fromFirestore).toList();
  }

  /// `agency_id` + `trip_id` eşitliği; sıralama istemcide, bileşik indeks gerekmez.
  @override
  Future<List<NotificationModel>> getNotificationsByTrips(
    String agencyId,
    Iterable<String> tripIds, {
    int limit = 50,
  }) async {
    final out = <NotificationModel>[];
    for (final t in tripIds.toSet()) {
      final snap = await _col.where('agency_id', isEqualTo: agencyId).where('trip_id', isEqualTo: t).get();
      out.addAll(snap.docs.map(NotificationModel.fromFirestore));
    }
    out.sort((a, b) => (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100)));
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  @override
  Future<List<NotificationModel>> getLastNotifications({int limit = 3}) async {
    final snap = await _col.orderBy('created_at', descending: true).limit(limit).get();
    return snap.docs.map(NotificationModel.fromFirestore).toList();
  }

  /// Telefonlara bildirim sunucusuz, Firestore dinlenerek düşer (NotificationWatcher).
  @override
  Future<void> createNotifications({
    required String title,
    required String message,
    required String agencyId,
    List<String> userTokens = const [],
    String? tripId,
  }) async {
    final batch = _db.batch();
    final targets = userTokens.isEmpty ? <String?>[null] : userTokens;
    for (final t in targets) {
      batch.set(_col.doc(), {
        'title': title,
        'message': message,
        'user_token': t,
        'agency_id': agencyId,
        if (tripId != null && tripId.isNotEmpty) 'trip_id': tripId,
        'created_at': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}
