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
import 'package:umrerehberim/features/aile_takibi/data/api_tracking_backend.dart';
import 'package:umrerehberim/features/aile_takibi/models/tracking_link.dart';

class _Hub extends RealtimeHub {
  @override
  Stream<RtEvent> watch(String channel) => const Stream.empty();
  @override
  void setForeground(bool foreground) {}
  @override
  Future<void> dispose() async {}
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 20));

final _h = 'a' * 64;

Map<String, Object?> _link({String label = 'Annem', bool revoked = false, String? hidden}) => {
  'hash': _h,
  'owner_uid': 'u1',
  'kind': 'acente',
  'agency_id': 'A',
  'label': label,
  'approx': false,
  'hidden_until': hidden,
  'revoked': revoked,
  'created_at': '2026-12-25T10:00:00.000Z',
  'expires_at': '2027-01-20T10:00:00.000Z',
  'pub_name': null,
  'pub_lat': null,
  'pub_lng': null,
  'pub_accuracy': null,
  'pub_updated_at': null,
};

TrackingLink _model({bool hidden = false, bool expired = false}) => TrackingLink(
  hash: _h,
  ownerUid: 'u1',
  kind: 'acente',
  agencyId: 'A',
  label: 'Annem',
  approx: false,
  hiddenUntil: hidden ? DateTime.now().add(const Duration(hours: 1)) : null,
  revoked: false,
  createdAt: DateTime.now(),
  expiresAt: expired ? DateTime.now().subtract(const Duration(days: 1)) : DateTime.utc(2027, 1, 20, 10),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> reqs;
  late Map<String, http.Response Function(http.Request)> routes;
  late ApiTrackingBackend b;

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
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
    b = ApiTrackingBackend(client: ApiClient(httpClient: client, store: store), hub: _Hub(), refreshEvery: const Duration(hours: 1));
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  test('liste ISO tarihlerle çözülür; kendi değişikliğimizden sonra yenilenir', () async {
    var label = 'Annem';
    routes['GET /tracking-links'] = (_) => json({
      'items': [_link(label: label)],
    });
    routes['PATCH /tracking-links/$_h'] = (r) {
      label = body(r)['label'] as String;
      return json({'link': _link(label: label)});
    };
    final got = <List<TrackingLink>>[];
    final sub = b.watchMine('u1').listen(got.add);
    await _tick();
    expect(got.single.single.expiresAt, DateTime.utc(2027, 1, 20, 10));
    expect(got.single.single.isActive(DateTime.utc(2026, 12, 26)), isTrue);

    await b.update(_h, label: 'Babam');
    await _tick();
    expect(got.last.single.label, 'Babam');
    await sub.cancel();
  });

  test('oluşturma gövdesi: hash, etiket, yaklaşık, bitiş (UTC ISO)', () async {
    routes['POST /tracking-links'] = (_) => json({'link': _link()}, 201);
    await b.create(_model());
    expect(body(reqs.single), {'hash': _h, 'label': 'Annem', 'approx': false, 'expires_at': '2027-01-20T10:00:00.000Z'});
  });

  test('gizle / göster / iptal alanları', () async {
    routes['PATCH /tracking-links/$_h'] = (_) => json({'link': _link()});
    final until = DateTime.utc(2026, 12, 25, 12);
    await b.update(_h, hiddenUntil: until);
    await b.update(_h, clearHidden: true);
    await b.update(_h, revoked: true);
    expect(body(reqs[0]), {'hidden_until': '2026-12-25T12:00:00.000Z'});
    expect(body(reqs[1]), {'hidden_until': null});
    expect(body(reqs[2]), {'revoked': true});
  });

  test('konum yayını: görünürse yazar, gizliyse temizler, süresi dolmuşsa dokunmaz', () async {
    routes['PUT /tracking-links/$_h/position'] = (_) => json({'link': _link()});
    await b.publish(link: _model(), ownerUid: 'u1', userName: 'Ayşe Demir', lat: 21.4, lng: 39.8, accuracy: 9);
    expect(body(reqs.last), {'name': 'Ayşe', 'latitude': 21.4, 'longitude': 39.8, 'accuracy': 9.0});
    await b.publish(link: _model(hidden: true), ownerUid: 'u1', userName: 'Ayşe', lat: 21.4, lng: 39.8);
    expect(body(reqs.last), {'latitude': null});
    final n = reqs.length;
    await b.publish(link: _model(expired: true), ownerUid: 'u1', userName: 'Ayşe', lat: 1, lng: 1);
    expect(reqs.length, n);
  });

  test('temizleme hatası (iptal edilmiş bağlantı) yutulur; kim baktı listesi', () async {
    routes['PUT /tracking-links/$_h/position'] = (_) => json({'error': 'link_revoked', 'message': 'x'}, 409);
    await b.publish(link: _model(hidden: true), ownerUid: 'u1', userName: 'A');
    routes['GET /tracking-links/$_h/views'] = (_) => json({
      'items': [
        {'visitor_key': 'v', 'device': 'mobil', 'count': 3, 'first_at': '2026-12-25T09:00:00.000Z', 'last_at': '2026-12-25T10:00:00.000Z'},
      ],
    });
    final v = await b.views(_h);
    expect(v.single.count, 3);
    expect(v.single.lastAt, DateTime.utc(2026, 12, 25, 10));
  });

  test('hesap silme: tüm bağlantılar silinir', () async {
    routes['GET /tracking-links'] = (_) => json({
      'items': [_link()],
    });
    routes['DELETE /tracking-links/$_h'] = (_) => json({'ok': true});
    await b.deleteAllFor('u1');
    expect(reqs.where((r) => r.method == 'DELETE').length, 1);
  });
}
