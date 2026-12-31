import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../auth/models/user_model.dart';
import '../models/coupon.dart';
import '../models/point_adjustment.dart';
import '../models/shop_review.dart';
import '../models/shop_token.dart';
import '../models/shop_transaction.dart';
import 'esnaf_repository.dart';
import 'esnaf_service.dart' show EsnafService;

/// Firestore uygulaması (eski `EsnafService` gövdesi; davranış aynı).
///
/// Güvenlik `firestore.rules` içinde:
/// - `shop_tokens`: misafir yalnız kendi adına oluşturur; esnaf id ile tek tek okur.
/// - `shop_transactions/{tokenId}`: yalnız esnaf, kendi dükkanı adına, 3 dakikadan
///   yeni ve kendisine ait bir kod ile açabilir. Aynı id ikinci kez oluşturulamaz.
class FirebaseEsnafRepository implements EsnafRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _tokens => _db.collection('shop_tokens');
  CollectionReference<Map<String, dynamic>> get _tx => _db.collection('shop_transactions');
  CollectionReference<Map<String, dynamic>> get _adj => _db.collection('point_adjustments');
  CollectionReference<Map<String, dynamic>> get _coupons => _db.collection('coupons');
  CollectionReference<Map<String, dynamic>> get _redemptions => _db.collection('coupon_redemptions');
  CollectionReference<Map<String, dynamic>> get _reviews => _db.collection('shop_reviews');

  @override
  String get currentUid => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  Future<ShopToken> createToken({
    required UserModel guest,
    String agencyName = '',
    String tripName = '',
    int pointsAvailable = 0,
    String couponId = '',
  }) async {
    final ref = _tokens.doc();
    final token = ShopToken(
      id: ref.id,
      guestUid: guest.id,
      guestName: EsnafService.shortName(guest.userName),
      agencyId: guest.agencyId ?? '',
      agencyName: agencyName,
      tripName: tripName,
      // Kural üst sınırı (firestore.rules shop_tokens).
      pointsAvailable: pointsAvailable.clamp(0, 100000),
      couponId: couponId,
    );
    await ref.set(token.toCreateMap());
    return token;
  }

  @override
  Stream<ShopToken?> watchToken(String id) =>
      _tokens.doc(id).snapshots().map((d) => d.exists ? ShopToken.fromFirestore(d) : null);

  @override
  Stream<ShopTransaction?> watchTransaction(String id) =>
      _tx.doc(id).snapshots().map((d) => d.exists ? ShopTransaction.fromFirestore(d) : null);

  @override
  Stream<List<ShopTransaction>> guestTransactions(String guestUid) => _tx
      .where('guest_uid', isEqualTo: guestUid)
      .orderBy('created_at', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(ShopTransaction.fromFirestore).toList());

  @override
  Future<int> guestPointsBalance(String guestUid) async {
    final adjF = _adjustmentsQuery(guestUid).get().then<List<PointAdjustment>>(
      (s) => s.docs.map(PointAdjustment.fromFirestore).toList(),
      onError: (Object e) {
        // Elle puan kayıtları okunamazsa alışveriş bakiyesiyle devam edilir
        // (eksik bakiye "puanla öde" sınırını yalnız düşürür, aşmaz).
        debugPrint('guestPointsBalance: point_adjustments okunamadı: $e');
        return const <PointAdjustment>[];
      },
    );
    final s = await _tx.where('guest_uid', isEqualTo: guestUid).limit(500).get();
    final adj = await adjF;
    return EsnafService.balanceOf(s.docs.map(ShopTransaction.fromFirestore), adj);
  }

  Query<Map<String, dynamic>> _adjustmentsQuery(String guestUid) =>
      _adj.where('guest_uid', isEqualTo: guestUid).limit(500);

  @override
  Stream<List<PointAdjustment>> guestAdjustments(String guestUid) => _adjustmentsQuery(guestUid).snapshots().map(
        (s) => s.docs.map(PointAdjustment.fromFirestore).toList()..sort(EsnafService.newestFirst),
      );

  @override
  Future<List<Coupon>> usableCoupons(UserModel guest, {String? shopId}) async {
    final agency = guest.agencyId ?? '';
    final results = await Future.wait([
      _coupons
          .where('active', isEqualTo: true)
          .where('agency_id', whereIn: [Coupon.all, if (agency.isNotEmpty) agency])
          .get(),
      _redemptions.where('guest_uid', isEqualTo: guest.id).get(),
    ]);
    final used = results[1].docs.map((d) => (d.data()['coupon_id'] ?? '').toString()).toSet();
    final now = DateTime.now();
    return results[0]
        .docs
        .map(Coupon.fromFirestore)
        .where((c) => c.isLiveAt(now) && !used.contains(c.code) && (shopId == null || c.appliesToShop(shopId)))
        .toList()
      ..sort((a, b) => (a.validUntil ?? DateTime(2100)).compareTo(b.validUntil ?? DateTime(2100)));
  }

  @override
  Stream<ShopTransaction> newGuestTransactions() {
    // Oturum değişince dinleme yenilenir; yalnız en son işlem dinlenir (limit 1). Önbellekten
    // gelen ilk görüntü ve abonelikten önceki kayıtlar yayılmaz.
    late StreamController<ShopTransaction> c;
    StreamSubscription<User?>? authSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? txSub;
    String? uid;
    final seen = <String>{};
    var primed = false;
    var since = DateTime.now();

    void onSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
      if (!primed) {
        if (snap.metadata.isFromCache) return;
        primed = true;
        since = DateTime.now().subtract(const Duration(minutes: 1));
        seen.addAll(snap.docs.map((d) => d.id));
        return;
      }
      for (final doc in snap.docs) {
        if (!seen.add(doc.id)) continue;
        final tx = ShopTransaction.fromFirestore(doc);
        final created = tx.createdAt;
        if (created != null && created.isBefore(since)) continue;
        if (!c.isClosed) c.add(tx);
      }
    }

    void onUser(User? user) {
      final u = user?.uid;
      if (u == uid) return;
      uid = u;
      txSub?.cancel();
      txSub = null;
      seen.clear();
      primed = false;
      if (u == null) return;
      txSub = _tx
          .where('guest_uid', isEqualTo: u)
          .orderBy('created_at', descending: true)
          .limit(1)
          .snapshots()
          .listen(onSnapshot, onError: (Object e) => debugPrint('newGuestTransactions: $e'));
    }

    c = StreamController<ShopTransaction>.broadcast(
      onListen: () => authSub ??= FirebaseAuth.instance.authStateChanges().listen(onUser),
      onCancel: () {
        authSub?.cancel();
        txSub?.cancel();
        authSub = null;
        txSub = null;
        uid = null;
      },
    );
    return c.stream;
  }

  @override
  Stream<Map<String, ShopReview>> guestReviews(String guestUid) => _reviews
      .where('guest_uid', isEqualTo: guestUid)
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: ShopReview.fromFirestore(d)});

  @override
  Stream<Map<String, ShopReview>> shopReviews(String shopId) => _reviews
      .where('shop_id', isEqualTo: shopId)
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: ShopReview.fromFirestore(d)});

  @override
  Future<void> submitReview(ShopReview review) => _reviews.doc(review.txId).set(review.toCreateMap());

  @override
  Future<ShopToken?> fetchToken(String id) async {
    final d = await _tokens.doc(id).get();
    return d.exists ? ShopToken.fromFirestore(d) : null;
  }

  @override
  Future<Coupon?> fetchCoupon(String code) async {
    final d = await _coupons.doc(code).get();
    return d.exists ? Coupon.fromFirestore(d) : null;
  }

  /// Kuponlu işlemde ([tx.couponId] dolu, [coupon] = okunan kupon) AYNI batch'te:
  /// - `coupon_redemptions/{CODE}_{guestUid}` oluşturulur (misafir başına tek kullanım;
  ///   belge zaten varsa batch reddedilir),
  /// - `coupons/{CODE}` → used_count = okunan + 1, last_tx_id = token id.
  @override
  Future<ShopTransaction> recordTransaction({
    required ShopToken token,
    required ShopTransaction tx,
    Coupon? coupon,
  }) async {
    final batch = _db.batch();
    batch.set(_tx.doc(token.id), tx.toCreateMap(tokenId: token.id));
    if (tx.couponId.isNotEmpty) {
      if (coupon == null || coupon.code != tx.couponId) {
        throw ArgumentError('Kuponlu işlem için kupon belgesi gerekli');
      }
      batch.set(_redemptions.doc(CouponRedemption.docId(coupon.code, tx.guestUid)), {
        'coupon_id': coupon.code,
        'guest_uid': tx.guestUid,
        'shop_id': tx.shopId,
        'tx_id': token.id,
        'discount': tx.couponDiscount,
        'created_at': FieldValue.serverTimestamp(),
      });
      batch.update(_coupons.doc(coupon.code), {
        'used_count': coupon.usedCount + 1,
        'last_tx_id': token.id,
      });
    }
    batch.update(_tokens.doc(token.id), {
      'used': true,
      'used_by_shop': tx.shopId,
      'used_by_shop_name': tx.shopName,
      'used_at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return tx;
  }

  @override
  Future<void> cancelTransaction(String id, String reason) => _tx.doc(id).update({
        'status': ShopTransaction.statusCancelled,
        'cancel_reason': reason,
        'cancelled_at': FieldValue.serverTimestamp(),
      });

  @override
  Stream<List<ShopTransaction>> shopTransactions(String shopId, {DateTime? from, int limit = 300}) {
    Query<Map<String, dynamic>> q = _tx.where('shop_id', isEqualTo: shopId);
    if (from != null) q = q.where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(from));
    return q
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(ShopTransaction.fromFirestore).toList());
  }

  @override
  Future<List<ShopTransaction>> agencyTransactions(String agencyId, {DateTime? from}) async {
    Query<Map<String, dynamic>> q = agencyId.isEmpty ? _tx : _tx.where('guest_agency_id', isEqualTo: agencyId);
    if (from != null) q = q.where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(from));
    final s = await q.orderBy('created_at', descending: true).limit(1000).get();
    return s.docs.map(ShopTransaction.fromFirestore).toList();
  }
}
