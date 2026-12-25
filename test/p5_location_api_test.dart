import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/common/services/location_api_service.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/realtime_hub.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/features/admin/models/user_location_model.dart';

class _FakeHub extends RealtimeHub {
  final _c = <String, StreamController<RtEvent>>{};
  final watched = <String>[];

  @override
  Stream<RtEvent> watch(String channel) {
    watched.add(channel);
    return (_c[channel] ??= StreamController<RtEvent>.broadcast()).stream;
  }

  void fire(String channel) => _c[channel]?.add(RtEvent.fromJson({'seq': 1, 'k': channel, 'tur': 'location.changed', 'ref_id': ''}));

  @override
  void setForeground(bool foreground) {}

  @override
  Future<void> dispose() async {}
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 20));

Map<String, Object?> _loc(String uid, double lat, int ts) => {
  'uid': uid,
  'agency_id': 'A',
  'user_name': 'Ad $uid',
  'user_type': 'misafir',
  'latitude': lat,
  'longitude': 39.82,
  'accuracy': 8.0,
  'timestamp': ts,
  'received_at': ts,
};

Position _pos() => Position(
  latitude: 21.42,
  longitude: 39.82,
  timestamp: DateTime.fromMillisecondsSinceEpoch(1766656800000),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> reqs;
  late Map<String, http.Response Function(http.Request)> routes;
  late ApiLocationBackend b;
  late _FakeHub hub;

  http.Response json(Object? o, [int code = 200]) =>
      http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    reqs = [];
    routes = {};
    final client = MockClient((r) async {
      reqs.add(r);
      final f = routes['${r.method} ${r.url.path.replaceFirst('/v1', '')}'];
      return f == null ? json({'error': 'not_found'}, 404) : f(r);
    });
    final store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
    hub = _FakeHub();
    b = ApiLocationBackend(client: ApiClient(httpClient: client, store: store), hub: hub, fallbackEvery: const Duration(hours: 1));
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  test('yazma: PUT /locations/me nokta gövdesi; 429 sessizce geçer', () async {
    routes['PUT /locations/me'] = (_) => json({'ok': true});
    await b.updateUserLocation(agencyId: 'A', uid: 'u1', userName: 'Ali', position: _pos());
    final body = jsonDecode(reqs.single.body) as Map;
    expect(body, {'latitude': 21.42, 'longitude': 39.82, 'accuracy': 5.0, 'timestamp': 1766656800000});

    routes['PUT /locations/me'] = (_) => json({'error': 'rate_limited', 'message': 'x'}, 429);
    await b.updatePersonalLocation(uid: 'u1', position: _pos()); // fırlatmaz
  });

  test('silme hatası yutulur', () async {
    routes['DELETE /locations/me'] = (_) => json({'error': 'server_error'}, 500);
    await b.removeUserLocation(agencyId: 'A', uid: 'u1');
    expect(reqs.single.method, 'DELETE');
  });

  test('acente akışı RTDB biçiminde, kanal olayında yenilenir, aynı veri tekrar yayılmaz', () async {
    var lat = 21.40;
    routes['GET /locations'] = (r) {
      expect(r.url.queryParameters['agency_id'], 'A');
      return json({'items': [_loc('u2', lat, 1000)], 'server_time': 1});
    };
    final got = <Map<String, Map<String, dynamic>>>[];
    final sub = b.watchAgency('A').listen(got.add);
    await _tick();
    expect(hub.watched, containsAll(['konum:A', 'agency:A']));
    expect(got.single['u2']!['userName'], 'Ad u2');
    final m = UserLocationModel.fromRtdb('u2', got.single['u2']!);
    expect(m.latitude, 21.40);
    expect(m.timestamp.millisecondsSinceEpoch, 1000);

    hub.fire('konum:A'); // değişiklik yok
    await _tick();
    expect(got.length, 1);

    lat = 21.41;
    hub.fire('agency:A');
    await _tick();
    expect(got.length, 2);
    expect(got.last['u2']!['latitude'], 21.41);
    await sub.cancel();
  });

  test('tek kişi: 404 → null', () async {
    routes['GET /locations/u9'] = (_) => json({'error': 'not_found', 'message': 'Konum'}, 404);
    final v = await b.watchUser('A', 'u9').first;
    expect(v, isNull);
  });
}
