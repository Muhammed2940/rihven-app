import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:umrerehberim/common/services/auth_api_service.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/auth/data/api_auth_service.dart';
import 'package:umrerehberim/features/auth/data/api_session_repository.dart';
import 'package:umrerehberim/features/admin/models/trip_model.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';
import 'package:umrerehberim/features/paketler/providers/personal_plan_provider.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

Map<String, dynamic> _me({String role = 'misafir', String userType = 'misafir', bool? agencyActive = true}) => {
  'user': {
    'id': 'u1',
    'login_id': '5210116',
    'user_type': userType,
    'account_kind': 'standart',
    'agency_id': 'ag1',
    'user_name': 'Mehmet Demir',
    'user_tc': '30000000328',
    'user_tel': null,
    'location_consent': false,
    'mekke_seferi_id': 't1',
    'mekke_otel_id': 'h1',
    'mekke_oda_id': 'r1',
    'created_at': '2026-11-24T21:23:11Z',
  },
  'role': role,
  'amr': 'pin',
  'is_root': false,
  'agency': agencyActive == null ? null : {'id': 'ag1', 'name': 'Acente', 'is_active': agencyActive},
  'trip_manager_of': ['t9'],
  'entitlement': null,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    BackendConfig.debugAllowLocalHttpOverride = null;
  });

  tearDown(() {
    ApiAuthService.debugClient = null;
    BackendConfig.debugApiBaseOverride = null;
    BackendConfig.debugAllowLocalHttpOverride = null;
    BackendConfig.debugKindOverride = null;
  });

  test('yerel http yalnız debug istisnasıyla ve yalnız yerel adreslerde', () {
    BackendConfig.debugAllowLocalHttpOverride = true;
    BackendConfig.debugApiBaseOverride = 'http://127.0.0.1:8080';
    expect(BackendConfig.apiConfigured, isTrue);
    BackendConfig.debugApiBaseOverride = 'http://10.0.2.2:8080';
    expect(BackendConfig.apiConfigured, isTrue);
    BackendConfig.debugApiBaseOverride = 'http://ornek.com';
    expect(BackendConfig.apiConfigured, isFalse);
    BackendConfig.debugAllowLocalHttpOverride = false;
    BackendConfig.debugApiBaseOverride = 'http://127.0.0.1:8080';
    expect(BackendConfig.apiConfigured, isFalse);
  });

  test('ApiMe: etkin rol userType olur, acente durumu ve atamalar okunur', () {
    final me = ApiMe.fromJson(_me(role: 'super_admin', userType: 'yonetici', agencyActive: false));
    expect(me.user.userType, UserType.superAdmin);
    expect(me.user.isSuperAdmin, isTrue);
    expect(me.role, 'super_admin');
    expect(me.agencyActive, isFalse);
    expect(me.tripManagerOf, ['t9']);
    expect(me.user.loginId, '5210116');
    expect(me.user.mekkeSeferiId, 't1');
    expect(me.user.createdAt, DateTime.utc(2026, 11, 24, 21, 23, 11));
    expect(() => ApiMe.fromJson({'role': 'misafir'}), throwsA(isA<ApiException>()));
  });

  test('login: device gönderilir, jetonlar ve uid saklanır', () async {
    Map<String, dynamic>? sent;
    final mock = MockClient((req) async {
      if (req.url.path == '/v1/auth/login') {
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return _json(200, {
          'access_token': 'A1',
          'token_type': 'Bearer',
          'expires_in': 900,
          'refresh_token': 'R1',
          'refresh_expires_in': 5184000,
          'must_change_secret': true,
          'me': _me(),
        });
      }
      return _json(404, {'error': 'not_found'});
    });
    final store = SessionStore();
    ApiAuthService.debugClient = ApiClient(httpClient: mock, store: store);

    final r = await ApiAuthService.login(' 5210116 ', '482913');
    expect(sent!['login_id'], '5210116');
    expect(sent!['secret'], '482913');
    final device = sent!['device'] as Map;
    expect(device['platform'], isNotEmpty);
    expect((device['id'] as String).length, greaterThanOrEqualTo(16));
    expect(r.mustChangeSecret, isTrue);
    expect(r.me.user.id, 'u1');
    expect(store.uid, 'u1');
    expect(await store.refreshToken(), 'R1');

    // Cihaz kimliği kurulum boyunca sabit.
    final again = await ApiAuthService.device();
    expect(again['id'], device['id']);
  });

  test('google: kvkk_required koduyla döner, onaylı ikinci çağrı KVKK alanlarını taşır', () async {
    final bodies = <Map<String, dynamic>>[];
    final mock = MockClient((req) async {
      final b = jsonDecode(req.body) as Map<String, dynamic>;
      bodies.add(b);
      if (b['kvkk_accepted'] != true) return _json(400, {'error': 'kvkk_required', 'message': 'KVKK onayı gerekli'});
      return _json(200, {
        'access_token': 'A',
        'refresh_token': 'R',
        'expires_in': 900,
        'created': true,
        'me': {
          ..._me(agencyActive: null),
          'amr': 'google',
          'user': {..._me()['user'] as Map, 'account_kind': 'bireysel', 'agency_id': null},
        },
      });
    });
    ApiAuthService.debugClient = ApiClient(httpClient: mock, store: SessionStore());

    await expectLater(
      ApiAuthService.google('gtok'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'kvkk_required')),
    );
    final r = await ApiAuthService.google('gtok', kvkkAccepted: true, userName: ' Ali Veli ');
    expect(bodies.last['kvkk_accepted'], isTrue);
    expect(bodies.last['kvkk_version'], currentKvkkVersion);
    expect(bodies.last['user_name'], 'Ali Veli');
    expect(r.created, isTrue);
    expect(r.me.isSocial, isTrue);
    expect(r.me.user.isBireysel, isTrue);
  });

  test('bootstrap mevcut modellere ve önbellek biçimine eşlenir', () {
    final d = ApiSessionRepository.fromBootstrap({
      'me': _me(),
      'mekke': {
        'trip': {
          'id': 't1',
          'agency_id': 'ag1',
          'name': 'Aralık Umresi Mekke',
          'location': 'mekke',
          'start_date': '2026-12-05T00:00:00Z',
          'end_date': '2026-12-14T00:00:00Z',
          'note': null,
        },
        'hotel': {
          'id': 'h1',
          'trip_id': 't1',
          'name': 'Swissotel Al Maqam',
          'address': null,
          'city': 'Mekke',
          'phone': null,
          'lat': 21.42,
          'lng': 39.82,
        },
        'room': {'id': 'r1', 'hotel_id': 'h1', 'room_number': '1204', 'capacity': 4, 'gender': null, 'note': null},
      },
      'medine': {'trip': null, 'hotel': null, 'room': null},
      'prayer_times': {
        'mekke': {'day': '2026-12-25', 'gun': 'Perşembe', 'hicri': 'H', 'imsak': '05:21', 'ogle': '', 'aksam': '17:59'},
        'medine': null,
      },
      'currencies': [
        {'id': 'c1', 'name': 'USD', 'value': 3.75, 'emoji': '💵', 'updated_at': '2026-12-25T10:00:00Z'},
      ],
      'notifications': [
        {'id': 'n1', 'title': 'Duyuru', 'message': 'Metin', 'trip_id': null, 'created_at': '2026-12-25T09:00:00Z'},
      ],
      'settings_app': {'maintenance_mode': false},
      'server_time': '2026-12-25T10:15:00Z',
    });

    expect(d.user.id, 'u1');
    expect(d.mekkeTrip?.name, 'Aralık Umresi Mekke');
    expect(d.mekkeTrip?.startDate, DateTime.utc(2026, 12, 5));
    expect(d.mekkeHotel?.latitude, 21.42);
    expect(d.mekkeOda?.roomNumber, '1204');
    expect(d.medineTrip, isNull);
    expect(d.medineHotel, isNull);
    // Düzeltme uygulanır; boş alanlar hesaplanandan dolar.
    expect(d.mekkePrayer?.imsak, '05:21');
    expect(d.mekkePrayer?.day, 'Perşembe');
    expect(d.mekkePrayer?.ogle, isNotEmpty);
    expect(d.medinePrayer, isNotNull, reason: 'kayıt yoksa cihazda hesaplanır');
    expect(d.currencies.single.value, '3.75');
    expect(d.currencies.single.agencyId, 'ag1');
    expect(d.notifications.single.title, 'Duyuru');

    // Önbellek biçimi (LocalCacheService toJson/fromJson) değişmeden geri okunur.
    final back = TripModel.fromJson(d.mekkeTrip!.toJson());
    expect(back.name, d.mekkeTrip!.name);
    expect(back.startDate, d.mekkeTrip!.startDate);
  });

  test('API kimliğinde misafir PIN kullanır (AUTH_API gerekmez)', () {
    expect(AuthApiService.usesPin(UserType.misafir), isFalse);
    BackendConfig.debugKindOverride = BackendKind.api;
    expect(AuthApiService.pinAuth, isTrue);
    expect(AuthApiService.usesPin(UserType.misafir), isTrue);
    expect(AuthApiService.usesPin(UserType.rehber), isFalse);
  });

  test('change-secret: sunucu oturumları kapatır, cihaz yeni PIN ile sessizce yeniden girer', () async {
    final calls = <String>[];
    final mock = MockClient((req) async {
      calls.add(req.url.path);
      if (req.url.path == '/v1/auth/change-secret') {
        expect(req.headers['authorization'], calls.length == 1 ? 'Bearer A1' : 'Bearer A2');
        expect((jsonDecode(req.body) as Map).keys, ['old_secret', 'new_secret']);
        return _json(200, {'ok': true, 'relogin': true});
      }
      if (req.url.path == '/v1/auth/login') {
        expect((jsonDecode(req.body) as Map)['secret'], '482913');
        return _json(200, {'access_token': 'A2', 'refresh_token': 'R2', 'expires_in': 900, 'me': _me()});
      }
      return _json(404, {'error': 'not_found'});
    });
    final store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
    ApiAuthService.debugClient = ApiClient(httpClient: mock, store: store);

    expect(await ApiAuthService.changeSecret('111222', '482913', loginId: '5210116'), isTrue);
    expect(calls, ['/v1/auth/change-secret', '/v1/auth/login']);
    expect(await store.refreshToken(), 'R2');
    expect(await ApiAuthService.changeSecret('482913', '111222'), isFalse, reason: 'loginId yoksa yeniden giriş yok');
  });

  test('me.entitlement paket hakkı biçimine çevrilir', () {
    final e = PersonalPlanProvider.entitlementFromApi({
      'paket': 'aile',
      'status': 'active',
      'paid_until': '2027-01-10T00:00:00Z',
      'active': true,
    })!;
    expect(e['paket'], 'aile');
    expect(e['paid_until'], DateTime.utc(2027, 1, 10));
    expect(PersonalPlanProvider.entitlementFromApi(null), isNull);
  });
}
