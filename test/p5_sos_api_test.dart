import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/realtime_hub.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/arkadas_takibi/models/arkadas_models.dart';
import 'package:umrerehberim/features/sos/data/api_sos_backend.dart';
import 'package:umrerehberim/features/sos/mesh/api_sos_relay_backend.dart';
import 'package:umrerehberim/features/sos/mesh/sos_mesh.dart';
import 'package:umrerehberim/features/sos/mesh/sos_protocol.dart';

class _FakeHub extends RealtimeHub {
  final _c = <String, StreamController<RtEvent>>{};
  final watched = <String>[];

  @override
  Stream<RtEvent> watch(String channel) {
    watched.add(channel);
    return (_c[channel] ??= StreamController<RtEvent>.broadcast()).stream;
  }

  void fire(String channel) => _c[channel]?.add(RtEvent.fromJson({'seq': 1, 'k': channel, 'tur': 'sos.updated', 'ref_id': ''}));

  @override
  void setForeground(bool foreground) {}

  @override
  Future<void> dispose() async {}
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 20));

Map<String, Object?> _alert(String id, {String status = 'active', String uid = 'u2', String trip = 'T1', double lat = 21.4}) => {
  'id': id,
  'uid': uid,
  'agency_id': 'A',
  'user_name': 'Ayşe',
  'user_tel': '',
  'trip_id': trip,
  'trip_name': '',
  'hotel_name': '',
  'status': status,
  'sos_type': 'lost',
  'battery': 50,
  'mesh_id': null,
  'latitude': lat,
  'longitude': 39.8,
  'accuracy': 10.0,
  'location_at': '2026-12-25T10:00:00.000Z',
  'created_at': '2026-12-25T10:00:00.000Z',
  'updated_at': '2026-12-25T10:00:00.000Z',
  'acked_by': null,
  'acked_by_name': null,
  'acked_at': null,
  'resolved_by': null,
  'resolved_by_name': null,
  'resolved_at': null,
  'resolution': null,
  'relayed_by': null,
  'relayed_by_name': null,
};

MeshSosAlert _mesh({bool loc = true}) => MeshSosAlert(
  id: '0123456789abcdef',
  plain: SosPlain(
    kind: SosKind.health,
    battery: 40,
    lat: loc ? 21.42 : null,
    lon: loc ? 39.82 : null,
    accuracy: 12,
    fixAt: loc ? DateTime.utc(2026, 12, 25, 10) : null,
    startedAt: DateTime.utc(2026, 12, 25, 10),
    uid: 'u2',
    name: 'Ayşe',
    signPub: Uint8List(32),
  ),
  viaAgency: true,
  friendId: null,
  epoch: 0,
  lastTs: 0,
  lastSeq: 0,
  source: FixSource.bluetooth,
  hops: 1,
  receivedAt: DateTime.now(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> reqs;
  late Map<String, http.Response Function(http.Request)> routes;
  late ApiClient api;
  late SessionStore store;
  late _FakeHub hub;

  http.Response json(Object? o, [int code = 200]) =>
      http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});
  http.Response err(int code, String e) => json({'error': e, 'message': e}, code);
  Map<String, dynamic> body(http.Request r) => jsonDecode(r.body) as Map<String, dynamic>;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    reqs = [];
    routes = {};
    final client = MockClient((r) async {
      reqs.add(r);
      final f = routes['${r.method} ${r.url.path.replaceFirst('/v1', '')}'];
      return f == null ? err(404, 'not_found') : f(r);
    });
    store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u2');
    api = ApiClient(httpClient: client, store: store);
    hub = _FakeHub();
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  group('ApiSosBackend', () {
    late ApiSosBackend b;
    setUp(() => b = ApiSosBackend(client: api, hub: hub, fallbackEvery: const Duration(hours: 1)));

    test('açma: mesh kimliği sunucu kimliği olur; boş sefer null gider', () async {
      routes['POST /sos'] = (r) => json({'alert': _alert('sos_${body(r)['mesh_id']}'), 'created': true}, 201);
      final c = b.create(
        uid: 'u2', agencyId: 'A', userName: 'Ayşe', userTel: '5', tripId: '', tripName: '', hotelName: '',
        meshId: 'aaaaaaaaaaaaaaaa', sosType: 'lost', battery: 150,
      );
      expect(c.id, 'sos_aaaaaaaaaaaaaaaa');
      expect(await c.committed, 'sos_aaaaaaaaaaaaaaaa');
      final j = body(reqs.single);
      expect(j['trip_id'], isNull);
      expect(j['battery'], 100);
      expect(j.containsKey('latitude'), isFalse);
    });

    test('açma: mesh yoksa 16 haneli kimlik üretilir; açık uyarı varsa onun kimliği döner', () async {
      routes['POST /sos'] = (_) => json({'alert': _alert('eskiuyari'), 'created': false});
      final c = b.create(uid: 'u2', agencyId: 'A', userName: 'A', userTel: '', tripId: 'T1', tripName: '', hotelName: '');
      expect(c.id, matches(RegExp(r'^sos_[0-9a-f]{16}$')));
      expect(await c.committed, 'eskiuyari');
    });

    test('kapatma, gördüm, çözüldü doğru uçlara gider', () async {
      routes['PATCH /sos/x1'] = (_) => json({'alert': _alert('x1')});
      routes['POST /sos/x1/ack'] = (_) => json({'alert': _alert('x1')});
      routes['POST /sos/x1/resolve'] = (_) => json({'alert': _alert('x1')});
      await b.closeBySelf('x1', uid: 'u2', name: 'A', resolution: 'found');
      await b.acknowledge('x1', uid: 's1', name: 'R');
      await b.resolveByStaff('x1', uid: 's1', name: 'R');
      expect(body(reqs[0]), {'status': 'resolved', 'resolution': 'found'});
      expect(body(reqs[2]), {'resolution': 'resolved'});
    });

    test('aktarım: konumlu paket relay ucuna; iptal resolve ucuna, 404/409 başarı sayılır', () async {
      routes['POST /sos/relay'] = (_) => json({'alert': _alert('sos_0123456789abcdef'), 'created': true}, 201);
      expect(await b.relayFromMesh(_mesh(), cancelled: false, agencyId: 'A', staffUid: 's1', staffName: 'R'), isTrue);
      final j = body(reqs.single);
      expect(j['uid'], 'u2');
      expect(j['mesh_id'], '0123456789abcdef');
      expect(j['sos_type'], 'health');
      expect(j['location_at'], '2026-12-25T10:00:00.000Z');

      routes['POST /sos/sos_0123456789abcdef/resolve'] = (_) => err(404, 'not_found');
      expect(await b.relayFromMesh(_mesh(), cancelled: true, agencyId: 'A', staffUid: 's1', staffName: 'R'), isTrue);
      routes['POST /sos/sos_0123456789abcdef/resolve'] = (_) => err(409, 'sos_closed');
      expect(await b.relayFromMesh(_mesh(), cancelled: true, agencyId: 'A', staffUid: 's1', staffName: 'R'), isTrue);
    });

    test('acente listesi sos: kanalıyla yenilenir; rehber listesi kapsamla süzülür', () async {
      var items = [_alert('a1')];
      routes['GET /sos'] = (r) {
        expect(r.url.queryParameters['status'], 'active');
        return json({'items': items});
      };
      final got = <List<String>>[];
      final sub = b.watchActiveFor('A').listen((l) => got.add(l.map((a) => a.id).toList()));
      await _tick();
      expect(hub.watched, contains('sos:A'));
      items = [_alert('a1'), _alert('a2', uid: 'u3', trip: 'T9')];
      hub.fire('sos:A');
      await _tick();
      expect(got, [
        ['a1'],
        ['a1', 'a2'],
      ]);
      await sub.cancel();

      final g = await b.activeForGuide(agencyId: 'A', tripIds: ['T9'], guestUids: []).first;
      expect(g.map((a) => a.id), ['a2']);
      expect(await b.activeForGuide(agencyId: 'A', tripIds: []).first, isEmpty);
    });

    test('tek uyarı: 404 kesin yok; varsa sahibi ve acente kanalları dinlenir', () async {
      routes['GET /sos/yok'] = (_) => err(404, 'not_found');
      final s0 = await b.watchAlert('yok').first;
      expect(s0.alert, isNull);
      expect(s0.serverConfirmed, isTrue);

      routes['GET /sos/x1'] = (_) => json({'alert': _alert('x1')});
      final states = <String?>[];
      final sub = b.watchAlert('x1').listen((s) => states.add(s.alert?.status));
      await _tick();
      expect(hub.watched, containsAll(['sos:A', 'user:u2']));
      routes['GET /sos/x1'] = (_) => json({'alert': _alert('x1', status: 'resolved')});
      hub.fire('user:u2');
      await _tick();
      expect(states.first, 'active');
      expect(states.last, 'resolved');
      await sub.cancel();
    });
  });

  group('ApiSosRelayBackend', () {
    late ApiSosRelayBackend r;
    setUp(() => r = ApiSosRelayBackend(client: api, hub: hub, store: store, fallbackEvery: const Duration(hours: 1)));

    test('oturum kimliği; yükleme 409 normal', () async {
      expect(r.available, isTrue);
      expect(r.uid, 'u2');
      routes['PUT /sos-relay/aaaaaaaaaaaaaaaa/bbbbbbbbbbbbbbbbbbbbbbbb'] = (_) => err(409, 'exists');
      await r.upload('aaaaaaaaaaaaaaaa', 'bbbbbbbbbbbbbbbbbbbbbbbb', 'P' * 80);
      expect(body(reqs.single), {'p': 'P' * 80});
    });

    test('kutu dinleme: son 30 paket', () async {
      routes['GET /sos-relay/aaaaaaaaaaaaaaaa'] = (_) => json({
        'items': [
          for (var i = 0; i < 35; i++) {'pid': 'p$i', 'p': 'x', 'at': i, 'by': 'u9'},
        ],
      });
      final l = await r.watch('aaaaaaaaaaaaaaaa').first;
      expect(l.length, 30);
      expect(l.first.pid, 'p5');
      expect(hub.watched, contains('sos_relay:aaaaaaaaaaaaaaaa'));
    });

    test('acente anahtarı: yoksa oluşturulur, sonra önbellekten', () async {
      routes['GET /agency-secrets/A'] = (_) => err(404, 'not_found');
      final key = base64.encode(List.filled(32, 7));
      routes['POST /agency-secrets/A'] = (_) => json({'agency_id': 'A', 'sos_key': key, 'created': false});
      final k = await r.agencyKey('A');
      expect(k, List.filled(32, 7));
      routes.remove('POST /agency-secrets/A');
      routes['GET /agency-secrets/A'] = (_) => err(500, 'server_error');
      expect(await r.agencyKey('A'), List.filled(32, 7)); // ağ hatasında kayıtlı anahtar
    });

    test('imza anahtarı: yoksa null', () async {
      routes['GET /sos-pubs/u5'] = (_) => err(404, 'not_found');
      expect(await r.signPubOf('u5'), isNull);
      routes['PUT /me/sos-pub'] = (_) => json({'uid': 'u2', 'pub': 'k'});
      await r.publishSignPub('k');
      expect(body(reqs.last), {'pub': 'k'});
    });
  });
}
