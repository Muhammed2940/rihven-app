import 'dart:async';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../../../core/backend/session_store.dart';
import '../../auth/models/user_model.dart';
import '../models/coupon.dart';
import '../models/point_adjustment.dart';
import '../models/shop_review.dart';
import '../models/shop_token.dart';
import '../models/shop_transaction.dart';
import 'esnaf_repository.dart';

/// PHP API uygulaması (API_SOZLESME §7.2). Para ve puan SUNUCUDA hesaplanır:
/// - `POST /v1/shop-transactions` yalnız `token_id`, `amount_gross`, `payment_method`, `note` alır;
///   indirim, kupon, net ve puan alanları gönderilse de yok sayılır. Kod satır kilidiyle tek
///   kullanımlıktır (aynı QR iki kez işlenemez), kupon `max_uses` ve puan bakiyesi yarışa dayanıklıdır.
/// - Canlı akışlar `RealtimeHub` kanallarıyla yenilenir: misafir `user:<uid>`, esnaf `esnaf:<shopId>`.
class ApiEsnafRepository implements EsnafRepository {
  ApiEsnafRepository({ApiClient? client, RealtimeHub? hub, SessionStore? session})
      : _client = client,
        _hub = hub,
        _session = session;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final SessionStore? _session;
  ApiClient get _api => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;
  SessionStore get _store => _session ?? SessionStore.instance;

  static String _seg(String s) => Uri.encodeComponent(s);
  static String _iso(DateTime t) => t.toUtc().toIso8601String();

  static ShopTransaction _tx(Map<String, dynamic> m) => ShopTransaction.fromMap('${m['id'] ?? ''}', m);
  static ShopToken _token(Map<String, dynamic> m) => ShopToken.fromMap('${m['id'] ?? ''}', m);
  static ShopReview _review(Map<String, dynamic> m) => ShopReview.fromMap('${m['tx_id'] ?? ''}', m);
  static PointAdjustment _adj(Map<String, dynamic> m) => PointAdjustment.fromMap('${m['id'] ?? ''}', m);
  static Coupon _coupon(Map<String, dynamic> m) => Coupon.fromMap('${m['code'] ?? m['id'] ?? ''}', m);

  /// Misafirin kendi kanalı (oturumdaki uid; yoksa verilen).
  String _userChannel([String? uid]) => 'user:${(uid == null || uid.isEmpty) ? (_store.uid ?? '') : uid}';

  Future<T?> _orNull<T>(Future<T> f) async {
    try {
      return await f;
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  static bool _sameList<T>(List<T> a, List<T> b, String Function(T) key) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (key(a[i]) != key(b[i])) return false;
    }
    return true;
  }

  @override
  String get currentUid => _store.uid ?? '';

  // ---------------------------------------------------------------- misafir
  @override
  Future<ShopToken> createToken({
    required UserModel guest,
    String agencyName = '',
    String tripName = '',
    int pointsAvailable = 0,
    String couponId = '',
  }) async {
    // Ad kısaltma, acente adı ve puan bakiyesi sunucuda; istemci yalnız kupon ve sefer adını yollar.
    final j = ApiClient.asMap(await _api.post('/shop-tokens', body: {
      if (couponId.isNotEmpty) 'coupon_id': couponId,
      if (tripName.isNotEmpty) 'trip_name': tripName,
    }));
    return _token(ApiClient.asMap(j['token']));
  }

  Future<ShopToken?> _getToken(String id) =>
      _orNull(_api.getMap('/shop-tokens/${_seg(id)}').then((j) => _token(ApiClient.asMap(j['token']))));

  @override
  Stream<ShopToken?> watchToken(String id) => _rt.refreshing<ShopToken?>(
        [_userChannel()],
        () => _getToken(id),
        equals: (a, b) => a?.id == b?.id && a?.used == b?.used,
      );

  Future<ShopTransaction?> _getTx(String id) => _orNull(
        _api.getMap('/shop-transactions/${_seg(id)}').then((j) => _tx(ApiClient.asMap(j['transaction']))),
      );

  @override
  Stream<ShopTransaction?> watchTransaction(String id) => _rt.refreshing<ShopTransaction?>(
        [_userChannel()],
        () => _getTx(id),
        equals: (a, b) => a?.id == b?.id && a?.status == b?.status,
      );

  Future<Map<String, dynamic>> _wallet() => _api.getMap('/me/wallet');

  @override
  Stream<List<ShopTransaction>> guestTransactions(String guestUid) => _rt.refreshing<List<ShopTransaction>>(
        [_userChannel(guestUid)],
        () async => ApiClient.asList((await _wallet())['transactions']).map(_tx).toList(),
        equals: (a, b) => _sameList<ShopTransaction>(a, b, (t) => '${t.id}/${t.status}'),
      );

  @override
  Future<int> guestPointsBalance(String guestUid) async {
    final b = (await _wallet())['balance'];
    return b is num ? b.toInt() : 0;
  }

  @override
  Stream<List<PointAdjustment>> guestAdjustments(String guestUid) => _rt.refreshing<List<PointAdjustment>>(
        [_userChannel(guestUid)],
        () async => ApiClient.asList((await _wallet())['adjustments']).map(_adj).toList(),
        equals: (a, b) => _sameList<PointAdjustment>(a, b, (x) => '${x.id}/${x.reverted}'),
      );

  @override
  Future<List<Coupon>> usableCoupons(UserModel guest, {String? shopId}) async =>
      (await _api.getList('/me/coupons', query: {'shop_id': ?shopId})).map(_coupon).toList();

  @override
  Stream<ShopTransaction> newGuestTransactions() {
    // `user:<uid>` kanalındaki "shop_tx_created" olayları: abonelikten SONRA gelenler yayılır.
    late StreamController<ShopTransaction> c;
    StreamSubscription<String?>? authSub;
    StreamSubscription<RtEvent>? rtSub;
    String? uid;

    void follow(String? u) {
      if (u == uid) return;
      uid = u;
      rtSub?.cancel();
      rtSub = null;
      if (u == null || u.isEmpty) return;
      rtSub = _rt.watch('user:$u').listen((e) async {
        final ref = e.refId ?? '';
        if (e.kind != 'shop_tx_created' || ref.isEmpty) return;
        try {
          final tx = await _getTx(ref);
          if (tx != null && !c.isClosed) c.add(tx);
        } catch (_) {
          // Bildirim için; okunamazsa sessizce geçilir.
        }
      }, onError: (Object _) {});
    }

    c = StreamController<ShopTransaction>.broadcast(
      onListen: () {
        follow(_store.uid);
        authSub ??= _store.changes.listen(follow);
      },
      onCancel: () {
        authSub?.cancel();
        rtSub?.cancel();
        authSub = null;
        rtSub = null;
        uid = null;
      },
    );
    return c.stream;
  }

  // ---------------------------------------------------------------- değerlendirme
  static Map<String, ShopReview> _reviewMap(Iterable<Map<String, dynamic>> l) => {
        for (final m in l) '${m['tx_id']}': _review(m),
      };

  static bool _sameReviews(Map<String, ShopReview> a, Map<String, ShopReview> b) =>
      a.length == b.length && a.keys.every(b.containsKey);

  @override
  Stream<Map<String, ShopReview>> guestReviews(String guestUid) => _rt.refreshing<Map<String, ShopReview>>(
        [_userChannel(guestUid)],
        () async => _reviewMap(ApiClient.asList((await _wallet())['reviews'])),
        equals: _sameReviews,
      );

  @override
  Stream<Map<String, ShopReview>> shopReviews(String shopId) => _rt.refreshing<Map<String, ShopReview>>(
        ['esnaf:$shopId'],
        () async => _reviewMap(await _api.getList('/shop-reviews', query: {'shop_id': shopId})),
        equals: _sameReviews,
      );

  @override
  Future<void> submitReview(ShopReview review) => _api.post('/shop-reviews', body: {
        'tx_id': review.txId,
        'rating': review.rating,
        'comment': review.comment.length > ShopReview.maxComment
            ? review.comment.substring(0, ShopReview.maxComment)
            : review.comment,
        'complaint': review.complaint,
      });

  // ---------------------------------------------------------------- esnaf
  @override
  Future<ShopToken?> fetchToken(String id) => _getToken(id);

  @override
  Future<Coupon?> fetchCoupon(String code) =>
      _orNull(_api.getMap('/coupons/${_seg(code)}').then((j) => _coupon(ApiClient.asMap(j['coupon']))));

  @override
  Future<ShopTransaction> recordTransaction({
    required ShopToken token,
    required ShopTransaction tx,
    Coupon? coupon,
  }) async {
    final j = ApiClient.asMap(await _api.post('/shop-transactions', body: {
      'token_id': token.id,
      'amount_gross': tx.amountGross,
      'payment_method': tx.paymentMethod,
      if (tx.note.isNotEmpty) 'note': tx.note,
    }));
    return _tx(ApiClient.asMap(j['transaction']));
  }

  @override
  Future<void> cancelTransaction(String id, String reason) =>
      _api.post('/shop-transactions/${_seg(id)}/cancel', body: {'reason': reason});

  @override
  Stream<List<ShopTransaction>> shopTransactions(String shopId, {DateTime? from, int limit = 300}) =>
      _rt.refreshing<List<ShopTransaction>>(
        ['esnaf:$shopId'],
        () async => (await _api.getList('/shop-transactions', query: {
          'shop_id': shopId,
          if (from != null) 'from': _iso(from),
          'limit': '$limit',
        }))
            .map(_tx)
            .toList(),
        equals: (a, b) => _sameList<ShopTransaction>(a, b, (t) => '${t.id}/${t.status}'),
      );

  // ---------------------------------------------------------------- yönetici
  @override
  Future<List<ShopTransaction>> agencyTransactions(String agencyId, {DateTime? from}) async =>
      (await _api.getList('/shop-transactions', query: {
        if (agencyId.isNotEmpty) 'guest_agency_id': agencyId,
        if (from != null) 'from': _iso(from),
        'limit': '1000',
      }))
          .map(_tx)
          .toList();
}
