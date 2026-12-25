import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:umrerehberim/common/services/push_device_service.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> reqs;
  late Map<String, http.Response Function(http.Request)> routes;
  late StreamController<String> refresh;
  late ApiPushDeviceService s;

  http.Response json(Object? o, [int code = 200]) =>
      http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});
  Map<String, dynamic> body(http.Request r) => jsonDecode(r.body) as Map<String, dynamic>;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    reqs = [];
    routes = {};
    refresh = StreamController<String>.broadcast();
    final client = MockClient((r) async {
      reqs.add(r);
      final f = routes['${r.method} ${r.url.path.replaceFirst('/v1', '')}'];
      return f == null ? json({'error': 'not_found', 'message': 'x'}, 404) : f(r);
    });
    final store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
    s = ApiPushDeviceService(client: ApiClient(httpClient: client, store: store), tokenRefresh: refresh.stream, platform: 'android');
  });

  tearDown(() async {
    BackendConfig.debugApiBaseOverride = null;
    await refresh.close();
  });

  test('kayıt: gövde, cihaz kimliği saklanır; konuya abone olunmaz', () async {
    routes['POST /push/devices'] = (_) => json({
      'device': {'id': 'd1', 'provider': 'fcm', 'platform': 'android'},
    });
    expect(s.usesTopics, isFalse);
    await s.register('u1', 'tok-123456789');
    final b = body(reqs.single);
    expect(b['provider'], 'fcm');
    expect(b['platform'], 'android');
    expect(b['token'], 'tok-123456789');
    expect(b.keys.toSet().difference({'provider', 'platform', 'token', 'locale'}), isEmpty);
    expect((await SharedPreferences.getInstance()).getString(ApiPushDeviceService.deviceIdKey), 'd1');
  });

  test('jeton yenilenince yeniden kaydedilir; çıkışta silinir ve dinleme biter', () async {
    routes['POST /push/devices'] = (_) => json({
      'device': {'id': 'd1'},
    });
    routes['DELETE /push/devices/d1'] = (_) => json({'ok': true});
    await s.register('u1', 'tok-aaaaaaaaaa');
    refresh.add('tok-bbbbbbbbbb');
    await _tick();
    expect(reqs.map((r) => r.method).toList(), ['POST', 'POST']);
    expect(body(reqs.last)['token'], 'tok-bbbbbbbbbb');

    await s.unregister('u1');
    expect(reqs.last.method, 'DELETE');
    expect((await SharedPreferences.getInstance()).getString(ApiPushDeviceService.deviceIdKey), isNull);
    refresh.add('tok-cccccccccc');
    await _tick();
    expect(reqs.length, 3, reason: 'çıkıştan sonra yenileme gönderilmez');
  });

  test('çıkış: kayıt yoksa istek yok; sunucuda yoksa (404) yerel kayıt yine silinir', () async {
    await s.unregister('u1');
    expect(reqs, isEmpty);
    SharedPreferences.setMockInitialValues({ApiPushDeviceService.deviceIdKey: 'eski'});
    await s.unregister('u1');
    expect(reqs.single.url.path, '/v1/push/devices/eski');
    expect((await SharedPreferences.getInstance()).getString(ApiPushDeviceService.deviceIdKey), isNull);
  });
}
