import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/core/utils/crash_reporting.dart';
import 'package:umrerehberim/features/auth/data/api_auth_service.dart';
import 'package:umrerehberim/features/konaklama/data/api_konaklama_repository.dart';
import 'package:umrerehberim/features/konaklama/models/konaklama_model.dart';

/// P8: `BACKEND=api` derlemesinde Firebase'e kalan son yolların kapatılması
/// (konaklama, esnaf girişi, Firebase köprüsü, Crashlytics).
http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> calls;
  late Future<http.Response> Function(http.Request) handler;
  late ApiClient api;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    calls = [];
    final store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
    api = ApiClient(
      httpClient: MockClient((req) {
        calls.add(req);
        return handler(req);
      }),
      store: store,
    );
  });

  tearDown(() {
    BackendConfig.debugApiBaseOverride = null;
    BackendConfig.debugKindOverride = null;
    BackendConfig.debugFeaturesOverride = null;
    ApiAuthService.debugClient = null;
  });

  group('Firebase köprüsü ve Crashlytics', () {
    test('tam API kipinde firebase_token yok sayılır, karışık kipte köprü açılır', () {
      BackendConfig.debugKindOverride = BackendKind.api;
      expect(ApiAuthService.shouldBridgeFirebase('tok'), isFalse);
      expect(CrashReporting.usesCrashlytics, isFalse);

      BackendConfig.debugKindOverride = BackendKind.firebase;
      BackendConfig.debugFeaturesOverride = {BackendFeature.auth};
      expect(ApiAuthService.shouldBridgeFirebase('tok'), isTrue);
      expect(ApiAuthService.shouldBridgeFirebase(''), isFalse);
      expect(CrashReporting.usesCrashlytics, isTrue);
    });
  });

  group('ApiKonaklamaRepository', () {
    const bilgi = KonaklamaBilgisi(telefon: '555', acilAd: 'Ali');

    test('kendi kaydı /me/konaklama; başkası /users/{uid}/konaklama', () async {
      handler = (_) async => _json(200, {
            'konaklama': {'telefon': '555', 'acil_ad': 'Ali', 'mekke': {'ad': 'Otel'}},
          });
      final repo = ApiKonaklamaRepository(client: api, sessionUid: () => 'u1');
      final me = await repo.getir('u1');
      expect(calls.last.url.path, '/v1/me/konaklama');
      expect(me?.telefon, '555');
      expect(me?.mekke.ad, 'Otel');

      await repo.getir('u9');
      expect(calls.last.url.path, '/v1/users/u9/konaklama');
    });

    test('kayıt yoksa (null) ya da uç yoksa (404) null döner', () async {
      final repo = ApiKonaklamaRepository(client: api, sessionUid: () => 'u1');
      handler = (_) async => _json(200, {'konaklama': null});
      expect(await repo.getir('u1'), isNull);
      handler = (_) async => _json(404, {'error': 'not_found'});
      expect(await repo.getir('u1'), isNull);
    });

    test('kaydet PUT gövdesi, sil DELETE (404 sessiz)', () async {
      handler = (_) async => _json(200, {'konaklama': bilgi.toJson()});
      final repo = ApiKonaklamaRepository(client: api, sessionUid: () => 'u1');
      await repo.kaydet('u1', bilgi);
      expect(calls.last.method, 'PUT');
      expect(calls.last.url.path, '/v1/me/konaklama');
      final body = jsonDecode(calls.last.body) as Map<String, dynamic>;
      expect((body['konaklama'] as Map)['acil_ad'], 'Ali');

      handler = (_) async => _json(404, {'error': 'not_found'});
      await repo.sil('u1');
      expect(calls.last.method, 'DELETE');

      handler = (_) async => _json(500, {'error': 'server_error'});
      expect(() => repo.sil('u1'), throwsA(isA<ApiException>()));
    });
  });

  group('ApiAuthService.merchant', () {
    test('kod büyük harf ve kırpılmış, PIN ve cihaz gönderilir', () async {
      ApiAuthService.debugClient = api;
      handler = (req) async => _json(200, {
            'access_token': 'A2',
            'refresh_token': 'R2',
            'expires_in': 900,
            'me': {
              'user': {'id': 'e1', 'user_type': 'esnaf', 'user_name': 'Dükkan', 'shop_id': 's1'},
            },
          });
      final r = await ApiAuthService.merchant(' k7mxqp ', '482913');
      final req = calls.single;
      expect(req.url.path, '/v1/auth/merchant');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body['merchant_code'], 'K7MXQP');
      expect(body['pin'], '482913');
      expect(body['device'], isA<Map<String, dynamic>>());
      expect(r.me.user.isMerchant, isTrue);
    });
  });

  group('ClientErrorReporter', () {
    test('aynı hata bir kez, parti halinde oturumsuz gönderilir', () async {
      handler = (_) async => _json(202, {'ok': true});
      final r = ClientErrorReporter(client: api, debounce: const Duration(days: 1));
      final st = StackTrace.current;
      r.record(StateError('x'), st, fatal: true, reason: 'acilis');
      r.record(StateError('x'), st, fatal: true, reason: 'acilis');
      r.record(ArgumentError('y'), null);
      expect(r.pending.length, 2);
      await r.flush();
      final req = calls.single;
      expect(req.url.path, '/v1/client-errors');
      expect(req.headers['authorization'], isNull);
      final items = (jsonDecode(req.body) as Map)['items'] as List;
      expect(items.length, 2);
      expect((items.first as Map)['reason'], 'acilis');
      expect((items.first as Map)['fatal'], isTrue);
      expect(r.pending, isEmpty);
    });

    test('uç yoksa (404) kapanır, bir daha istek atılmaz', () async {
      handler = (_) async => _json(404, {'error': 'not_found'});
      final r = ClientErrorReporter(client: api, debounce: const Duration(days: 1));
      r.record(StateError('a'), null);
      await r.flush();
      r.record(StateError('b'), null);
      await r.flush();
      expect(calls.length, 1);
      expect(r.pending, isEmpty);
    });

    test('oturum başına üst sınır', () {
      final r = ClientErrorReporter(client: api, debounce: const Duration(days: 1));
      for (var i = 0; i < ClientErrorReporter.maxPerSession + 5; i++) {
        r.record(StateError('e$i'), null);
      }
      expect(r.pending.length, ClientErrorReporter.maxPerSession);
    });
  });
}
