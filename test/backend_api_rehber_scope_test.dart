import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';
import 'package:umrerehberim/features/rehber/data/api_rehber_scope_repository.dart';
import 'package:umrerehberim/features/rehber/data/rehber_scope.dart';
import 'package:umrerehberim/features/rehber/data/rehber_scope_repository.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

/// Sahte arka uç: çağrıları sayar.
class _FakeRepo implements RehberScopeRepository {
  int calls = 0;
  bool fail = false;

  @override
  Future<List<String>> tripIds(String uid, String agencyId) async {
    calls++;
    return ['t1', 't2'];
  }

  @override
  Future<List<UserModel>> tripGuests(String tripId, String agencyId) async {
    calls++;
    return const [];
  }

  @override
  Future<List<UserModel>> directGuests(String uid, String agencyId) async {
    calls++;
    if (fail) throw const ApiException('forbidden', statusCode: 403);
    return const [
      UserModel(id: 'g1', userName: 'A', userType: 'misafir', userTel: '', userTc: ''),
      UserModel(id: 'g2', userName: 'B', userType: 'misafir', userTel: '', userTc: ''),
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> reqs;
  late Map<String, Object> Function(http.Request r) handler;
  late ApiRehberScopeRepository repo;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    reqs = [];
    final store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'r1');
    final client = MockClient((r) async {
      reqs.add(r);
      return _json(200, handler(r));
    });
    repo = ApiRehberScopeRepository(
      client: ApiClient(httpClient: client, store: store),
    );
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  group('ApiRehberScopeRepository', () {
    test('tripIds: kendi kayıtları, sabit kimlik, tekil', () async {
      handler = (_) => {
        'items': [
          {'id': 't1_r1', 'trip_id': 't1', 'user_id': 'r1', 'agency_id': 'ag'},
          {'id': 't1_r1', 'trip_id': 't1', 'user_id': 'r1', 'agency_id': 'ag'},
          {'id': 'rastgele', 'trip_id': 't2', 'user_id': 'r1', 'agency_id': 'ag'},
          {'id': 't3_x', 'trip_id': 't3', 'user_id': 'x', 'agency_id': 'ag'},
          {'trip_id': 't4', 'user_id': 'r1'},
          {'id': '_r1', 'trip_id': '', 'user_id': 'r1'},
        ],
      };
      expect(await repo.tripIds('r1', 'ag'), ['t1', 't4']);
      expect(reqs.single.url.path, '/v1/trip-managers');
      expect(reqs.single.url.queryParameters, {'user_id': 'r1', 'agency_id': 'ag'});
      expect(reqs.single.headers['authorization'], 'Bearer A1');
    });

    test('tripGuests: tek istek, iki şehir, tarih yerel', () async {
      handler = (_) => {
        'items': [
          {'id': 'g1', 'user_name': 'A', 'mekke_seferi_id': 't1', 'created_at': '2026-01-01T00:00:00Z'},
          {'id': 'g2', 'user_name': 'B', 'medine_seferi_id': 't1'},
          {'id': 'g3', 'user_name': 'C', 'mekke_seferi_id': 'başka'},
        ],
      };
      final l = await repo.tripGuests('t1', 'ag');
      expect(l.map((u) => u.id), ['g1', 'g2']);
      expect(l.first.createdAt, DateTime.utc(2026).toLocal());
      expect(reqs.single.url.path, '/v1/users');
      expect(reqs.single.url.queryParameters, {'agency_id': 'ag', 'trip_id': 't1', 'limit': '5000'});
    });

    test('directGuests: rehber_uid süzgeci', () async {
      handler = (_) => {
        'items': [
          {'id': 'g1', 'user_name': 'A', 'rehber_uid': 'r1'},
          {'id': 'g2', 'user_name': 'B', 'rehber_uid': 'r2'},
        ],
      };
      expect((await repo.directGuests('r1', 'ag')).map((u) => u.id), ['g1']);
      expect(reqs.single.url.queryParameters, {'agency_id': 'ag', 'rehber_uid': 'r1', 'limit': '5000'});
    });
  });

  group('RehberScope cephesi', () {
    late RehberScopeRepository saved;
    late _FakeRepo fake;

    setUp(() {
      saved = RehberScopeRepository.instance;
      fake = _FakeRepo();
      RehberScopeRepository.instance = fake;
      RehberScope.lastTripIds = const [];
    });

    tearDown(() => RehberScopeRepository.instance = saved);

    test('boş kimlikte arka uca gidilmez', () async {
      expect(await RehberScope.tripIds('', 'ag'), isEmpty);
      expect(await RehberScope.tripGuests('t1', ''), isEmpty);
      expect(await RehberScope.directGuests('r1', ''), isEmpty);
      expect(await RehberScope.directGuestIds('', 'ag'), isEmpty);
      expect(fake.calls, 0);
    });

    test('tripIds lastTripIds\'i günceller; directGuestIds hatada boş', () async {
      expect(await RehberScope.tripIds('r1', 'ag'), ['t1', 't2']);
      expect(RehberScope.lastTripIds, ['t1', 't2']);
      expect(await RehberScope.directGuestIds('r1', 'ag'), ['g1', 'g2']);
      fake.fail = true;
      expect(await RehberScope.directGuestIds('r1', 'ag'), isEmpty);
      await expectLater(RehberScope.directGuests('r1', 'ag'), throwsA(isA<ApiException>()));
      expect(RehberScope.tripManagerDocId('t1', 'r1'), 't1_r1');
    });
  });
}
