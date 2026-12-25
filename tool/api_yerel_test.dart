// Yerel PHP API'ye (server/umre-api, `bin/yerel.ps1 api`) karşı kimlik akışı duman testi.
//
// flutter test içinde ÇALIŞMAZ; isteğe bağlıdır:
//   set UMRE_LOGIN_ID=<Kullanıcı ID>   (PowerShell: $env:UMRE_LOGIN_ID='...')
//   set UMRE_SECRET=<PIN/şifre>
//   dart run tool/api_yerel_test.dart [http://127.0.0.1:8080]
//
// Demo hesap bilgileri koda/rapora YAZILMAZ; ortam değişkeniyle verilir.
// Akış: health → login → /me → /me/bootstrap → refresh (dönüşüm) → eski jetonla refresh
// (refresh_reused, aile iptali) → yeni jeton da geçersiz → yeniden login → logout.
// Yalnız `package:http` kullanır (Flutter'sız çalışsın diye uygulama istemcisini içe aktarmaz).
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

late final String base;
var _fails = 0;

void check(bool ok, String what) {
  stdout.writeln('${ok ? 'TAMAM' : 'HATA '}  $what');
  if (!ok) _fails++;
}

Future<(int, Map<String, dynamic>)> call(String method, String path, {Object? body, String? bearer}) async {
  final req = http.Request(method, Uri.parse('$base/v1$path'))..headers['Accept'] = 'application/json';
  if (bearer != null) req.headers['Authorization'] = 'Bearer $bearer';
  if (body != null) {
    req.headers['Content-Type'] = 'application/json; charset=utf-8';
    req.body = jsonEncode(body);
  }
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 20)));
  Map<String, dynamic> j = {};
  try {
    final d = jsonDecode(utf8.decode(res.bodyBytes));
    if (d is Map) j = Map<String, dynamic>.from(d);
  } catch (_) {}
  return (res.statusCode, j);
}

Future<void> main(List<String> args) async {
  base = (args.isNotEmpty ? args.first : (Platform.environment['UMRE_API'] ?? 'http://127.0.0.1:8080'))
      .replaceAll(RegExp(r'/+$'), '')
      .replaceAll(RegExp(r'/v1$'), '');
  final loginId = Platform.environment['UMRE_LOGIN_ID'] ?? '';
  final secret = Platform.environment['UMRE_SECRET'] ?? '';
  if (loginId.isEmpty || secret.isEmpty) {
    stderr.writeln('UMRE_LOGIN_ID ve UMRE_SECRET ortam değişkenlerini verin.');
    exit(2);
  }
  final device = {'id': 'yerel-test-${DateTime.now().millisecondsSinceEpoch}', 'platform': 'diger'};

  final (hs, hj) = await call('GET', '/health');
  check(hs == 200 && hj['ok'] == true, 'health ($hs, db=${hj['db']})');

  final (bs, bj) = await call('POST', '/auth/login', body: {'login_id': loginId, 'secret': 'yanlis-$secret'});
  check(bs == 401 && bj['error'] == 'invalid_credentials', 'yanlış gizli bilgi → 401 invalid_credentials ($bs)');

  var (ls, lj) = await call('POST', '/auth/login', body: {'login_id': loginId, 'secret': secret, 'device': device});
  check(ls == 200, 'login ($ls ${lj['error'] ?? ''})');
  if (ls != 200) exit(1);
  final access = '${lj['access_token']}';
  final refresh1 = '${lj['refresh_token']}';
  final me = lj['me'] as Map? ?? {};
  final user = me['user'] as Map? ?? {};
  check(access.isNotEmpty && refresh1.isNotEmpty && lj['expires_in'] is num, 'jeton çifti');
  check('${user['id'] ?? ''}'.isNotEmpty && '${me['role'] ?? ''}'.isNotEmpty, 'login.me (uid, role=${me['role']})');

  final (ms, mj) = await call('GET', '/me', bearer: access);
  check(ms == 200 && (mj['user'] as Map?)?['id'] == user['id'], 'GET /me ($ms)');

  final (us, uj) = await call('GET', '/me');
  check(us == 401 && uj['error'] == 'unauthorized', 'Bearer yok → 401 unauthorized ($us ${uj['error']})');

  final (bts, btj) = await call('GET', '/me/bootstrap', bearer: access);
  check(
    bts == 200 &&
        btj['mekke'] is Map &&
        btj['medine'] is Map &&
        btj['currencies'] is List &&
        btj['notifications'] is List &&
        btj.containsKey('prayer_times'),
    'GET /me/bootstrap ($bts; mekke.trip=${(btj['mekke'] as Map?)?['trip'] != null}, '
    'döviz=${(btj['currencies'] as List?)?.length}, duyuru=${(btj['notifications'] as List?)?.length})',
  );

  final (rs, rj) = await call('POST', '/auth/refresh', body: {'refresh_token': refresh1});
  final refresh2 = '${rj['refresh_token'] ?? ''}';
  check(rs == 200 && refresh2.isNotEmpty && refresh2 != refresh1, 'refresh dönüşümü ($rs)');
  final (m2s, _) = await call('GET', '/me', bearer: '${rj['access_token']}');
  check(m2s == 200, 'yeni erişim jetonu çalışır ($m2s)');

  final (rus, ruj) = await call('POST', '/auth/refresh', body: {'refresh_token': refresh1});
  check(rus == 401 && ruj['error'] == 'refresh_reused', 'eski yenileme jetonu → refresh_reused ($rus ${ruj['error']})');
  final (r3s, r3j) = await call('POST', '/auth/refresh', body: {'refresh_token': refresh2});
  check(r3s == 401, 'aile iptal: yeni yenileme jetonu da geçersiz ($r3s ${r3j['error']})');

  (ls, lj) = await call('POST', '/auth/login', body: {'login_id': loginId, 'secret': secret, 'device': device});
  check(ls == 200, 'yeniden login ($ls)');
  final (os, oj) = await call('POST', '/auth/logout', body: {'refresh_token': '${lj['refresh_token']}'});
  check(os == 200 && oj['ok'] == true, 'logout ($os)');
  final (r4s, r4j) = await call('POST', '/auth/refresh', body: {'refresh_token': '${lj['refresh_token']}'});
  check(r4s == 401, 'çıkıştan sonra refresh reddedilir ($r4s ${r4j['error']})');

  stdout.writeln(_fails == 0 ? '\nHepsi geçti.' : '\n$_fails denetim başarısız.');
  exit(_fails == 0 ? 0 : 1);
}
