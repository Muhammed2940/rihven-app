import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/realtime_hub.dart';
import 'package:umrerehberim/core/backend/session_store.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test/umre-api/';
    BackendConfig.debugKindOverride = null;
    BackendConfig.debugFeaturesOverride = null;
  });

  tearDown(() {
    BackendConfig.debugApiBaseOverride = null;
    BackendConfig.debugKindOverride = null;
    BackendConfig.debugFeaturesOverride = null;
  });

  group('BackendConfig', () {
    test('varsayılan firebase; API uygulaması yoksa Firebase seçilir', () {
      expect(BackendConfig.isApi, isFalse);
      expect(BackendConfig.pick<String>(BackendFeature.trips, firebase: () => 'fb', api: () => 'api'), 'fb');
      BackendConfig.debugKindOverride = BackendKind.api;
      expect(BackendConfig.pick<String>(BackendFeature.trips, firebase: () => 'fb', api: () => 'api'), 'api');
      expect(BackendConfig.pick<String>(BackendFeature.trips, firebase: () => 'fb'), 'fb');
    });

    test('karışık mod ve https zorunluluğu', () {
      BackendConfig.debugFeaturesOverride = {BackendFeature.events};
      expect(BackendConfig.usesApi(BackendFeature.events), isTrue);
      expect(BackendConfig.usesApi(BackendFeature.trips), isFalse);
      BackendConfig.debugApiBaseOverride = 'http://api.test';
      expect(BackendConfig.usesApi(BackendFeature.events), isFalse);
    });

    test('adres sadeleşir', () {
      BackendConfig.debugApiBaseOverride = 'https://api.test/x/v1/';
      expect(BackendConfig.apiBase, 'https://api.test/x');
    });
  });

  group('ApiClient', () {
    test('giriş jetonları saklar, 401 gelince bir kez yeniler ve tekrar dener', () async {
      var refreshes = 0;
      final mock = MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/v1/auth/login')) {
          return _json(200, {
            'access_token': 'A1',
            'refresh_token': 'R1',
            'expires_in': 900,
            'me': {
              'user': {'id': 'u1'},
              'role': 'misafir',
            },
          });
        }
        if (path.endsWith('/v1/auth/refresh')) {
          refreshes++;
          expect(jsonDecode(req.body)['refresh_token'], 'R1');
          return _json(200, {'access_token': 'A2', 'refresh_token': 'R2', 'expires_in': 900});
        }
        if (path.endsWith('/v1/me')) {
          if (req.headers['authorization'] == 'Bearer A2') {
            return _json(200, {
              'user': {'id': 'u1'},
            });
          }
          return _json(401, {'error': 'token_expired', 'message': 'Süre doldu'});
        }
        return _json(404, {'error': 'not_found'});
      });
      final store = SessionStore();
      final api = ApiClient(httpClient: mock, store: store);

      await api.authenticate('/auth/login', {'login_id': '1234567', 'secret': '123456'});
      expect(store.uid, 'u1');
      expect(await store.refreshToken(), 'R1');

      final results = await Future.wait([api.getMap('/me'), api.getMap('/me'), api.getMap('/me')]);
      expect(results.every((r) => (r['user'] as Map)['id'] == 'u1'), isTrue);
      expect(refreshes, 1);
      expect(await store.refreshToken(), 'R2');
    });

    test('yenileme reddedilirse oturum silinir ve sessionExpired yayılır', () async {
      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/v1/auth/refresh')) return _json(401, {'error': 'invalid_refresh'});
        return _json(401, {'error': 'token_expired'});
      });
      final store = SessionStore();
      await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
      final api = ApiClient(httpClient: mock, store: store);
      final expired = expectLater(api.sessionExpired, emits(null));

      await expectLater(
        api.get('/me'),
        throwsA(isA<ApiException>().having((e) => e.isUnauthenticated, 'unauth', true)),
      );
      await expired;
      expect(await store.refreshToken(), isNull);
      expect(store.uid, isNull);
    });

    test('hata biçimi eşlenir; ağ hatası network olur', () async {
      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/boom')) throw http.ClientException('kopuk');
        return _json(429, {'error': 'rate_limited', 'message': 'Çok sık', 'retry_after': 30});
      });
      final api = ApiClient(httpClient: mock, store: SessionStore());
      await expectLater(
        api.get('/x', auth: false),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'rate_limited')
              .having((e) => e.retryAfter, 'retry', 30)
              .having((e) => e.message, 'message', 'Çok sık'),
        ),
      );
      await expectLater(
        api.get('/boom', auth: false),
        throwsA(isA<ApiException>().having((e) => e.isNetwork, 'net', true)),
      );
    });

    test('getCached: ETag gönderir, 304 gelince bellekteki gövdeyi döner', () async {
      final seen = <String?>[];
      var version = 1;
      final mock = MockClient((req) async {
        seen.add(req.headers['if-none-match']);
        final tag = '"v$version"';
        if (req.headers['if-none-match'] == tag) return http.Response('', 304, headers: {'etag': tag});
        return http.Response(
          jsonEncode({'v': version}),
          200,
          headers: {'content-type': 'application/json', 'etag': tag},
        );
      });
      final api = ApiClient(httpClient: mock, store: SessionStore());

      expect(await api.getCached('/public/paketler', auth: false), {'v': 1});
      expect(await api.getCached('/public/paketler', auth: false), {'v': 1});
      version = 2;
      expect(await api.getCached('/public/paketler', auth: false), {'v': 2});
      expect(seen, [null, '"v1"', '"v1"']);
      api.clearEtagCache();
      await api.getCached('/public/paketler', auth: false);
      expect(seen.last, isNull);
    });

    test('sorgu parametreleri ve /v1 öneki', () {
      final api = ApiClient(store: SessionStore());
      final u = api.uri('/trips', {'agency_id': 'a1', 'cursor': null, 'q': ''});
      expect(u.toString(), 'https://api.test/umre-api/v1/trips?agency_id=a1');
    });
  });

  group('PollingHub', () {
    test('olaylar kanala dağıtılır, imleç ilerler, refreshing yeniden çeker', () async {
      var polls = 0;
      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/v1/rt/poll')) {
          polls++;
          expect(req.url.queryParameters['k'], 'agency:a1');
          if (polls == 1) {
            return _json(200, {
              'events': [
                {'seq': 7, 'k': 'agency:a1', 'tur': 'notification', 'ref_id': 'n1'},
              ],
              'next': 7,
            });
          }
          return _json(200, {'events': [], 'next': 7});
        }
        return _json(404, {'error': 'not_found'});
      });
      final store = SessionStore();
      await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900);
      final hub = PollingHub(
        client: ApiClient(httpClient: mock, store: store),
        interval: const Duration(milliseconds: 20),
      );

      var fetches = 0;
      final values = <int>[];
      final sub = hub.refreshing<int>(['agency:a1'], () async => ++fetches).listen(values.add);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await sub.cancel();
      await hub.dispose();

      expect(hub.cursor, 7);
      expect(values.first, 1);
      expect(values.length, greaterThanOrEqualTo(2), reason: 'olay gelince yeniden çekilmeli');
    });
  });
}
