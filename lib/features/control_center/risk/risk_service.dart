import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_utils.dart';
import '../../auth/models/user_model.dart';
import '../../esnaf/models/shop_transaction.dart';
import '../finance/finance_service.dart';
import '../../auth/data/user_repository.dart';
import '../shared/audit_log.dart';
import '../shared/cc_api.dart';
import 'risk_engine.dart';

/// `risk_reviews/{alarmId}`.
class RiskReview {
  final String alarmId;
  final String status;
  final String note;
  final String reviewedBy;
  final String reviewedByName;
  final DateTime? reviewedAt;

  const RiskReview({
    required this.alarmId,
    required this.status,
    required this.note,
    required this.reviewedBy,
    required this.reviewedByName,
    required this.reviewedAt,
  });

  factory RiskReview.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
      RiskReview.fromMap(doc.id, doc.data() ?? const {});

  factory RiskReview.fromMap(String id, Map<String, dynamic> d) {
    return RiskReview(
      alarmId: toStr(d['alarm_id'], id),
      status: toStr(d['status'], RiskStatus.reviewed),
      note: toStr(d['note']),
      reviewedBy: toStr(d['reviewed_by']),
      reviewedByName: toStr(d['reviewed_by_name']),
      reviewedAt: toDateTime(d['reviewed_at']),
    );
  }
}

class RiskData {
  final List<RiskAlarm> alarms;
  final Map<String, RiskReview> reviews;
  const RiskData({required this.alarms, required this.reviews});
}

class CcRiskService {
  CcRiskService._();
  static final CcRiskService instance = CcRiskService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  // API kipi: /v1/admin/risk-reviews*, /v1/point-adjustments?from, /v1/coupons,
  // /v1/shop-transactions/{id}/cancel. Denetim kaydı sunucuda.
  Future<Map<String, RiskReview>> reviews() async {
    if (CcApi.on) {
      return {
        for (final m in await CcApi.items('/admin/risk-reviews')) '${m['alarm_id']}': RiskReview.fromMap('${m['alarm_id']}', m),
      };
    }
    final s = await _db.collection('risk_reviews').get();
    return {for (final d in s.docs) d.id: RiskReview.fromFirestore(d)};
  }

  /// [computeAlarms] yalnız süper admin için true (destek işlem verisini okuyamaz).
  Future<RiskData> load({required bool computeAlarms}) async {
    if (!computeAlarms) return RiskData(alarms: const [], reviews: await reviews());
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: RiskRules.windowDays));
    if (CcApi.on) {
      final r = await Future.wait<Object>([
        CcFinanceService.instance.transactions(from, now.add(const Duration(days: 1))),
        CcApi.items('/point-adjustments', query: {'from': from.toUtc().toIso8601String(), 'limit': '5000'}),
        CcApi.items('/coupons'),
        reviews(),
      ]);
      final grants = [for (final m in r[1] as List<Map<String, dynamic>>) RiskGrant.fromMap('${m['id']}', m)];
      final coupons = [for (final m in r[2] as List<Map<String, dynamic>>) RiskCoupon.fromMap('${m['code']}', m)];
      return RiskData(
        alarms: RiskEngine(
          txs: r[0] as List<FinTx>,
          grants: grants,
          coupons: coupons,
          adminNames: await _userNames(grants.map((g) => g.createdBy).toSet()),
        ).run(),
        reviews: r[3] as Map<String, RiskReview>,
      );
    }
    final ts = Timestamp.fromDate(from);
    final results = await Future.wait<Object>([
      CcFinanceService.instance.transactions(from, now.add(const Duration(days: 1))),
      _db.collection('point_adjustments').where('created_at', isGreaterThanOrEqualTo: ts).get(),
      _db.collection('coupons').get(),
      reviews(),
    ]);
    final grants = [
      for (final d in (results[1] as QuerySnapshot<Map<String, dynamic>>).docs) RiskGrant.fromMap(d.id, d.data()),
    ];
    final coupons = [
      for (final d in (results[2] as QuerySnapshot<Map<String, dynamic>>).docs) RiskCoupon.fromMap(d.id, d.data()),
    ];
    final adminNames = await _userNames(grants.map((g) => g.createdBy).toSet());
    final alarms = RiskEngine(
      txs: results[0] as List<FinTx>,
      grants: grants,
      coupons: coupons,
      adminNames: adminNames,
    ).run();
    return RiskData(alarms: alarms, reviews: results[3] as Map<String, RiskReview>);
  }

  Future<Map<String, String>> _userNames(Set<String> uids) async {
    final out = <String, String>{};
    await Future.wait([
      for (final uid in uids.where((u) => u.isNotEmpty))
        UserRepository.instance.getUserById(uid).then((u) {
          final n = u?.userName ?? '';
          if (n.isNotEmpty) out[uid] = n;
        }).catchError((_) {}),
    ]);
    return out;
  }

  Future<void> saveReview(RiskAlarm alarm, {required String status, required String note, required UserModel actor}) async {
    if (CcApi.on) {
      await CcApi.c.put('/admin/risk-reviews/${Uri.encodeComponent(alarm.id)}', body: {
        'alarm_type': alarm.type.name,
        'severity': alarm.severity.name,
        'status': status,
        'note': note,
      });
      return;
    }
    await _db.collection('risk_reviews').doc(alarm.id).set({
      'alarm_id': alarm.id,
      'status': status,
      'note': note,
      'reviewed_by': actor.id,
      'reviewed_by_name': actor.userName,
      'reviewed_at': FieldValue.serverTimestamp(),
      'alarm_type': alarm.type.name,
      'severity': alarm.severity.name,
    });
    await AuditLog.write(
      action: AuditAction.riskReview,
      actor: actor,
      targetType: 'risk_alarm',
      targetId: alarm.id,
      targetName: alarm.type.name,
      details: {'status': status, 'note': note, 'severity': alarm.severity.name},
    );
  }

  /// Süper admin: şüpheli işlemi iptal eder (kayıt silinmez, işaretlenir).
  Future<void> cancelTransaction(FinTx t, {required String reason, required UserModel actor, String alarmId = ''}) async {
    if (CcApi.on) {
      await CcApi.c.post('/shop-transactions/${Uri.encodeComponent(t.id)}/cancel', body: {'reason': reason, if (alarmId.isNotEmpty) 'alarm_id': alarmId});
      return;
    }
    await _db.collection('shop_transactions').doc(t.id).update({
      'status': ShopTransaction.statusCancelled,
      'cancel_reason': reason,
      'cancelled_at': FieldValue.serverTimestamp(),
    });
    await AuditLog.write(
      action: AuditAction.txCancel,
      actor: actor,
      targetType: 'shop_transaction',
      targetId: t.id,
      targetName: '${t.tx.shopName} · ${t.tx.guestName}',
      details: {'reason': reason, 'amount_gross': t.gross, 'source': 'risk', 'alarm_id': alarmId},
    );
  }
}
