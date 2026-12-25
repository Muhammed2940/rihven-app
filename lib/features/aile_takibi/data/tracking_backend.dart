import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../../../common/services/tracking_public_service.dart';
import '../../../core/backend/backend_config.dart';
import '../models/tracking_link.dart';
import 'api_tracking_backend.dart';

/// Aile Takibi bağlantıları ve web sayfasının okuduğu konum (P5). Firebase'de Firestore
/// `tracking_links` + RTDB `tracking_public` (ara mod), API'de `/v1/tracking-links*`. Seçim
/// `BackendConfig` (`BACKEND_API_FEATURES=tracking`).
abstract class TrackingBackend {
  static TrackingBackend instance = BackendConfig.pick<TrackingBackend>(
    BackendFeature.tracking,
    firebase: FirebaseTrackingBackend.new,
    api: ApiTrackingBackend.new,
  );

  /// Sahibin bağlantıları (sıralamasız).
  Stream<List<TrackingLink>> watchMine(String uid);

  /// Yeni bağlantı. [link] istemcide hazırlanır (hash = sha256(jeton)); API türü ve acenteyi oturumdan alır.
  Future<void> create(TrackingLink link);

  /// Yalnız verilen alanlar değişir. [clearHidden] gizlemeyi kaldırır.
  Future<void> update(String hash, {String? label, bool? approx, DateTime? hiddenUntil, bool clearHidden, bool? revoked});

  Future<List<TrackingView>> views(String hash);

  /// Hesap silme: sahibin tüm bağlantıları.
  Future<void> deleteAllFor(String uid);

  // --- Web'e açık konum ---

  /// Bağlantının web'de görünen konumunu yazar. Konum yoksa ya da bağlantı gizliyse konum temizlenir.
  Future<void> publish({
    required TrackingLink link,
    required String ownerUid,
    required String userName,
    double? lat,
    double? lng,
    double? accuracy,
    int? updatedAtMs,
  });

  /// Ayar değişince (gizle, yaklaşık) web'deki kaydı tazeler.
  Future<void> refreshMeta({required TrackingLink link, required String ownerUid, required String userName});

  /// Bağlantının web kaydını kaldırır (iptal, süre bitti).
  Future<void> removePublic(String hash);

  /// Paylaşım kapatılınca: bağlantılar kalır, konumları silinir.
  Future<void> clearLocationsFor(String uid, String userName);

  /// Sahibin tüm web kayıtları (paket bitti, hesap silme).
  Future<void> removeAllPublicFor(String uid);
}

/// Firestore `tracking_links` + RTDB `tracking_public/{hash}` (docs/plan/AILE_TAKIBI_SOZLESME.md, "ARA MOD").
class FirebaseTrackingBackend implements TrackingBackend {
  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('tracking_links');

  static DatabaseReference _pub(String hash) =>
      FirebaseDatabase.instanceFor(app: Firebase.app()).ref('tracking_public').child(hash);

  static const _timeout = Duration(seconds: 15);

  @override
  Stream<List<TrackingLink>> watchMine(String uid) => _col
      .where('owner_uid', isEqualTo: uid)
      .snapshots()
      .map((snap) => snap.docs.map((d) => TrackingLink.fromDoc(d.id, d.data())).toList());

  @override
  Future<void> create(TrackingLink l) => _col.doc(l.hash).set({
    'owner_uid': l.ownerUid,
    'kind': l.kind,
    'agency_id': l.agencyId,
    'label': l.label,
    'approx': l.approx,
    'hidden_until': null,
    'revoked': false,
    'created_at': FieldValue.serverTimestamp(),
    'expires_at': Timestamp.fromDate(l.expiresAt),
  }).timeout(_timeout);

  @override
  Future<void> update(
    String hash, {
    String? label,
    bool? approx,
    DateTime? hiddenUntil,
    bool clearHidden = false,
    bool? revoked,
  }) => _col.doc(hash).update({
    'label': ?label,
    'approx': ?approx,
    if (clearHidden) 'hidden_until': null else if (hiddenUntil != null) 'hidden_until': Timestamp.fromDate(hiddenUntil),
    'revoked': ?revoked,
  }).timeout(_timeout);

  @override
  Future<List<TrackingView>> views(String hash) async {
    final snap = await _col.doc(hash).collection('views').get().timeout(_timeout);
    return snap.docs.map((d) => TrackingView.fromDoc(d.data())).toList();
  }

  @override
  Future<void> deleteAllFor(String uid) async {
    final snap = await _col.where('owner_uid', isEqualTo: uid).get();
    for (final d in snap.docs) {
      await removePublic(d.id);
      try {
        final views = await d.reference.collection('views').get();
        for (final v in views.docs) {
          await v.reference.delete();
        }
      } catch (e) {
        debugPrint('views silinemedi: $e');
      }
      await d.reference.delete();
    }
  }

  @override
  Future<void> publish({
    required TrackingLink link,
    required String ownerUid,
    required String userName,
    double? lat,
    double? lng,
    double? accuracy,
    int? updatedAtMs,
  }) async {
    final now = DateTime.now();
    if (!link.isActive(now)) return removePublic(link.hash);
    final hidden = link.isHidden(now);
    final data = <String, Object>{
      'owner': ownerUid,
      'name': TrackingPublicService.displayName(userName),
      'expires_at': link.expiresAt.millisecondsSinceEpoch,
      'hidden_until': hidden ? link.hiddenUntil!.millisecondsSinceEpoch : 0,
      'approx': link.approx,
    };
    if (!hidden && lat != null && lng != null) {
      var p = (lat: lat, lng: lng, accuracy: accuracy ?? 50);
      if (link.approx) p = TrackingPublicService.approxOf(p.lat, p.lng, p.accuracy);
      data['lat'] = p.lat;
      data['lng'] = p.lng;
      data['accuracy'] = p.accuracy;
      data['updated_at'] = updatedAtMs ?? ServerValue.timestamp;
    }
    try {
      await _pub(link.hash).set(data);
    } catch (e) {
      debugPrint('tracking_public yazılamadı: $e');
    }
  }

  @override
  Future<void> refreshMeta({required TrackingLink link, required String ownerUid, required String userName}) async {
    double? lat, lng, acc;
    int? at;
    try {
      final v = (await _pub(link.hash).get()).value;
      if (v is Map) {
        lat = (v['lat'] as num?)?.toDouble();
        lng = (v['lng'] as num?)?.toDouble();
        acc = (v['accuracy'] as num?)?.toDouble();
        at = (v['updated_at'] as num?)?.toInt();
        // Yaklaşıktan tama geçişte eski yuvarlanmış konum "tam" diye yayınlanmasın.
        if (v['approx'] == true && !link.approx) lat = lng = acc = null;
      }
    } catch (_) {}
    await publish(link: link, ownerUid: ownerUid, userName: userName, lat: lat, lng: lng, accuracy: acc, updatedAtMs: at);
  }

  @override
  Future<void> removePublic(String hash) async {
    try {
      await _pub(hash).remove();
    } catch (e) {
      debugPrint('tracking_public silinemedi: $e');
    }
  }

  @override
  Future<void> clearLocationsFor(String uid, String userName) async {
    try {
      final snap = await _col.where('owner_uid', isEqualTo: uid).get();
      for (final d in snap.docs) {
        await publish(link: TrackingLink.fromDoc(d.id, d.data()), ownerUid: uid, userName: userName);
      }
    } catch (e) {
      debugPrint('tracking_public konum temizleme: $e');
    }
  }

  @override
  Future<void> removeAllPublicFor(String uid) async {
    try {
      final snap = await _col.where('owner_uid', isEqualTo: uid).get();
      for (final d in snap.docs) {
        await removePublic(d.id);
      }
    } catch (e) {
      debugPrint('tracking_public toplu silme: $e');
    }
  }
}
