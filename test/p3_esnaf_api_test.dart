import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/realtime_hub.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';
import 'package:umrerehberim/features/esnaf/data/api_esnaf_repository.dart';
import 'package:umrerehberim/features/esnaf/data/esnaf_service.dart';
import 'package:umrerehberim/features/esnaf/esnaf_config.dart';
import 'package:umrerehberim/features/esnaf/models/shop_review.dart';
import 'package:umrerehberim/features/esnaf/models/shop_token.dart';
import 'package:umrerehberim/features/esnaf/models/shop_transaction.dart';
import 'package:umrerehberim/features/shops/data/api_shop_repository.dart';
import 'package:umrerehberim/features/shops/models/shop_model.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

class _FakeHub extends RealtimeHub {
  final Map<String, StreamController<RtEvent>> ch = {};

  @override
  Stream<RtEvent> watch(String channel) =>
      ch.putIfAbsent(channel, () => StreamController<RtEvent>.broadcast()).stream;

  void fire(String channel, {String kind = 'x', String? ref}) =>
      ch[channel]?.add(RtEvent(seq: 1, channel: channel, kind: kind, refId: ref));

  @override
  void setForeground(bool foreground) {}

  @override
  Future<void> dispose() async {}
}

Map<String, Object?> _txJson(String id, {String status = 'ok', double net = 70, int earned = 0, int spent = 0}) => {
      'id': id,
      'shop_id': 's1',
      'shop_name': 'Hurmacı',
      'shop_agency_id': 'all',
      'guest_uid': 'u1',
      'guest_name': 'Ayşe D.',
      'guest_agency_id': 'ag1',
      'payment_method': spent > 0 ? 'puan' : 'nakit',
      'amount_gross': 100,
      'discount_percent': 10,
      'discount_amount': 10,
      'coupon_id': 'HOS20',
      'coupon_discount': 20,
      'amount_net': net,
      'points_spent': spent,
      'points_earned': earned,
      'status': status,
      'created_at': '2026-12-25T10:00:00Z',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> calls;
  late Future<http.Response> Function(http.Request) handler;
  late ApiClient api;
  late SessionStore store;
  late _FakeHub hub;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    calls = [];
    store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
    api = ApiClient(
      httpClient: MockClient((req) {
        calls.add(req);
        return handler(req);
      }),
      store: store,
    );
    hub = _FakeHub();
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  ApiEsnafRepository esnaf() => ApiEsnafRepository(client: api, hub: hub, session: store);

  group('ApiEsnafRepository', () {
    test('işlem kaydı: istemci yalnız kod, brüt, ödeme yolu ve not yollar; sunucunun hesabı döner', () async {
      handler = (_) async => _json(201, {'transaction': _txJson('tok1', net: 70, earned: 0)});
      const token = ShopToken(id: 'tok1', guestUid: 'u1', guestName: 'Ayşe D.', agencyId: 'ag1', couponId: 'HOS20');
      final local = ShopTransaction(
        id: 'tok1',
        shopId: 's1',
        shopName: 'Hurmacı',
        shopAgencyId: 'all',
        guestUid: 'u1',
        guestName: 'Ayşe D.',
        guestAgencyId: 'ag1',
        amountGross: 100,
        discountPercent: 99, // istemcide hile: sunucu yok sayar
        discountAmount: 99,
        amountNet: 1,
        paymentMethod: PaymentMethod.cash,
        pointsEarned: 9999,
        pointsSpent: 0,
        commissionPercent: 0,
        cashierUid: 'x',
        note: 'not',
        couponId: 'HOS20',
        couponDiscount: 50,
      );
      final saved = await esnaf().recordTransaction(token: token, tx: local);
      expect(calls.single.method, 'POST');
      expect(calls.single.url.path, '/v1/shop-transactions');
      expect(jsonDecode(calls.single.body), {'token_id': 'tok1', 'amount_gross': 100.0, 'payment_method': 'nakit', 'note': 'not'});
      expect(saved.amountNet, 70);
      expect(saved.couponDiscount, 20);
      expect(saved.pointsEarned, 0);
    });

    test('API hata kodları ApiException olarak gelir (aynı QR ikinci kez: code_used)', () async {
      handler = (_) async => _json(409, {'error': 'code_used', 'message': 'Bu kod zaten kullanıldı.'});
      const token = ShopToken(id: 'tok1', guestUid: 'u1', guestName: '', agencyId: 'ag1');
      final tx = ShopTransaction(
        id: 'tok1', shopId: 's1', shopName: '', shopAgencyId: 'all', guestUid: 'u1', guestName: '',
        guestAgencyId: 'ag1', amountGross: 10, discountPercent: 0, discountAmount: 0, amountNet: 10,
        paymentMethod: PaymentMethod.cash, pointsEarned: 0, pointsSpent: 0, commissionPercent: 0, cashierUid: '',
      );
      await expectLater(
        esnaf().recordTransaction(token: token, tx: tx),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'code_used').having((e) => e.statusCode, 's', 409)),
      );
    });

    test('kod oluşturma yalnız kupon ve sefer adını yollar; ad ve bakiye sunucudan', () async {
      handler = (_) async => _json(201, {
            'token': {
              'id': 'abc123def456abc123def456',
              'guest_uid': 'u1',
              'guest_name': 'Ayşe D.',
              'agency_id': 'ag1',
              'agency_name': 'Nur Turizm',
              'points_available': 180,
              'coupon_id': 'HOS20',
              'used': false,
              'created_at': '2026-12-25T10:00:00Z',
              'expires_at': '2026-12-25T10:03:00Z',
            },
          });
      final t = await esnaf().createToken(
        guest: UserModel(id: 'u1', userName: 'Ayşe Demir', userType: UserType.misafir, userTel: '', userTc: '', agencyId: 'ag1'),
        agencyName: 'ignored',
        pointsAvailable: 99999,
        couponId: 'HOS20',
      );
      expect(jsonDecode(calls.single.body), {'coupon_id': 'HOS20'});
      expect(t.pointsAvailable, 180);
      expect(t.guestName, 'Ayşe D.');
      expect(t.agencyName, 'Nur Turizm');
    });

    test('kod bulunamazsa null; izleme user:<uid> olayıyla yenilenir', () async {
      var used = false;
      handler = (req) async {
        if (req.url.path.endsWith('/shop-tokens/yok')) return _json(404, {'error': 'invalid_code'});
        return _json(200, {
          'token': {'id': 'tok1', 'guest_uid': 'u1', 'used': used, 'created_at': '2026-12-25T10:00:00Z'},
        });
      };
      expect(await esnaf().fetchToken('yok'), isNull);

      final seen = <bool>[];
      final sub = esnaf().watchToken('tok1').listen((t) => seen.add(t!.used));
      await pumpEventQueue();
      used = true;
      hub.fire('user:u1', kind: 'shop_tx_created', ref: 'tok1');
      await pumpEventQueue();
      await sub.cancel();
      expect(seen, [false, true]);
    });

    test('cüzdan: bakiye, işlemler, puan hareketleri ve değerlendirmeler /me/wallet', () async {
      handler = (_) async => _json(200, {
            'balance': 180,
            'transactions': [_txJson('t1', earned: 1), _txJson('t2', status: 'iptal')],
            'adjustments': [
              {'id': 'a1', 'guest_uid': 'u1', 'points': 100, 'reason': 'hediye', 'created_at': '2026-12-25T09:00:00Z'},
            ],
            'reviews': [
              {'tx_id': 't1', 'shop_id': 's1', 'guest_uid': 'u1', 'rating': 5, 'comment': 'iyi', 'complaint': false},
            ],
          });
      final r = esnaf();
      expect(await r.guestPointsBalance('u1'), 180);
      final txs = await r.guestTransactions('u1').first;
      expect(txs.map((t) => t.id), ['t1', 't2']);
      expect(txs[1].isCancelled, isTrue);
      expect((await r.guestAdjustments('u1').first).single.points, 100);
      final rev = await r.guestReviews('u1').first;
      expect(rev['t1']!.rating, 5);
      expect(calls.every((c) => c.url.path == '/v1/me/wallet'), isTrue);
    });

    test('esnaf işlem listesi: shop_id, from (UTC ISO), limit; esnaf:<id> olayıyla yenilenir', () async {
      var n = 1;
      handler = (_) async => _json(200, {
            'items': [for (var i = 0; i < n; i++) _txJson('t$i')],
          });
      final lists = <int>[];
      final sub = esnaf()
          .shopTransactions('s1', from: DateTime.utc(2026, 12, 25), limit: 500)
          .listen((l) => lists.add(l.length));
      await pumpEventQueue();
      expect(calls.first.url.queryParameters, {'shop_id': 's1', 'from': '2026-12-25T00:00:00.000Z', 'limit': '500'});
      n = 2;
      hub.fire('esnaf:s1');
      await pumpEventQueue();
      await sub.cancel();
      expect(lists, [1, 2]);
    });

    test('iptal, değerlendirme, kupon ve acente raporu uç noktaları', () async {
      handler = (req) async {
        if (req.url.path == '/v1/me/coupons') {
          return _json(200, {
            'items': [
              {'id': 'HOS20', 'code': 'HOS20', 'title': 'Hoş geldin', 'type': 'percent', 'value': 20, 'agency_id': 'all',
               'shop_id': 'all', 'active': true, 'max_uses': 3, 'used_count': 1},
            ],
          });
        }
        if (req.url.path == '/v1/shop-transactions') return _json(200, {'items': [_txJson('t1')]});
        return _json(200, {'ok': true});
      };
      final r = esnaf();
      await r.cancelTransaction('t1', 'yanlış tutar');
      expect(calls.last.url.path, '/v1/shop-transactions/t1/cancel');
      expect(jsonDecode(calls.last.body), {'reason': 'yanlış tutar'});

      await r.submitReview(const ShopReview(
          txId: 't1', shopId: 's1', guestUid: 'u1', guestAgencyId: 'ag1', rating: 4, comment: 'güzel', complaint: true));
      expect(jsonDecode(calls.last.body), {'tx_id': 't1', 'rating': 4, 'comment': 'güzel', 'complaint': true});

      final coupons = await r.usableCoupons(
          UserModel(id: 'u1', userName: 'A', userType: UserType.misafir, userTel: '', userTc: '', agencyId: 'ag1'), shopId: 's1');
      expect(calls.last.url.queryParameters, {'shop_id': 's1'});
      expect(coupons.single.code, 'HOS20');
      expect(coupons.single.agencyId, 'all');

      await r.agencyTransactions('ag1', from: DateTime.utc(2026, 12, 1));
      expect(calls.last.url.queryParameters['guest_agency_id'], 'ag1');
      await r.agencyTransactions('');
      expect(calls.last.url.queryParameters.containsKey('guest_agency_id'), isFalse);
    });

    test('yeni alışveriş bildirimi: yalnız abonelikten sonraki shop_tx_created olayları', () async {
      handler = (req) async => _json(200, {'transaction': _txJson(req.url.pathSegments.last)});
      final got = <String>[];
      final sub = esnaf().newGuestTransactions().listen((t) => got.add(t.id));
      await pumpEventQueue();
      hub.fire('user:u1', kind: 'shop_review_created', ref: 'r1');
      hub.fire('user:u1', kind: 'shop_tx_created', ref: 'tx9');
      await pumpEventQueue();
      await sub.cancel();
      expect(got, ['tx9']);
      expect(calls.single.url.path, '/v1/shop-transactions/tx9');
    });
  });

  group('ApiShopRepository', () {
    Map<String, Object?> shop(String id, {int order = 0, String agency = 'all', bool active = true}) => {
          'id': id,
          'name': 'Dükkan $id',
          'agency_id': agency,
          'sort_order': order,
          'is_active': active,
          'discount_percent': 10,
        };

    test('misafir listesi aktif ve sıralı; yönetici: acente + tümüne açık birleşir', () async {
      handler = (req) async {
        final ag = req.url.queryParameters['agency_id'];
        if (ag == 'ag1') return _json(200, {'items': [shop('b', order: 1, agency: 'ag1'), shop('a', order: 0)]});
        if (ag == 'all') return _json(200, {'items': [shop('a', order: 0)]});
        return _json(200, {'items': [shop('z', order: 2, active: false), shop('a', order: 0)]});
      };
      final r = ApiShopRepository(client: api);
      final g = await r.forGuest('ag1');
      expect(calls.last.url.queryParameters, {'active': '1'});
      expect(g.map((s) => s.id), ['a']);
      final adm = await r.forAdmin(isSuper: false, agencyId: 'ag1');
      expect(adm.map((s) => s.id), ['a', 'b']);
      expect(adm.last.agencyId, 'ag1');
    });

    test('kaydet, sırala, aç/kapat, esnaf vitrini, görüntülenme', () async {
      handler = (req) async {
        if (req.method == 'POST' && req.url.path == '/v1/shops') return _json(201, {'shop': shop('yeni')});
        return _json(200, {'ok': true, 'shop': shop('s1')});
      };
      final r = ApiShopRepository(client: api);
      final id = await r.save(ShopModel(id: '', agencyId: 'all', name: 'Yeni'));
      expect(id, 'yeni');
      final body = jsonDecode(calls.last.body) as Map;
      expect(body['name'], 'Yeni');
      expect(body.containsKey('view_count'), isFalse);

      await r.saveOrder([ShopModel(id: 'b', agencyId: 'all', name: 'b'), ShopModel(id: 'a', agencyId: 'all', name: 'a')]);
      expect(calls.last.method, 'PUT');
      expect(jsonDecode(calls.last.body), {'ids': ['b', 'a']});

      await r.setActive('s1', false);
      expect(jsonDecode(calls.last.body), {'is_active': false});

      await r.updateMerchantInfo('s1', description: 'd', workingHours: '9-18', phone: '1', whatsapp: '2', logoBase64: '');
      expect(calls.last.method, 'PATCH');
      expect((jsonDecode(calls.last.body) as Map).keys.toSet(),
          {'description', 'working_hours', 'phone', 'whatsapp', 'logo_base64'});

      await r.recordView('s1');
      expect(calls.last.url.path, '/v1/shops/s1/view');
    });

    test('watchShop: 404 → null', () async {
      handler = (_) async => _json(404, {'error': 'not_found'});
      expect(await ApiShopRepository(client: api).watchShop('yok').first, isNull);
    });
  });

  group('EsnafService.calculate (sunucuyla aynı formül)', () {
    test('puanla ödeme: 1 puan = 5 kuruş, yukarı yuvarlanır', () {
      final r = EsnafService.calculate(gross: 100, discountPercent: 10, method: PaymentMethod.points, pointsAvailable: 0);
      expect(r.payable, 90);
      expect(r.pointsSpent, 1800);
      final k = EsnafService.calculate(gross: 10.01, discountPercent: 0, method: PaymentMethod.points, pointsAvailable: 0);
      expect(k.pointsSpent, 201);
    });
  });
}
