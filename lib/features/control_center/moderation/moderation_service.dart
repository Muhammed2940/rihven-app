import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/utils/ezan_hesap.dart';
import '../../../core/utils/firestore_utils.dart';
import '../../auth/models/user_model.dart';
import '../../hatim/data/hatim_service.dart';
import '../../hatim/models/hatim_group.dart';
import '../../home/models/prayer_time_model.dart';
import '../../shops/providers/shop_service.dart';
import '../shared/audit_log.dart';
import '../shared/cc_api.dart';

/// Ezan vakti düzeltmesi (mekke_/medine_prayer_times/{yyyy-MM-dd}, `manual: true`).
/// [exists] false ise o gün vakitler otomatik hesaplanıyordur (alanlar hesaplanan değerlerdir).
class CcPrayerDoc {
  final bool exists;
  final String day;
  final String hicri;
  final Map<String, String> times; // imsak, gunes, ogle, ikindi, aksam, yatsi

  const CcPrayerDoc({required this.exists, required this.day, required this.hicri, required this.times});
}

/// Dükkan değerlendirmesi + dükkan adı.
class CcReviewItem {
  final String txId;
  final String shopId;
  final String shopName;
  final int rating;
  final String comment;
  final bool complaint;
  final DateTime? createdAt;

  const CcReviewItem({
    required this.txId,
    required this.shopId,
    required this.shopName,
    required this.rating,
    required this.comment,
    required this.complaint,
    this.createdAt,
  });
}

/// Kontrol Merkezi › moderasyon (hatim grupları, ezan vakitleri, değerlendirmeler).
/// Yetki Firestore kurallarındadır; ekranlar yalnız süper admine açılır.
class CcModerationService {
  CcModerationService._();
  static final instance = CcModerationService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ------------------------------------------------------------------ hatim
  static const hatimLimit = 300;
  static const _batchSize = 100;

  /// Şikayetler (reports, tür hatim_group): grup kimliği → sebepler.
  Future<Map<String, List<String>>> loadHatimReports() async {
    if (CcApi.on) {
      final out = <String, List<String>>{};
      for (final m in await CcApi.items('/admin/reports')) {
        final id = toStr(m['target_id']);
        if (m['type'] != 'hatim_group' || id.isEmpty) continue;
        (out[id] ??= []).add(toStr(m['reason'], 'diger'));
      }
      return out;
    }
    final snap = await _db.collection('reports').where('type', isEqualTo: 'hatim_group').limit(500).get();
    final out = <String, List<String>>{};
    for (final d in snap.docs) {
      final m = d.data();
      final id = m['target_id'] as String? ?? '';
      if (id.isEmpty) continue;
      (out[id] ??= []).add(m['reason'] as String? ?? 'diger');
    }
    return out;
  }

  /// Gruba ait tüm şikayetleri kapatır (siler); denetim kaydı yazılır.
  Future<void> dismissHatimReports({required UserModel actor, required HatimGroup group}) async {
    if (CcApi.on) {
      await CcApi.c.delete('/admin/reports', query: {'target_id': group.id}); // sunucu denetim kaydı yazar
      return;
    }
    final snap = await _db.collection('reports').where('target_id', isEqualTo: group.id).get();
    await _deleteRefs(snap.docs.map((d) => d.reference).toList());
    await AuditLog.write(
      action: AuditAction.hatimModerate,
      actor: actor,
      targetType: 'hatim_group',
      targetId: group.id,
      targetName: group.name,
      details: {'op': 'dismiss_reports', 'count': snap.docs.length},
    );
  }

  Future<List<HatimGroup>> loadHatimGroups() async {
    if (CcApi.on) {
      return [
        for (final m in await CcApi.items('/hatim', query: {'scope': 'all', 'limit': '$hatimLimit'}))
          HatimGroup.fromMap('${m['id'] ?? ''}', m),
      ];
    }
    final snap = await _db.collection('hatim_groups').orderBy('updated_at', descending: true).limit(hatimLimit).get();
    return snap.docs.map(HatimGroup.fromDoc).toList();
  }

  /// Grubu siler: önce [HatimService.delete] (taken parçalar + grup), ardından grup artık
  /// olmadığından kalan (done) parçalar süper admin kuralıyla temizlenir.
  Future<void> deleteHatimGroup({required UserModel actor, required HatimGroup group}) async {
    await HatimService().delete(group);
    if (CcApi.on) {
      // PostgreSQL'de parçalar grupla birlikte silinir (yabancı anahtar).
      await AuditLog.write(
        action: AuditAction.hatimModerate,
        actor: actor,
        targetType: 'hatim_group',
        targetId: group.id,
        targetName: group.name,
        details: {'op': 'delete', 'owner_uid': group.ownerUid, 'members': group.memberCount},
      );
      return;
    }
    var leftover = 0;
    try {
      leftover = await _deletePartsOf(group.id);
    } catch (e) {
      debugPrint('CcModerationService.deleteHatimGroup parçalar: $e');
    }
    await AuditLog.write(
      action: AuditAction.hatimModerate,
      actor: actor,
      targetType: 'hatim_group',
      targetId: group.id,
      targetName: group.name,
      details: {'op': 'delete', 'owner_uid': group.ownerUid, 'members': group.memberCount, 'orphan_parts_deleted': leftover},
    );
  }

  Future<int> _deletePartsOf(String gid) async {
    final snap = await _db.collection('hatim_groups').doc(gid).collection('parts').get();
    await _deleteRefs(snap.docs.map((d) => d.reference).toList());
    return snap.docs.length;
  }

  Future<void> _deleteRefs(List<DocumentReference<Map<String, dynamic>>> refs) async {
    for (var i = 0; i < refs.length; i += _batchSize) {
      final batch = _db.batch();
      for (final r in refs.skip(i).take(_batchSize)) {
        batch.delete(r);
      }
      await batch.commit();
    }
  }

  static const _scanPage = 500;
  static const _scanMax = 5000;

  /// Kural, silinen her farklı grup için exists() çağırır (batch başına en çok 20 erişim);
  /// bu yüzden bir batch'e en çok bu kadar farklı grup konur.
  static const _groupsPerBatch = 10;

  /// Silinmiş gruplara ait kalan parçaları siler (en çok [_scanMax] parça taranır).
  /// `collectionGroup('parts')` okuma kuralı yoksa FirebaseException(permission-denied) fırlar.
  Future<({int deleted, int groups})> cleanOrphanParts({required UserModel actor}) async {
    if (CcApi.on) return (deleted: 0, groups: 0); // PostgreSQL'de sahipsiz parça oluşmaz
    final exists = <String, bool>{};
    var scanned = 0;
    var deleted = 0;
    DocumentSnapshot<Map<String, dynamic>>? last;
    while (scanned < _scanMax) {
      var q = _db.collectionGroup('parts').orderBy(FieldPath.documentId).limit(_scanPage);
      if (last != null) q = q.startAfterDocument(last);
      final snap = await q.get();
      if (snap.docs.isEmpty) break;
      last = snap.docs.last;
      scanned += snap.docs.length;

      final orphansByGroup = <String, List<DocumentReference<Map<String, dynamic>>>>{};
      for (final d in snap.docs) {
        final gid = d.reference.parent.parent?.id;
        if (gid == null) continue;
        exists[gid] ??= (await _db.collection('hatim_groups').doc(gid).get()).exists;
        if (exists[gid] == false) orphansByGroup.putIfAbsent(gid, () => []).add(d.reference);
      }
      deleted += await _deleteOrphans(orphansByGroup);
      if (snap.docs.length < _scanPage) break;
    }
    if (deleted > 0) {
      await AuditLog.write(
        action: AuditAction.hatimModerate,
        actor: actor,
        targetType: 'hatim_group',
        targetId: '*',
        targetName: 'orphan_parts',
        details: {'op': 'clean_orphans', 'count': deleted, 'groups_scanned': exists.length},
      );
    }
    return (deleted: deleted, groups: exists.length);
  }

  Future<int> _deleteOrphans(Map<String, List<DocumentReference<Map<String, dynamic>>>> byGroup) async {
    var total = 0;
    var batch = _db.batch();
    var ops = 0;
    final groupsInBatch = <String>{};
    Future<void> flush() async {
      if (ops == 0) return;
      await batch.commit();
      batch = _db.batch();
      ops = 0;
      groupsInBatch.clear();
    }

    for (final e in byGroup.entries) {
      for (final ref in e.value) {
        if (ops >= _batchSize || (!groupsInBatch.contains(e.key) && groupsInBatch.length >= _groupsPerBatch)) {
          await flush();
        }
        batch.delete(ref);
        groupsInBatch.add(e.key);
        ops++;
        total++;
      }
    }
    await flush();
    return total;
  }

  // ------------------------------------------------------------------ ezan vakitleri
  static const prayerKeys = ['imsak', 'gunes', 'ogle', 'ikindi', 'aksam', 'yatsi'];

  static String collectionOf(bool mekke) => mekke ? 'mekke_prayer_times' : 'medine_prayer_times';

  static String ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 'HH:mm' (00:00–23:59)
  static bool validTime(String v) => RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(v.trim());

  Future<CcPrayerDoc> loadPrayer({required bool mekke, required DateTime date}) async {
    Map<String, dynamic> d;
    bool elle;
    if (CcApi.on) {
      final rows = ApiClient.asList((await CcApi.c.getMap('/public/prayer-times',
          query: {'city': mekke ? 'mekke' : 'medine', 'day': ymd(date)}, auth: false))['items']);
      // API'de `day` tarih, `gun` gün adıdır; ekran gün adını `day` olarak bekler.
      d = rows.isEmpty ? const <String, dynamic>{} : {...rows.first, 'day': rows.first['gun']};
      elle = rows.isNotEmpty;
    } else {
      final doc = await _db.collection(collectionOf(mekke)).doc(ymd(date)).get();
      d = doc.data() ?? const <String, dynamic>{};
      elle = doc.exists && d['manual'] == true;
    }
    final h = PrayerTimeModel.hesapla(mekke ? EzanSehri.mekke : EzanSehri.medine, date).toJson();
    String v(String k) => elle && toStr(d[k]).trim().isNotEmpty ? toStr(d[k]) : toStr(h[k]);
    return CcPrayerDoc(
      exists: elle,
      day: v('day'),
      hicri: v('hicri'),
      times: {for (final k in prayerKeys) k: v(k)},
    );
  }

  Future<void> savePrayer({
    required UserModel actor,
    required bool mekke,
    required DateTime date,
    required String day,
    required String hicri,
    required Map<String, String> times,
  }) async {
    final id = ymd(date);
    final col = collectionOf(mekke);
    if (CcApi.on) {
      await CcApi.c.put('/admin/prayer-times', body: {
        'items': [
          {
            'city': mekke ? 'mekke' : 'medine',
            'day': id,
            'gun': day.trim(),
            'hicri': hicri.trim(),
            for (final k in prayerKeys) k: (times[k] ?? '').trim(),
          },
        ],
      });
      return;
    }
    await _db.collection(col).doc(id).set({
      'date': id,
      'day': day.trim(),
      'hicri': hicri.trim(),
      for (final k in prayerKeys) k: (times[k] ?? '').trim(),
      'manual': true,
    });
    await AuditLog.write(
      action: AuditAction.contentUpdate,
      actor: actor,
      targetType: 'prayer_times',
      targetId: '$col/$id',
      targetName: id,
      details: {'city': mekke ? 'mekke' : 'medine', ...times},
    );
  }

  /// Elle düzeltmeyi kaldırır; o gün yeniden otomatik hesaplanır.
  Future<void> resetPrayer({required UserModel actor, required bool mekke, required DateTime date}) async {
    final id = ymd(date);
    final col = collectionOf(mekke);
    if (CcApi.on) {
      await CcApi.c.delete('/admin/prayer-times/${mekke ? 'mekke' : 'medine'}/$id');
      return;
    }
    await _db.collection(col).doc(id).delete();
    await AuditLog.write(
      action: AuditAction.contentUpdate,
      actor: actor,
      targetType: 'prayer_times',
      targetId: '$col/$id',
      targetName: id,
      details: {'city': mekke ? 'mekke' : 'medine', 'reset': 'otomatik'},
    );
  }

  // ------------------------------------------------------------------ değerlendirmeler
  static const reviewLimit = 300;

  Future<List<CcReviewItem>> loadReviews() async {
    if (CcApi.on) {
      final rows = await CcApi.items('/shop-reviews', query: {'limit': '$reviewLimit'});
      final names = <String, String>{};
      try {
        for (final sh in await ShopService.instance.forAdmin(isSuper: true)) {
          names[sh.id] = sh.name;
        }
      } catch (e) {
        debugPrint('CcModerationService.loadReviews dükkanlar: $e');
      }
      return [
        for (final m in rows)
          CcReviewItem(
            txId: toStr(m['tx_id']),
            shopId: toStr(m['shop_id']),
            shopName: names[toStr(m['shop_id'])] ?? '',
            rating: toInt(m['rating']).clamp(0, 5),
            comment: toStr(m['comment']),
            complaint: m['complaint'] == true,
            createdAt: toDateTime(m['created_at']),
          ),
      ];
    }
    final snap = await _db.collection('shop_reviews').orderBy('created_at', descending: true).limit(reviewLimit).get();
    final names = <String, String>{};
    try {
      final shops = await _db.collection('shops').get();
      for (final s in shops.docs) {
        names[s.id] = toStr(s.data()['name']);
      }
    } catch (e) {
      debugPrint('CcModerationService.loadReviews dükkanlar: $e');
    }
    return [
      for (final d in snap.docs)
        CcReviewItem(
          txId: d.id,
          shopId: toStr(d.data()['shop_id']),
          shopName: names[toStr(d.data()['shop_id'])] ?? '',
          rating: toInt(d.data()['rating']).clamp(0, 5),
          comment: toStr(d.data()['comment']),
          complaint: d.data()['complaint'] == true,
          createdAt: toDateTime(d.data()['created_at']),
        ),
    ];
  }

  Future<void> deleteReview({required UserModel actor, required CcReviewItem review}) async {
    if (CcApi.on) {
      await CcApi.c.delete('/shop-reviews/${Uri.encodeComponent(review.txId)}'); // sunucu denetim kaydı yazar
      return;
    }
    await _db.collection('shop_reviews').doc(review.txId).delete();
    await AuditLog.write(
      action: AuditAction.reviewModerate,
      actor: actor,
      targetType: 'shop_review',
      targetId: review.txId,
      targetName: review.shopName,
      details: {'op': 'delete', 'shop_id': review.shopId, 'rating': review.rating, 'has_comment': review.comment.isNotEmpty},
    );
  }
}
