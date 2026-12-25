import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/session_store.dart';

/// Arka plan konum servisi ayrı isolate'te kendi SessionStore kopyasıyla çalışır. Öteki isolate
/// yenileme jetonunu döndürdüyse bu kopya eski jetonu göndermemeli; sunucu yarışta 409 refresh_race der.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response json(Object? o, [int code = 200]) =>
      http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});

  late List<String> sentRefresh;
  late http.Response Function(String rt) onRefresh;
  late ApiClient api;
  late SessionStore store;
  const other = FlutterSecureStorage();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    sentRefresh = [];
    final client = MockClient((r) async {
      if (r.url.path == '/v1/auth/refresh') {
        final rt = (jsonDecode(r.body) as Map)['refresh_token'] as String;
        sentRefresh.add(rt);
        return onRefresh(rt);
      }
      return json({'ok': true});
    });
    store = SessionStore();
    // Erişim jetonu süresi dolmuş: ilk istek yenileme yapar.
    await store.save(accessToken: 'A0', refreshToken: 'R1', expiresInSeconds: 0, uid: 'u1');
    api = ApiClient(httpClient: client, store: store);
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  Map<String, Object> pair(String rt) =>
      {'access_token': 'A-$rt', 'token_type': 'Bearer', 'expires_in': 900, 'refresh_token': rt, 'refresh_expires_in': 99};

  test('öteki isolate jetonu döndürdüyse depodaki yeni jeton gönderilir', () async {
    await other.write(key: 'api_refresh_token', value: 'R2'); // arka plan servisi döndürdü
    onRefresh = (rt) => rt == 'R2' ? json(pair('R3')) : json({'error': 'refresh_reused'}, 401);
    await api.get('/x');
    expect(sentRefresh, ['R2']);
    expect(await other.read(key: 'api_refresh_token'), 'R3');
  });

  test('yarış (409 refresh_race): öteki isolate yazınca yeni jetonla bir kez daha denenir', () async {
    onRefresh = (rt) {
      if (rt == 'R1') {
        other.write(key: 'api_refresh_token', value: 'R2'); // tam bu sırada öteki isolate kaydetti
        return json({'error': 'refresh_race', 'message': 'x'}, 409);
      }
      return json(pair('R3'));
    };
    await api.get('/x');
    expect(sentRefresh, ['R1', 'R2']);
    expect(await store.refreshToken(), 'R3');
  });

  test('yarış sürüyorsa oturum kapanmaz', () async {
    onRefresh = (_) => json({'error': 'refresh_race', 'message': 'x'}, 409);
    var expired = false;
    final sub = api.sessionExpired.listen((_) => expired = true);
    await expectLater(api.get('/x'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    expect(expired, isFalse);
    expect(await other.read(key: 'api_refresh_token'), 'R1', reason: 'jeton silinmedi');
    await sub.cancel();
  });
}
