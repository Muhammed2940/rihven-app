import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../common/services/duyuru_push_service.dart';

import '../models/notification_model.dart';
import 'notification_repository.dart';

class FirebaseNotificationRepository implements NotificationRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('notifications');

  @override
  Future<List<NotificationModel>> getNotificationsByAgency(String agencyId, {int limit = 3, String? misafirUid}) async {
    if (misafirUid != null) {
      // Yalnız eşitlik filtreleri (yeni indeks gerekmez); sıralama ve sınır istemcide.
      final agency = _col.where('agency_id', isEqualTo: agencyId);
      final snaps = await Future.wait([
        agency.where('user_token', isNull: true).get(),
        agency.where('user_token', isEqualTo: misafirUid).get(),
      ]);
      return _enYeni([for (final s in snaps) ...s.docs.map(NotificationModel.fromFirestore)], limit);
    }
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
    return _enYeni(out, limit);
  }

  /// En yeni [limit] duyuru (sunucu zamanı henüz yazılmamış olan en üstte).
  static List<NotificationModel> _enYeni(List<NotificationModel> list, int limit) {
    list.sort((a, b) => (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100)));
    return list.length > limit ? list.sublist(0, limit) : list;
  }

  @override
  Future<List<NotificationModel>> getLastNotifications({int limit = 3}) async {
    final snap = await _col.orderBy('created_at', descending: true).limit(limit).get();
    return snap.docs.map(NotificationModel.fromFirestore).toList();
  }

  /// Açık uygulamalara Firestore dinlenerek düşer (NotificationWatcher); kapalı olanlara
  /// Worker push'u gönderir ([DuyuruPushService]). `created_by`: Worker yalnız yazarın isteğini kabul eder.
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
    final refs = [for (final _ in targets) _col.doc()];
    for (var i = 0; i < targets.length; i++) {
      final t = targets[i];
      batch.set(refs[i], {
        'title': title,
        'message': message,
        'user_token': t,
        'agency_id': agencyId,
        if (tripId != null && tripId.isNotEmpty) 'trip_id': tripId,
        'created_by': FirebaseAuth.instance.currentUser?.uid,
        'created_at': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    for (final r in refs) {
      unawaited(DuyuruPushService.gonder(r.id));
    }
  }
}
