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
import 'package:umrerehberim/features/acente_katilim/data/acente_katilim_service.dart';
import 'package:umrerehberim/features/acente_katilim/data/api_acente_katilim_service.dart';
import 'package:umrerehberim/features/admin/data/api_agency_repository.dart';
import 'package:umrerehberim/features/admin/data/api_currency_repository.dart';
import 'package:umrerehberim/features/admin/data/api_data_utils.dart';
import 'package:umrerehberim/features/admin/data/api_event_repository.dart';
import 'package:umrerehberim/features/admin/data/api_hotel_repository.dart';
import 'package:umrerehberim/features/admin/data/api_notification_repository.dart';
import 'package:umrerehberim/features/admin/data/api_room_repository.dart';
import 'package:umrerehberim/features/admin/data/api_trip_repository.dart';
import 'package:umrerehberim/features/admin/data/api_user_repository.dart';
import 'package:umrerehberim/features/admin/models/agency_model.dart';
import 'package:umrerehberim/features/admin/models/currency_model.dart';
import 'package:umrerehberim/features/admin/models/event_model.dart';
import 'package:umrerehberim/features/admin/models/hotel_model.dart';
import 'package:umrerehberim/features/admin/models/room_model.dart';
import 'package:umrerehberim/features/admin/models/trip_model.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';

/// Kaydedilen istek.
class _Req {
  _Req(this.method, this.url, this.body, this.auth);
  final String method;
  final Uri url;
  final Object? body;
  final String? auth;

  String get path => url.path.replaceFirst('/v1', '');
  Map<String, String> get q => url.queryParameters;
  Map<String, dynamic> get json => Map<String, dynamic>.from(body as Map);
}

/// Sahte sunucu: `"METHOD /yol"` → yanıt gövdesi (ya da durum + gövde). Tanımsız istek 404.
class _Fake {
  final reqs = <_Req>[];
  final routes = <String, Object? Function(_Req r)>{};
  final status = <String, int>{};

  void on(String key, Object? Function(_Req r) f, {int code = 200}) {
    routes[key] = f;
    status[key] = code;
  }

  late final client = MockClient((r) async {
    final body = r.body.isEmpty ? null : jsonDecode(r.body);
    final req = _Req(r.method, r.url, body, r.headers['authorization']);
    reqs.add(req);
    final key = '${r.method} ${req.path}';
    final f = routes[key];
    if (f == null) {
      return http.Response(jsonEncode({'error': 'not_found'}), 404, headers: {'content-type': 'application/json'});
    }
    final out = f(req);
    final code = status[key] ?? 200;
    if (code == 204) return http.Response('', 204);
    return http.Response(jsonEncode(out), code, headers: {'content-type': 'application/json'});
  });

  _Req last(String method, String path) => reqs.lastWhere((r) => r.method == method && r.path == path);
}

/// Elle tetiklenen gerçek zaman merkezi.
class _FakeHub extends RealtimeHub {
  final _c = <String, StreamController<RtEvent>>{};
  final watched = <String>[];

  @override
  Stream<RtEvent> watch(String channel) {
    watched.add(channel);
    return (_c[channel] ??= StreamController<RtEvent>.broadcast()).stream;
  }

  void fire(String channel) =>
      _c[channel]?.add(RtEvent.fromJson({'seq': 1, 'k': channel, 'tur': 'changed', 'ref_id': ''}));

  @override
  void setForeground(bool foreground) {}

  @override
  Future<void> dispose() async {}
}

Future<ApiClient> _client(_Fake f) async {
  final store = SessionStore();
  await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
  return ApiClient(httpClient: f.client, store: store);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Fake f;
  late ApiClient api;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    f = _Fake();
    api = await _client(f);
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  group('ApiData', () {
    test('tarih, gövde, yol parçası', () {
      final m = ApiData.localDates({'created_at': '2026-01-02T03:04:05Z', 'updated_at': '', 'x': 1});
      expect(m['created_at'], DateTime.utc(2026, 1, 2, 3, 4, 5).toLocal());
      expect(m['updated_at'], '');
      expect(ApiData.jsonValue(DateTime.utc(2026, 1, 2)), '2026-01-02T00:00:00.000Z');
      expect(ApiData.seg('a/b c'), 'a%2Fb%20c');
    });

    test('orNull yalnız 404\'ü yutar', () async {
      expect(await ApiData.orNull<int>(() => throw const ApiException('not_found', statusCode: 404)), isNull);
      await expectLater(
        ApiData.orNull<int>(() => throw const ApiException('forbidden', statusCode: 403)),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('ApiAgencyRepository', () {
    test('liste, tekil, oluştur, yalnız izinli alanları güncelle, sil', () async {
      final r = ApiAgencyRepository(client: api);
      f.on(
        'GET /agencies',
        (_) => {
          'items': [
            {'id': 'ag1', 'name': 'Acente', 'is_active': true, 'created_at': '2026-01-01T00:00:00Z'},
          ],
        },
      );
      f.on(
        'GET /agencies/ag1',
        (_) => {
          'agency': {'id': 'ag1', 'name': 'Acente'},
        },
      );
      f.on(
        'POST /agencies',
        (_) => {
          'agency': {'id': 'ag2'},
        },
        code: 201,
      );
      f.on('PATCH /agencies/ag1', (_) => {'agency': {}});
      f.on('DELETE /agencies/ag1', (_) => null, code: 204);

      final l = await r.getAgencies();
      expect(l.single.id, 'ag1');
      expect(l.single.createdAt, DateTime.utc(2026).toLocal());
      expect(f.reqs.first.auth, 'Bearer A1');
      expect((await r.getAgencyById('ag1'))?.name, 'Acente');
      expect(await r.getAgencyById('yok'), isNull);

      final id = await r.createAgency(const AgencyModel(id: '', name: 'Yeni', isActive: true));
      expect(id, 'ag2');
      expect(f.last('POST', '/agencies').json, containsPair('name', 'Yeni'));

      await r.updateAgency('ag1', {'name': 'X', 'created_at': 'yasak'});
      expect(f.last('PATCH', '/agencies/ag1').json, {'name': 'X'});
      final n = f.reqs.length;
      await r.updateAgency('ag1', {'created_at': 'yasak'});
      expect(f.reqs.length, n, reason: 'boş gövde gönderilmez');

      await r.deleteAgency('ag1');
      expect(f.reqs.last.method, 'DELETE');
    });
  });

  group('ApiTripRepository', () {
    test('tarihler UTC gönderilir, yerel okunur; agency_id yalnız oluştururken', () async {
      final r = ApiTripRepository(client: api);
      f.on(
        'GET /trips',
        (_) => [
          {'id': 't1', 'name': 'Mekke', 'location': 'Mekke', 'start_date': '2026-03-01T00:00:00Z'},
        ],
      );
      f.on(
        'POST /trips',
        (_) => {
          'trip': {'id': 't9'},
        },
      );
      f.on('PATCH /trips/t1', (_) => {'trip': {}});
      f.on(
        'GET /trips/t1',
        (_) => {
          'trip': {'id': 't1', 'name': 'Mekke', 'location': 'Mekke'},
        },
      );

      final l = await r.getTripsByAgency('ag1');
      expect(f.reqs.last.q, {'agency_id': 'ag1'});
      expect(l.single.startDate, DateTime.utc(2026, 3).toLocal());
      expect((await r.getTripById('t1'))?.name, 'Mekke');

      final t = TripModel(
        id: 't1',
        name: 'Mekke',
        location: 'Mekke',
        agencyId: 'ag1',
        startDate: DateTime.utc(2026, 3, 1),
      );
      expect(await r.createTrip(t), 't9');
      final c = f.last('POST', '/trips').json;
      expect(c['agency_id'], 'ag1');
      expect(c['start_date'], '2026-03-01T00:00:00.000Z');

      await r.updateTrip(t);
      expect(f.last('PATCH', '/trips/t1').json.containsKey('agency_id'), isFalse);
    });

    test('sefer yöneticileri', () async {
      final r = ApiTripRepository(client: api);
      f.on(
        'GET /trip-managers',
        (_) => [
          {'trip_id': 't1', 'user_id': 'u1'},
          {'trip_id': 't1', 'user_id': 'u2'},
          {'trip_id': 't2', 'user_id': 'u3'},
        ],
      );
      f.on('POST /trip-managers', (_) => {});
      f.on('DELETE /trip-managers/t1/u1', (_) => null, code: 204);

      expect(await r.getAllTripManagers(agencyId: 'ag1'), {
        't1': ['u1', 'u2'],
        't2': ['u3'],
      });
      expect(f.reqs.last.q, {'agency_id': 'ag1'});
      expect(await r.getTripManagerIds('t1'), ['u1', 'u2', 'u3']);
      expect(f.reqs.last.q, {'trip_id': 't1'});

      await r.assignTripManager('t1', 'u1', agencyId: 'ag1');
      expect(f.last('POST', '/trip-managers').json, {'trip_id': 't1', 'user_id': 'u1', 'agency_id': 'ag1'});
      await r.removeTripManager('t1', 'u1', agencyId: 'ag1');
      expect(f.reqs.last.path, '/trip-managers/t1/u1');
    });
  });

  group('ApiHotelRepository / ApiRoomRepository', () {
    test('otel: lat/lng eşlemesi, boş trip_id null', () async {
      final r = ApiHotelRepository(client: api);
      f.on(
        'GET /hotels',
        (_) => [
          {'id': 'h1', 'name': 'Otel', 'city': 'Mekke', 'lat': 21.4, 'lng': 39.8, 'capacity': 50},
        ],
      );
      f.on(
        'POST /hotels',
        (_) => {
          'hotel': {'id': 'h2'},
        },
      );

      final h = (await r.getHotelsByTrip('ag1', 't1')).single;
      expect(f.reqs.last.q, {'agency_id': 'ag1', 'trip_id': 't1'});
      expect(h.latitude, 21.4);
      expect(h.capacity, 50);

      final id = await r.createHotel(
        const HotelModel(id: '', name: 'Y', city: 'Medine', capacity: 10, tripId: '', agencyId: 'ag1', latitude: 1.5),
      );
      expect(id, 'h2');
      final b = f.last('POST', '/hotels').json;
      expect(b['trip_id'], isNull);
      expect(b['agency_id'], 'ag1');
      expect(b['lat'], 1.5);
    });

    test('oda: otel kimliği gövdede, silmede yol', () async {
      final r = ApiRoomRepository(client: api);
      f.on(
        'GET /rooms',
        (_) => {
          'items': [
            {'id': 'r1', 'hotel_id': 'h1', 'room_number': '101', 'capacity': 4},
          ],
        },
      );
      f.on(
        'POST /rooms',
        (_) => {
          'room': {'id': 'r2'},
        },
      );
      f.on('DELETE /rooms/r1', (_) => null, code: 204);

      final l = await r.getRoomsByHotel('ag1', 'h1');
      expect(l.single.roomNumber, '101');
      expect(f.reqs.last.q, {'agency_id': 'ag1', 'hotel_id': 'h1'});
      expect(await r.createRoom(const RoomModel(id: '', hotelId: 'h1', roomNumber: '102', capacity: 3)), 'r2');
      expect(f.last('POST', '/rooms').json, containsPair('hotel_id', 'h1'));
      await r.deleteRoom('r1');
      expect(f.reqs.last.path, '/rooms/r1');
    });
  });

  group('ApiEventRepository', () {
    test('gün aralığı UTC sınırları, çoklu sefer, sıralama', () async {
      final r = ApiEventRepository(client: api);
      f.on(
        'GET /events',
        (_) => [
          {'id': 'e2', 'title': 'B', 'date': '2026-03-02T09:00:00Z', 'time': '10:00', 'duration': 30},
          {'id': 'e1', 'title': 'A', 'date': '2026-03-01T09:00:00Z', 'time': '09:00', 'duration': 60},
        ],
      );

      expect(await r.getEventsByTrips('ag1', ['', '']), isEmpty);
      expect(f.reqs, isEmpty, reason: 'boş sefer listesinde istek atılmaz');

      final day = DateTime(2026, 3, 1, 15);
      final l = await r.getEventsByTrips('ag1', ['t1', 't2', 't1'], day: day);
      expect(l.map((e) => e.id), ['e1', 'e2']);
      final q = f.reqs.last.q;
      expect(q['trip_id'], 't1,t2');
      expect(DateTime.parse(q['from']!).isAtSameMomentAs(DateTime(2026, 3, 1)), isTrue);
      expect(DateTime.parse(q['to']!).isAtSameMomentAs(DateTime(2026, 3, 2)), isTrue);
      expect(q['from'], endsWith('Z'));
    });

    test('oluştur/güncelle gövdesi', () async {
      final r = ApiEventRepository(client: api);
      f.on('POST /events', (_) => {'id': 'e9'});
      f.on('PATCH /events/e9', (_) => {});
      final e = EventModel(
        id: 'e9',
        title: 'Tavaf',
        date: DateTime.utc(2026, 3, 1, 6),
        time: '',
        duration: 45,
        tripId: '',
        agencyId: 'ag1',
      );
      expect(await r.createEvent(e), 'e9');
      final b = f.last('POST', '/events').json;
      expect(b['agency_id'], 'ag1');
      expect(b['trip_id'], isNull);
      expect(b['time'], isNull);
      expect(b['duration'], 45);
      await r.updateEvent(e);
      expect(f.last('PATCH', '/events/e9').json.containsKey('agency_id'), isFalse);
    });
  });

  group('ApiCurrencyRepository', () {
    test('sayı değeri metne çevrilir; önbellek ve yazınca temizleme', () async {
      expect(ApiCurrencyRepository.valueText(3.0), '3');
      expect(ApiCurrencyRepository.valueText(3.75), '3.75');
      expect(ApiCurrencyRepository.valueText('1,2'), '1,2');

      final r = ApiCurrencyRepository(client: api);
      f.on(
        'GET /currencies',
        (_) => [
          {'id': 'c1', 'name': 'SAR', 'value': 9.5, 'emoji': null},
        ],
      );
      f.on('POST /currencies', (_) => {'id': 'c2'});

      final a = await r.getCurrenciesByAgency('ag1');
      expect(a.single.value, '9.5');
      expect(a.single.emoji, '');
      await r.getCurrenciesByAgency('ag1');
      expect(f.reqs.where((x) => x.method == 'GET').length, 1, reason: 'önbellekten');
      await r.getCurrenciesByAgency('ag1', forceRefresh: true);
      expect(f.reqs.where((x) => x.method == 'GET').length, 2);

      expect(
        await r.createCurrency(const CurrencyModel(id: '', emoji: ' ', name: ' USD ', value: '38', agencyId: 'ag1')),
        'c2',
      );
      expect(f.last('POST', '/currencies').json, {'agency_id': 'ag1', 'name': 'USD', 'value': '38', 'emoji': null});
      await r.getCurrenciesByAgency('ag1');
      expect(f.reqs.where((x) => x.method == 'GET').length, 3, reason: 'yazım önbelleği temizler');
    });
  });

  group('ApiNotificationRepository', () {
    test('limit sınırı, hedef kullanıcı eşlemesi, gönderim gövdesi', () async {
      final r = ApiNotificationRepository(client: api);
      f.on(
        'GET /notifications',
        (_) => [
          {'id': 'n1', 'title': 'T', 'message': 'M', 'target_user_id': 'u5', 'created_at': '2026-01-01T00:00:00Z'},
        ],
      );
      f.on('POST /notifications', (_) => {'id': 'n2'}, code: 201);

      final l = await r.getNotificationsByAgency('ag1', limit: 500);
      expect(f.reqs.last.q, {'agency_id': 'ag1', 'limit': '100'});
      expect(l.single.userToken, 'u5');
      expect(await r.getNotificationsByTrips('ag1', const []), isEmpty);
      await r.getLastNotifications(limit: 0);
      expect(f.reqs.last.q, {'limit': '1'});

      await r.createNotifications(title: 'T', message: 'M', agencyId: 'ag1', tripId: '');
      expect(f.last('POST', '/notifications').json, {'agency_id': 'ag1', 'title': 'T', 'message': 'M'});
      await r.createNotifications(title: 'T', message: 'M', agencyId: 'ag1', tripId: 't1', userTokens: ['u1']);
      expect(f.last('POST', '/notifications').json, containsPair('target_user_ids', ['u1']));
      expect(f.last('POST', '/notifications').json, containsPair('trip_id', 't1'));
    });
  });

  group('ApiUserRepository', () {
    const u = UserModel(
      id: 'u7',
      userName: 'Ali',
      userType: 'misafir',
      userTel: '555',
      userTc: '123',
      mekkeSeferiId: 't1',
    );

    test('okuma ve TC araması', () async {
      final r = ApiUserRepository(client: api);
      f.on(
        'GET /users/u7',
        (_) => {
          'user': {'id': 'u7', 'user_name': 'Ali', 'user_type': 'yonetici', 'created_at': '2026-01-01T00:00:00Z'},
        },
      );
      f.on(
        'GET /users',
        (r) => r.q['tc'] == '123'
            ? [
                {'id': 'u7', 'user_name': 'Ali'},
              ]
            : [],
      );

      final got = await r.getUserById('u7');
      expect(got?.userType, 'yonetici');
      expect(got?.createdAt, DateTime.utc(2026).toLocal());
      expect(await r.getUserById('yok'), isNull);
      expect(await r.getUserByTc('  '), isNull);
      expect(f.reqs.length, 2, reason: 'boş TC için istek yok');
      expect((await r.getUserByTc(' 123 ', agencyId: 'ag1'))?.id, 'u7');
      expect(f.reqs.last.q, {'tc': '123', 'agency_id': 'ag1', 'limit': '1'});
      expect(await r.getUserByTc('999'), isNull);
    });

    test('createOrUpdateUser: kimliksiz kayıt reddedilir; yeni kayıtta atama alanları gönderilmez', () async {
      final r = ApiUserRepository(client: api);
      f.on('PATCH /users/u7', (_) => {'user': {}});

      await expectLater(
        r.createOrUpdateUser(const UserModel(id: '', userName: 'x', userType: 'misafir', userTel: '', userTc: '')),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'invalid_request')),
      );
      expect(f.reqs, isEmpty);

      expect(await r.createOrUpdateUser(u, isNew: true), 'u7');
      final yeni = f.last('PATCH', '/users/u7').json;
      expect(yeni['user_name'], 'Ali');
      expect(yeni.containsKey('user_type'), isFalse);
      expect(yeni.containsKey('mekke_seferi_id'), isFalse);

      await r.createOrUpdateUser(u);
      final eski = f.last('PATCH', '/users/u7').json;
      expect(eski['user_type'], 'misafir');
      expect(eski['mekke_seferi_id'], 't1');
      expect(eski.containsKey('rehber_uid'), isFalse);
    });

    test('alan süzme, last_active_at, temizleme, atama, ayırma', () async {
      final r = ApiUserRepository(client: api);
      f.on('PATCH /users/u7', (_) => {'user': {}});
      f.on(
        'POST /users/u7/unlink',
        (_) => {
          'user': {'id': 'u7', 'user_name': 'Ali'},
        },
      );

      await r.updateUserFields('u7', {'user_name': 'B', 'fcm_token': 'x', 'last_active_at': 'sunucu'});
      expect(f.reqs.last.json, {'user_name': 'B', 'last_active_at': true});
      final n = f.reqs.length;
      await r.updateUserFields('u7', {'fcm_token': 'x'});
      expect(f.reqs.length, n);
      await r.updateUserFcmToken('u7', 'tok');
      await r.logoutUserFcmToken('u7');
      expect(f.reqs.length, n, reason: 'push jetonu P6');

      await r.clearUserFields('u7', ['mekke_oda_id', 'bilinmeyen']);
      expect(f.reqs.last.json, {'mekke_oda_id': null});

      await r.updateUserAssignments('u7', city: 'Medine', tripId: 't2', hotelId: 'h2');
      expect(f.reqs.last.json, {'medine_seferi_id': 't2', 'medine_otel_id': 'h2', 'medine_oda_id': null});

      expect((await r.unlink('u7')).id, 'u7');
    });

    test('403 hata kodu korunur', () async {
      final r = ApiUserRepository(client: api);
      f.on('DELETE /users/u7', (_) => {'error': 'forbidden', 'message': 'Yetki yok'}, code: 403);
      await expectLater(
        r.deleteUser('u7'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'forbidden').having((e) => e.statusCode, 's', 403)),
      );
    });
  });

  group('ApiAcenteKatilimService', () {
    test('kod oluştur: süre 7 güne kırpılır, not 60 karakter; kodSil acenteyi hatırlar', () async {
      final s = ApiAcenteKatilimService(client: api, hub: _FakeHub());
      f.on(
        'POST /agencies/ag1/codes',
        (_) => {
          'code': {'code': 'ABCDEF', 'agency_id': 'ag1', 'expires_at': '2026-01-08T00:00:00Z'},
        },
      );
      f.on('DELETE /agencies/ag1/codes/ABCDEF', (_) => null, code: 204);

      final kod = await s.kodOlustur('ag1', 'Acente', sure: const Duration(days: 30), not: 'x' * 80);
      expect(kod, 'ABCDEF');
      final b = f.last('POST', '/agencies/ag1/codes').json;
      expect(b['ttl_seconds'], const Duration(days: 7).inSeconds);
      expect((b['note'] as String).length, 60);

      await s.kodOlustur('ag1', 'Acente', sure: const Duration(seconds: 10));
      expect(f.last('POST', '/agencies/ag1/codes').json, {'ttl_seconds': 300});

      await s.kodSil('ABCDEF');
      expect(f.reqs.last.method, 'DELETE');
      expect(f.reqs.where((r) => r.path.startsWith('/agency-codes')), isEmpty, reason: 'acente bellekten');
    });

    test('kodBul: biçim dışı kodda istek yok, 404 null; bilinmeyen kodu silmek sessiz', () async {
      final s = ApiAcenteKatilimService(client: api, hub: _FakeHub());
      f.on('GET /agency-codes/QWERTY', (_) => {'agency_id': 'ag1', 'agency_name': 'Acente', 'note': 'n'});

      expect(await s.kodBul('abc'), isNull);
      expect(f.reqs, isEmpty);
      expect(await s.kodBul('QWERTY'), (agencyId: 'ag1', agencyName: 'Acente', not: 'n'));
      expect(await s.kodBul('ZZZZZZ'), isNull);
      await s.kodSil('ZZZZZZ');
      expect(f.reqs.where((r) => r.method == 'DELETE'), isEmpty);
    });

    test('talep, onay, ret, ayrılma uçları', () async {
      final s = ApiAcenteKatilimService(client: api, hub: _FakeHub());
      f.on('POST /link-requests', (_) => {}, code: 201);
      f.on('POST /link-requests/u7/approve', (_) => {});
      f.on('DELETE /link-requests/u7', (_) => null, code: 204);
      f.on('POST /users/u7/unlink', (_) => {});

      const u = UserModel(id: 'u7', userName: 'Ali', userType: 'misafir', userTel: '', userTc: '');
      await s.talepEt(u, kod: 'QWERTY', agencyId: 'ag1', agencyName: 'A', dil: 'tr-TR-x');
      expect(f.last('POST', '/link-requests').json, {'code': 'QWERTY', 'lang': 'tr-TR'});

      await s.onayla(
        const KatilimTalebi(uid: 'u7', agencyId: 'ag1', agencyName: 'A', userName: 'Ali', email: ''),
        'ag1',
      );
      expect(f.reqs.last.path, '/link-requests/u7/approve');
      await s.reddet('u7');
      await s.geriCek('u7');
      expect(f.reqs.where((r) => r.method == 'DELETE' && r.path == '/link-requests/u7').length, 2);
      await s.ayril('u7');
      expect(f.reqs.last.path, '/users/u7/unlink');
    });

    test('akışlar: ilk değer, olayda yenileme, aynı liste tekrar yayılmaz', () async {
      final hub = _FakeHub();
      final s = ApiAcenteKatilimService(client: api, hub: hub);
      var talepler = [
        {'user_id': 'u1', 'agency_id': 'ag1', 'user_name': 'A', 'created_at': '2026-01-01T00:00:00Z'},
      ];
      f.on('GET /agencies/ag1/link-requests', (_) => {'items': talepler});

      final got = <List<KatilimTalebi>>[];
      final sub = s.bekleyenler('ag1').listen(got.add);
      await pumpEventQueue();
      expect(hub.watched, ['agency:ag1']);
      expect(got.single.single.uid, 'u1');
      expect(got.single.single.createdAt, DateTime.utc(2026).toLocal());

      hub.fire('agency:ag1');
      await pumpEventQueue();
      expect(got.length, 1, reason: 'değişmeyen liste');

      talepler = [
        ...talepler,
        {'uid': 'u2', 'agency_id': 'ag1'},
      ];
      hub.fire('agency:ag1');
      await pumpEventQueue();
      expect(got.length, 2);
      expect(got.last.map((t) => t.uid), ['u1', 'u2']);
      await sub.cancel();
    });

    test('talebim 404 → null; acentem kullanıcı kanalından', () async {
      final hub = _FakeHub();
      final s = ApiAcenteKatilimService(client: api, hub: hub);
      f.on(
        'GET /users/u7',
        (_) => {
          'user': {'id': 'u7', 'agency_id': 'ag1'},
        },
      );

      expect(await s.talebim('u7').first, isNull);
      expect(await s.acentem('u7').first, 'ag1');
      expect(hub.watched, ['user:u7', 'user:u7']);
    });
  });
}
