import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/realtime_hub.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/core/utils/ezan_hesap.dart';
import 'package:umrerehberim/features/admin/data/api_currency_repository.dart';
import 'package:umrerehberim/features/admin/data/api_event_repository.dart';
import 'package:umrerehberim/features/admin/data/api_notification_repository.dart';
import 'package:umrerehberim/features/admin/models/currency_model.dart';
import 'package:umrerehberim/features/admin/models/event_model.dart';
import 'package:umrerehberim/features/cami/data/api_cami_bilgi_repository.dart';
import 'package:umrerehberim/features/cami/models/cami.dart';
import 'package:umrerehberim/features/cuma/data/api_content_repository.dart';
import 'package:umrerehberim/features/home/data/api_prayer_time_repository.dart';
import 'package:umrerehberim/features/home/data/prayer_time_repository.dart';
import 'package:umrerehberim/features/home/models/prayer_time_model.dart';
import 'package:umrerehberim/features/paketler/data/api_paket_repository.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

/// Kanal olaylarını elle tetiklenen sahte gerçek zaman merkezi.
class _FakeHub extends RealtimeHub {
  final Map<String, StreamController<RtEvent>> ch = {};

  @override
  Stream<RtEvent> watch(String channel) =>
      ch.putIfAbsent(channel, () => StreamController<RtEvent>.broadcast()).stream;

  void fire(String channel) => ch[channel]?.add(RtEvent(seq: 1, channel: channel, kind: 'x'));

  @override
  void setForeground(bool foreground) {}

  @override
  Future<void> dispose() async {}
}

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
  });

  group('ApiNotificationRepository', () {
    test('acente listesi: sorgu, limit sınırı, model eşlemesi', () async {
      handler = (_) async => _json(200, {
        'items': [
          {'id': 'n1', 'agency_id': 'ag1', 'trip_id': 't1', 'target_user_id': 'u9', 'title': 'Otobüs', 'message': '08:00',
           'created_at': '2026-12-25T10:00:00Z'},
        ],
        'next_cursor': null,
      });
      final list = await ApiNotificationRepository(client: api).getNotificationsByAgency('ag1', limit: 500);
      expect(calls.single.url.path, '/v1/notifications');
      expect(calls.single.url.queryParameters, {'agency_id': 'ag1', 'limit': '100'});
      expect(calls.single.headers['Authorization'], 'Bearer A1');
      expect(list.single.title, 'Otobüs');
      expect(list.single.tripId, 't1');
      expect(list.single.userToken, 'u9');
      expect(list.single.createdAt, DateTime.utc(2026, 12, 25, 10).toLocal());
    });

    test('sefer listesi boşsa istek atılmaz; seferler virgülle', () async {
      handler = (_) async => _json(200, {'items': []});
      final repo = ApiNotificationRepository(client: api);
      expect(await repo.getNotificationsByTrips('ag1', const []), isEmpty);
      expect(calls, isEmpty);
      await repo.getNotificationsByTrips('ag1', ['t1', 't2', 't1']);
      expect(calls.single.url.queryParameters['trip_id'], 't1,t2');
    });

    test('oluşturma gövdesi: sefer ve kişi hedefi', () async {
      handler = (_) async => _json(201, {'id': 'n1', 'items': []});
      await ApiNotificationRepository(client: api)
          .createNotifications(title: 'T', message: 'M', agencyId: 'ag1', tripId: 't1', userTokens: ['u1']);
      expect(calls.single.method, 'POST');
      expect(jsonDecode(calls.single.body),
          {'agency_id': 'ag1', 'title': 'T', 'message': 'M', 'trip_id': 't1', 'target_user_ids': ['u1']});
    });

    test('yetki hatası ApiException olarak düşer', () async {
      handler = (_) async => _json(403, {'error': 'forbidden', 'message': 'Bu işlem için yetkiniz yok.'});
      expect(
        () => ApiNotificationRepository(client: api).createNotifications(title: 'T', message: 'M', agencyId: 'ag1'),
        throwsA(isA<ApiException>().having((e) => e.isForbidden, 'forbidden', isTrue)),
      );
    });
  });

  group('ApiEventRepository', () {
    test('gün aralığı UTC ISO ile gider, sonuç tarih+saat sıralı', () async {
      handler = (_) async => _json(200, {
        'items': [
          {'id': 'e2', 'agency_id': 'ag1', 'title': 'B', 'date': '2026-12-26T05:00:00Z', 'time': '09:00', 'duration': 30},
          {'id': 'e1', 'agency_id': 'ag1', 'title': 'A', 'date': '2026-12-26T05:00:00Z', 'time': '07:00', 'duration': '45'},
        ],
      });
      final day = DateTime(2026, 12, 26);
      final list = await ApiEventRepository(client: api).getEventsByAgency('ag1', from: day, to: day);
      final q = calls.single.url.queryParameters;
      expect(q['agency_id'], 'ag1');
      expect(DateTime.parse(q['from']!), day.toUtc());
      expect(DateTime.parse(q['to']!), DateTime(2026, 12, 27).toUtc());
      expect(list.map((e) => e.id), ['e1', 'e2']);
      expect(list.first.duration, 45);
      expect(list.first.date!.isUtc, isFalse);
    });

    test('oluştur/güncelle/sil', () async {
      handler = (req) async => req.method == 'POST' ? _json(201, {'id': 'e9', 'event': {}}) : _json(200, {'ok': true});
      final repo = ApiEventRepository(client: api);
      final ev = EventModel(id: 'e9', title: 'Tavaf', date: DateTime.utc(2026, 12, 26, 6), time: '09:00', duration: 60,
          agencyId: 'ag1', tripId: '');
      expect(await repo.createEvent(ev), 'e9');
      final body = jsonDecode(calls[0].body) as Map;
      expect(body['agency_id'], 'ag1');
      expect(body['trip_id'], isNull, reason: "boş sefer null gider");
      expect(body['date'], '2026-12-26T06:00:00.000Z');
      await repo.updateEvent(ev);
      expect(calls[1].method, 'PATCH');
      expect(calls[1].url.path, '/v1/events/e9');
      expect((jsonDecode(calls[1].body) as Map).containsKey('agency_id'), isFalse);
      await repo.deleteEvent('e9');
      expect(calls[2].method, 'DELETE');
    });
  });

  group('ApiCurrencyRepository', () {
    test('değer metne çevrilir; 5 dk önbellek; yazınca önbellek silinir', () async {
      handler = (req) async => req.method == 'GET'
          ? _json(200, {'items': [{'id': 'c1', 'agency_id': 'ag1', 'name': 'USD', 'value': 3.75, 'emoji': null},
                                  {'id': 'c2', 'agency_id': 'ag1', 'name': 'EUR', 'value': 4.0, 'emoji': '€'}]})
          : _json(201, {'id': 'c3'});
      final repo = ApiCurrencyRepository(client: api)..clearCache();
      final l = await repo.getCurrenciesByAgency('ag1');
      expect(l.map((c) => c.value), ['3.75', '4']);
      expect(l.first.emoji, '');
      await repo.getCurrenciesByAgency('ag1');
      expect(calls.length, 1, reason: 'önbellekten');
      expect(await repo.createCurrency(const CurrencyModel(id: '', emoji: ' ', name: 'SAR', value: '1,00', agencyId: 'ag1')), 'c3');
      expect(jsonDecode(calls[1].body), {'agency_id': 'ag1', 'name': 'SAR', 'value': '1,00', 'emoji': null});
      await repo.getCurrenciesByAgency('ag1');
      expect(calls.length, 3, reason: 'yazmadan sonra yeniden çekilir');
    });
  });

  group('ApiPrayerTimeRepository', () {
    test('girişsiz okuma, Firestore biçimine çevirme ve uygulama', () async {
      handler = (_) async => _json(200, {
        'items': [{'city': 'mekke', 'day': '2026-12-25', 'gun': 'Perşembe', 'hicri': '5 Recep', 'imsak': '05:10',
                   'gunes': null, 'ogle': null, 'ikindi': null, 'aksam': null, 'yatsi': null, 'manual': true}],
      });
      final d = await ApiPrayerTimeRepository(client: api).manualOverride(EzanSehri.mekke, DateTime(2026, 12, 25));
      expect(calls.single.url.queryParameters, {'city': 'mekke', 'day': '2026-12-25'});
      expect(calls.single.headers.containsKey('Authorization'), isFalse, reason: 'açık uç');
      expect(d!['manual'], isTrue);
      expect(d['date'], '2026-12-25');
      expect(d['day'], 'Perşembe');
      final hesap = PrayerTimeModel.hesapla(EzanSehri.mekke, DateTime(2026, 12, 25));
      final m = PrayerTimeRepository.applyOverride(hesap, PrayerTimeModel.fromJson(d));
      expect(m.imsak, '05:10');
      expect(m.ogle, hesap.ogle, reason: 'boş vakit hesaplanandan');
    });

    test('ETag: ikinci okumada If-None-Match gider, 304 önbellekteki gövdeyle çözülür', () async {
      handler = (req) async => req.headers['If-None-Match'] == '"e1"'
          ? http.Response('', 304, headers: {'etag': '"e1"'})
          : http.Response(jsonEncode({'items': [{'city': 'medine', 'day': '2026-12-24', 'imsak': '05:30'}]}), 200,
              headers: {'content-type': 'application/json', 'etag': '"e1"'});
      final repo = ApiPrayerTimeRepository(client: api);
      final a = await repo.manualOverride(EzanSehri.medine, DateTime(2026, 12, 24));
      final b = await repo.manualOverride(EzanSehri.medine, DateTime(2026, 12, 24));
      expect(calls.length, 2);
      expect(calls.last.headers['If-None-Match'], '"e1"');
      expect(b, a);
      expect(b!['imsak'], '05:30');
    });

    test('kayıt yoksa null', () async {
      handler = (_) async => _json(200, {'items': []});
      expect(await ApiPrayerTimeRepository(client: api).manualOverride(EzanSehri.medine, DateTime(2026, 12, 25)), isNull);
    });
  });

  group('İçerik, cami, paket akışları (RealtimeHub.refreshing)', () {
    test('content: get + watch kanal olayında yeniden çeker; merge PUT', () async {
      var imam = 'Sudais';
      handler = (req) async => req.method == 'GET'
          ? _json(200, {'path': 'cuma', 'data': {'mekke': {'imam': imam}}, 'updated_at': null})
          : _json(200, {'path': 'cuma', 'data': {}});
      final hub = _FakeHub();
      final repo = ApiContentRepository(client: api, hub: hub);
      final got = <String>[];
      final sub = repo.watch('cuma').listen((d) => got.add('${(d!['mekke'] as Map)['imam']}'));
      await pumpEventQueue();
      expect(got, ['Sudais']);
      expect(hub.ch.keys, ['content:cuma']);
      imam = 'Huzeyfi';
      hub.fire('content:cuma');
      await pumpEventQueue();
      hub.fire('content:cuma');
      await pumpEventQueue();
      expect(got, ['Sudais', 'Huzeyfi'], reason: 'aynı değer tekrar yayılmaz');
      await sub.cancel();
      await repo.merge('cuma', {'medine': {'imam': 'x'}});
      expect(jsonDecode(calls.last.body), {'data': {'medine': {'imam': 'x'}}, 'merge': true});
      expect(calls.last.method, 'PUT');
    });

    test('cami: bilgi izleme (girişsiz), öneri listesi, uygula/sil uçları', () async {
      handler = (req) async {
        final p = req.url.path;
        if (p == '/v1/cami/node_1') {
          return _json(200, {'cami_id': 'node_1', 'bilgi': {'vakif_adi': 'Vakıf', 'ozellikler': {'otopark': true}},
            'updated_at': '2026-12-25T10:00:00Z'});
        }
        if (p == '/v1/cami/node_1/oneriler') {
          return _json(200, {'items': [{'id': 'o1', 'cami_id': 'node_1', 'uid': 'u5', 'created_at': null,
            'bilgi': {'vakif_adi': 'Öneri'}}]});
        }
        return _json(200, {'ok': true});
      };
      final hub = _FakeHub();
      final repo = ApiCamiBilgiRepository(client: api, hub: hub);
      final b = await repo.bilgiIzle('node_1').first;
      expect(b!.vakifAdi, 'Vakıf');
      expect(b.ozellikler, {'otopark': true});
      expect(b.guncellendi, DateTime.utc(2026, 12, 25, 10).toLocal());
      expect(calls.first.headers.containsKey('Authorization'), isFalse);
      final o = (await repo.onerileriIzle('node_1').first).single;
      expect([o.id, o.uid, o.bilgi.vakifAdi], ['o1', 'u5', 'Öneri']);
      const cami = Cami(id: 'node_1', ad: 'Mescid', lat: 41, lng: 29, tags: {});
      await repo.oneriGonder(cami, b);
      expect(calls.last.url.path, '/v1/cami/node_1/oneriler');
      final body = jsonDecode(calls.last.body) as Map;
      expect([body['cami_adi'], body['lat'], body['vakif_adi']], ['Mescid', 41.0, 'Vakıf']);
      await repo.oneriyiUygula(cami, o);
      expect([calls.last.method, calls.last.url.path], ['POST', '/v1/cami-oneriler/o1/apply']);
      await repo.oneriyiSil(o);
      expect([calls.last.method, calls.last.url.path], ['DELETE', '/v1/cami-oneriler/o1']);
    });

    test('paketler: girişsiz liste, content:paketler kanalı', () async {
      handler = (_) async => _json(200, {'items': [{'id': 'umre', 'fiyat': 349.99, 'para': 'TRY'}]});
      final hub = _FakeHub();
      final l = await ApiPaketRepository(client: api, hub: hub).izle().first;
      expect(l.single['id'], 'umre');
      expect(hub.ch.keys, ['content:paketler']);
      expect(calls.single.url.path, '/v1/public/paketler');
    });
  });
}
