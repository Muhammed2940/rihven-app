import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/common/services/telsiz_status_api_service.dart';
import 'package:umrerehberim/common/services/telsiz_token_provider.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/realtime_hub.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/telsiz/models/telsiz_broadcast.dart';

class _Hub extends RealtimeHub {
  @override
  Stream<RtEvent> watch(String channel) => const Stream.empty();
  @override
  void setForeground(bool foreground) {}
  @override
  Future<void> dispose() async {}
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 20));

Map<String, Object?> _bc({bool live = true, String? speaker}) => {
  'id': 'ag_1_t_9',
  'agency_id': 'ag_1',
  'trip_id': 't_9',
  'live': live,
  'room': 'telsiz_ag_1_t_9',
  'guide_id': 'g1',
  'guide_name': 'Rehber',
  'speaker_uid': speaker,
  'speaker_name': speaker == null ? null : 'Ali',
  'started_at': '2026-12-25T10:00:00.000Z',
  'updated_at': '2026-12-25T10:01:00.000Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> reqs;
  late Map<String, http.Response Function(http.Request)> routes;
  late ApiClient api;
  late ApiTelsizStatusService s;

  http.Response json(Object? o, [int code = 200]) =>
      http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});
  Map<String, dynamic> body(http.Request r) => jsonDecode(r.body) as Map<String, dynamic>;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    reqs = [];
    routes = {};
    final client = MockClient((r) async {
      reqs.add(r);
      final f = routes['${r.method} ${r.url.path.replaceFirst('/v1', '')}'];
      return f == null ? json({'error': 'not_found', 'message': 'x'}, 404) : f(r);
    });
    final store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'g1');
    api = ApiClient(httpClient: client, store: store);
    s = ApiTelsizStatusService(client: api, hub: _Hub(), fallbackEvery: const Duration(hours: 1));
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  test('acente yayınları: ISO tarih, söz sahibi null → boş', () async {
    routes['GET /telsiz'] = (r) {
      expect(r.url.queryParameters['agency_id'], 'ag_1');
      return json({
        'items': [_bc()],
      });
    };
    final got = await s.watchAgency('ag_1').first;
    final b = got.single;
    expect(b.id, TelsizBroadcast.docId('ag_1', 't_9'));
    expect(b.updatedAt, DateTime.utc(2026, 12, 25, 10, 1));
    expect(b.speakerUid, '');
    expect(b.isActive(DateTime.utc(2026, 12, 25, 10, 2)), isTrue);
    expect(b.isActive(DateTime.utc(2026, 12, 25, 10, 5)), isFalse);
  });

  test('yayına başla / nabız / bitir gövdeleri', () async {
    routes['PUT /telsiz/ag_1_t_9'] = (_) => json({'broadcast': _bc()});
    await s.goLive(agencyId: 'ag_1', tripId: 't_9', guideId: 'g1', guideName: 'Rehber');
    await s.heartbeat('ag_1', 't_9');
    await s.end('ag_1', 't_9');
    expect(body(reqs[0]), {'agency_id': 'ag_1', 'trip_id': 't_9', 'live': true, 'guide_name': 'Rehber', 'speaker_uid': null});
    expect(body(reqs[1]), {'agency_id': 'ag_1', 'trip_id': 't_9', 'live': true});
    expect(body(reqs[2]), {'agency_id': 'ag_1', 'trip_id': 't_9', 'live': false});
  });

  test('söz ver: acente/sefer yayından öğrenilir; söz geri al', () async {
    routes['GET /telsiz/ag_1_t_9'] = (_) => json({'broadcast': _bc()});
    routes['PUT /telsiz/ag_1_t_9'] = (_) => json({'broadcast': _bc(speaker: 'm1')});
    await s.grantTalk('ag_1_t_9', 'm1', 'Ali');
    await s.clearSpeaker('ag_1_t_9');
    final puts = reqs.where((r) => r.method == 'PUT').toList();
    expect(body(puts[0]), {'agency_id': 'ag_1', 'trip_id': 't_9', 'speaker_uid': 'm1', 'speaker_name': 'Ali'});
    expect(body(puts[1]), {'agency_id': 'ag_1', 'trip_id': 't_9', 'speaker_uid': null});
    expect(reqs.where((r) => r.method == 'GET').length, 1, reason: 'acente bir kez sorulur');
  });

  test('yayın silinmişse null; misafir sözü bırakır (403 yutulur)', () async {
    final got = <TelsizBroadcast?>[];
    final sub = s.watchBroadcast('ag_1_all').listen(got.add);
    await _tick();
    expect(got, [null]);
    await sub.cancel();

    routes['POST /telsiz/ag_1_t_9/release'] = (_) => json({'error': 'forbidden', 'message': 'Şu an söz sizde değil.'}, 403);
    await s.releaseSpeaker('ag_1_t_9');
  });

  test('söz istekleri: liste, kendi isteğim, iste / geri çek / temizle', () async {
    routes['GET /telsiz/ag_1_t_9'] = (_) => json({'broadcast': _bc()});
    routes['GET /telsiz/ag_1_t_9/talk-requests'] = (_) => json({
      'items': [
        {'uid': 'm1', 'name': 'Ali', 'requested_at': '2026-12-25T10:00:30.000Z'},
      ],
    });
    routes['POST /telsiz/ag_1_t_9/talk-requests'] = (_) => json({'request': {}}, 201);
    routes['DELETE /telsiz/ag_1_t_9/talk-requests/m1'] = (_) => json({'ok': true, 'deleted': 1});
    routes['DELETE /telsiz/ag_1_t_9/talk-requests'] = (_) => json({'ok': true, 'deleted': 0});

    final list = await s.watchRequests('ag_1_t_9').first;
    expect(list.single.name, 'Ali');
    expect(list.single.requestedAt, DateTime.utc(2026, 12, 25, 10, 0, 30));
    expect(await s.watchMyRequest('ag_1_t_9', 'm1').first, isTrue);
    expect(await s.watchMyRequest('ag_1_t_9', 'm2').first, isFalse);

    await s.requestTalk('ag_1_t_9', 'm1', 'Ali');
    await s.deleteRequest('ag_1_t_9', 'm1');
    await s.clearRequests('ag_1_t_9');
    expect(body(reqs.firstWhere((r) => r.method == 'POST')), {'name': 'Ali'});
    expect(reqs.where((r) => r.method == 'DELETE').map((r) => r.url.path).toList(), [
      '/v1/telsiz/ag_1_t_9/talk-requests/m1',
      '/v1/telsiz/ag_1_t_9/talk-requests',
    ]);
  });

  test('jeton: sunucu yanıtı ve yetki hatası', () async {
    routes['POST /telsiz/token'] = (r) {
      expect(body(r), {'room': 'telsiz_ag_1_t_9', 'name': 'Rehber'});
      return json({'token': 'jwt', 'url': 'wss://lk.test'});
    };
    final p = ApiTokenProvider(client: api);
    final d = await p.fetch(roomName: 'telsiz_ag_1_t_9', identity: 'g1', name: 'Rehber', canPublish: true);
    expect(d.token, 'jwt');
    expect(d.serverUrl, 'wss://lk.test');

    routes['POST /telsiz/token'] = (_) => json({'error': 'forbidden', 'message': 'Bu odaya giremezsiniz.'}, 403);
    await expectLater(
      p.fetch(roomName: 'telsiz_x', identity: 'g1', name: 'R', canPublish: true),
      throwsA(isA<TelsizTokenException>().having((e) => e.statusCode, 'statusCode', 403)),
    );
  });
}
