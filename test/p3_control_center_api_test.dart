import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/auth/data/user_repository.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';
import 'package:umrerehberim/features/control_center/staff/staff_service.dart';
import 'package:umrerehberim/features/shops/data/api_merchant_account.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

/// Yalnız testte kullanılan çağrıları uygular; Firestore'a hiç gidilmediğini doğrular.
class _FakeUsers implements UserRepository {
  final deleted = <String>[];
  UserModel? byTc;

  @override
  Future<UserModel?> getUserByTc(String tc, {String? agencyId}) async => byTc;

  @override
  Future<void> deleteUser(String userId) async => deleted.add(userId);

  @override
  Future<String> createOrUpdateUser(UserModel user, {bool? isNew}) =>
      throw StateError('API modunda profil ayrı yazılmamalı');

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

const _me = UserModel(id: 'root', userName: 'Kök', userType: UserType.superAdmin, userTel: '', userTc: '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> calls;
  late Future<http.Response> Function(http.Request) handler;
  late ApiClient api;
  late _FakeUsers users;
  final oldRepo = UserRepository.instance;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    BackendConfig.debugKindOverride = BackendKind.api;
    calls = [];
    final store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'root');
    api = ApiClient(
      httpClient: MockClient((req) {
        calls.add(req);
        return handler(req);
      }),
      store: store,
    );
    StaffService.debugClient = api;
    users = _FakeUsers();
    UserRepository.instance = users;
  });

  tearDown(() {
    BackendConfig.debugApiBaseOverride = null;
    BackendConfig.debugKindOverride = null;
    StaffService.debugClient = null;
    UserRepository.instance = oldRepo;
  });

  group('StaffService (API modu)', () {
    test('hesap profille TEK çağrıda açılır: ad, TC, telefon PostgreSQL\'e gider', () async {
      handler = (_) async => _json(200, {'uid': 'u9', 'login_id': '4812345', 'secret': 'Abc123xyz9'});
      final r = await StaffService.create(
        actor: _me,
        name: 'Zeynep Kaya',
        tc: '10000000146',
        phone: '0555 111 22 33',
        role: UserType.muhasebe,
      );
      expect(calls.single.url.path, '/v1/admin/accounts');
      expect(jsonDecode(calls.single.body), {
        'user_type': 'muhasebe',
        'user_name': 'Zeynep Kaya',
        'user_tc': '10000000146',
        'user_tel': '0555 111 22 33',
      });
      expect(r.user.id, 'u9');
      expect(r.user.userTc, '10000000146');
      expect(r.user.loginId, '4812345');
      expect(r.credentials!.secret, 'Abc123xyz9');
      expect(r.credentials!.userName, 'Zeynep Kaya');
    });

    test('TC kayıtlıysa hesap açılmaz', () async {
      handler = (_) async => _json(500, {});
      users.byTc = const UserModel(id: 'x', userName: 'X', userType: UserType.misafir, userTel: '', userTc: '1');
      await expectLater(
        StaffService.create(actor: _me, name: 'A', tc: '10000000146', phone: '', role: UserType.destek),
        throwsA(anything),
      );
      expect(calls, isEmpty);
    });

    test('liste, rol değişimi ve silme sunucu uçlarına gider', () async {
      handler = (req) async {
        if (req.method == 'GET') {
          return _json(200, {
            'items': [
              {'id': 'm1', 'user_type': 'muhasebe', 'user_name': 'Bora'},
              {'id': 's1', 'user_type': 'super_admin', 'user_name': 'Ali'},
              {'id': 'd1', 'user_type': 'destek', 'user_name': 'Can'},
            ],
          });
        }
        return _json(200, {'ok': true});
      };
      final list = await StaffService.load();
      expect(calls.last.url.path, '/v1/admin/staff');
      expect(list.map((u) => u.id), ['s1', 'd1', 'm1']);

      await StaffService.changeRole(actor: _me, target: list[1], role: UserType.muhasebe);
      expect(calls.last.method, 'PATCH');
      expect(calls.last.url.path, '/v1/admin/staff/d1');
      expect(jsonDecode(calls.last.body), {'user_type': 'muhasebe'});

      await StaffService.delete(actor: _me, target: list[2]);
      expect(users.deleted, ['m1']);
      expect(calls.length, 2, reason: 'silme UserRepository üzerinden; ek denetim isteği yok');
    });
  });

  group('ApiMerchantAccount', () {
    test('aç, PIN sıfırla, kapat', () async {
      handler = (req) async {
        if (req.method == 'DELETE') return _json(200, {'ok': true});
        return _json(req.url.path.endsWith('/reset') ? 200 : 201, {'uid': 'e1', 'merchant_code': 'HRM7K2', 'pin': '583920'});
      };
      final m = ApiMerchantAccount(client: api);
      final c = await m.create('s1', pin: ' 583920 ');
      expect(calls.last.url.path, '/v1/shops/s1/merchant-account');
      expect(jsonDecode(calls.last.body), {'pin': '583920'});
      expect((c.uid, c.code, c.pin), ('e1', 'HRM7K2', '583920'));

      await m.resetPin('s1');
      expect(calls.last.url.path, '/v1/shops/s1/merchant-account/reset');
      expect(jsonDecode(calls.last.body), <String, dynamic>{});

      await m.close('s1');
      expect(calls.last.method, 'DELETE');
    });

    test('eksik yanıt hata sayılır; zaten hesap varsa 409', () async {
      handler = (_) async => _json(201, {'uid': 'e1'});
      await expectLater(ApiMerchantAccount(client: api).create('s1'), throwsA(isA<ApiException>()));
      handler = (_) async => _json(409, {'error': 'merchant_exists'});
      await expectLater(
        ApiMerchantAccount(client: api).create('s1'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'merchant_exists')),
      );
    });
  });
}
