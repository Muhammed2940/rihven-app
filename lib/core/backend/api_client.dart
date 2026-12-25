import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../common/services/auth_api_service.dart' show AuthApiException;
import 'backend_config.dart';
import 'session_store.dart';

/// API hatası. Sunucu biçimi: `{error: "<kod>", message: "<Türkçe>", retry_after?}` + HTTP kodu.
///
/// İstemci kodları: `network` (bağlantı/zaman aşımı), `not_configured` (API_BASE yok),
/// `bad_response` (JSON değil), `unauthenticated` (oturum yok ya da yenilenemedi).
class ApiException implements Exception {
  const ApiException(this.code, {this.serverMessage, this.statusCode, this.retryAfter, this.body});

  final String code;
  final String? serverMessage;
  final int? statusCode;
  final int? retryAfter;

  /// Hata yanıtının tamamı (ek alanlar için).
  final Map<String, dynamic>? body;

  bool get isNetwork => code == 'network';
  bool get isUnauthenticated => statusCode == 401 || code == 'unauthenticated';
  bool get isForbidden => statusCode == 403 || code == 'forbidden';
  bool get isNotFound => statusCode == 404 || code == 'not_found';

  /// Kullanıcıya gösterilecek metin (sunucu `message` öncelikli; yoksa koda göre çeviri).
  String get message =>
      AuthApiException(code, serverMessage: serverMessage, retryAfter: retryAfter, statusCode: statusCode).message;

  @override
  String toString() => 'ApiException($code, $statusCode)${serverMessage == null ? '' : ': $serverMessage'}';
}

/// PHP API (`/v1`) istemcisi: JSON, `Authorization: Bearer`, 401'de bir kez jeton yenileme.
///
/// Yenileme dönüşümlüdür (her yenilemede yeni yenileme jetonu). Aynı anda gelen 401'ler tek bir
/// `/auth/refresh` çağrısını bekler. Yenileme reddedilirse oturum silinir ve [sessionExpired]
/// yayılır; uygulama giriş ekranına döner.
class ApiClient {
  ApiClient({http.Client? httpClient, SessionStore? store, String Function()? baseUrl})
    : _http = httpClient ?? http.Client(),
      _store = store ?? SessionStore.instance,
      _baseUrl = baseUrl ?? (() => BackendConfig.apiBase);

  static final ApiClient instance = ApiClient();

  static const timeout = Duration(seconds: 20);

  final http.Client _http;
  final SessionStore _store;
  final String Function() _baseUrl;

  SessionStore get store => _store;

  final _expired = StreamController<void>.broadcast();

  /// Yenileme jetonu reddedildi (oturum düştü).
  Stream<void> get sessionExpired => _expired.stream;

  Future<void>? _refreshing;

  Uri uri(String path, [Map<String, Object?>? query]) {
    final p = path.startsWith('/') ? path : '/$path';
    final q = <String, String>{
      if (query != null)
        for (final e in query.entries)
          if (e.value != null && '${e.value}'.isNotEmpty) e.key: '${e.value}',
    };
    final u = Uri.parse('${_baseUrl()}/v1$p');
    return q.isEmpty ? u : u.replace(queryParameters: {...u.queryParameters, ...q});
  }

  // ---------------------------------------------------------------- kısayollar
  Future<dynamic> get(String path, {Map<String, Object?>? query, bool auth = true}) =>
      send('GET', path, query: query, auth: auth);

  Future<dynamic> post(String path, {Object? body, Map<String, Object?>? query, bool auth = true}) =>
      send('POST', path, body: body, query: query, auth: auth);

  Future<dynamic> put(String path, {Object? body, Map<String, Object?>? query, bool auth = true}) =>
      send('PUT', path, body: body, query: query, auth: auth);

  Future<dynamic> patch(String path, {Object? body, Map<String, Object?>? query, bool auth = true}) =>
      send('PATCH', path, body: body, query: query, auth: auth);

  Future<dynamic> delete(String path, {Object? body, Map<String, Object?>? query, bool auth = true}) =>
      send('DELETE', path, body: body, query: query, auth: auth);

  /// Yanıt nesne olmalı.
  Future<Map<String, dynamic>> getMap(String path, {Map<String, Object?>? query, bool auth = true}) async =>
      asMap(await get(path, query: query, auth: auth));

  /// Yanıt liste ya da `{items: [...]}` olmalı.
  Future<List<Map<String, dynamic>>> getList(String path, {Map<String, Object?>? query, bool auth = true}) async =>
      asList(await get(path, query: query, auth: auth));

  static Map<String, dynamic> asMap(Object? v) {
    if (v is Map) return Map<String, dynamic>.from(v);
    throw const ApiException('bad_response');
  }

  static List<Map<String, dynamic>> asList(Object? v) {
    final raw = v is Map ? (v['items'] ?? v['data']) : v;
    if (raw is! List) throw const ApiException('bad_response');
    return [
      for (final e in raw)
        if (e is Map) Map<String, dynamic>.from(e),
    ];
  }

  // ---------------------------------------------------------------- kimlik
  /// Girişsiz bir kimlik ucunu (`/auth/login`, `/auth/google`, `/auth/apple`, `/auth/merchant`)
  /// çağırır, dönen jetonları saklar ve yanıtı döndürür.
  Future<Map<String, dynamic>> authenticate(String path, Map<String, Object?> body) async {
    final j = asMap(await send('POST', path, body: body, auth: false));
    await _saveTokens(j);
    return j;
  }

  /// Oturumu sunucuda kapatır (hata yok sayılır) ve yerelde siler.
  Future<void> logout({bool all = false}) async {
    final rt = await _store.refreshToken();
    if (rt != null && rt.isNotEmpty && BackendConfig.apiConfigured) {
      try {
        // `all: true` Bearer ister (API_SOZLESME §2.4).
        await send('POST', '/auth/logout', body: {'refresh_token': rt, if (all) 'all': true}, auth: all);
      } catch (e) {
        debugPrint('API logout (yok sayıldı): $e');
      }
    }
    await _store.clear();
    clearEtagCache();
  }

  /// Saklanan yenileme jetonu var mı (açılışta oturum denetimi).
  Future<bool> hasSession() async => ((await _store.refreshToken()) ?? '').isNotEmpty;

  /// Erişim jetonunu yeniler. Aynı anda gelen çağrılar tek isteği bekler.
  Future<void> refresh() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<void> _doRefresh() async {
    var rt = await _store.latestRefreshToken();
    if (rt == null || rt.isEmpty) throw const ApiException('unauthenticated');
    try {
      Map<String, dynamic> j;
      try {
        j = asMap(await send('POST', '/auth/refresh', body: {'refresh_token': rt}, auth: false));
      } on ApiException catch (e) {
        // Öteki isolate (arka plan servisi) az önce döndürdü: saklanan yeni jetonla bir kez daha.
        if (e.code != 'refresh_race') rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final again = await _store.latestRefreshToken();
        if (again == null || again == rt) rethrow;
        rt = again;
        j = asMap(await send('POST', '/auth/refresh', body: {'refresh_token': rt}, auth: false));
      }
      await _saveTokens(j);
    } on ApiException catch (e) {
      // Yarış hâlâ sürüyorsa oturum korunur (sonraki istekte yeniden denenir).
      if (e.code == 'refresh_race') rethrow;
      // Ağ hatası, 429 ve 5xx'te oturum korunur; ret (`invalid_refresh`, `refresh_reused`, 400/403)
      // oturumu düşürür (API_SOZLESME §2.3).
      if (e.isNetwork || e.statusCode == 429 || (e.statusCode ?? 0) >= 500) rethrow;
      debugPrint('Jeton yenilenemedi (${e.code}); oturum kapatılıyor.');
      await _store.clear();
      clearEtagCache();
      _expired.add(null);
      throw const ApiException('unauthenticated', statusCode: 401);
    }
  }

  Future<void> _saveTokens(Map<String, dynamic> j) async {
    final access = (j['access_token'] ?? '').toString();
    final refresh = (j['refresh_token'] ?? '').toString();
    if (access.isEmpty || refresh.isEmpty) throw const ApiException('bad_response');
    final exp = j['expires_in'];
    // Giriş yanıtında kullanıcı `me.user` içinde (API_SOZLESME §2.1); refresh yanıtında yok.
    final me = j['me'];
    final user = me is Map ? me['user'] : j['user'];
    final uid = (user is Map ? (user['id'] ?? user['uid']) : null)?.toString();
    await _store.save(
      accessToken: access,
      refreshToken: refresh,
      expiresInSeconds: exp is num ? exp.toInt() : int.tryParse('${exp ?? ''}'),
      uid: (uid ?? '').isEmpty ? null : uid,
    );
  }

  // ---------------------------------------------------------------- çekirdek
  /// İsteği gönderir. 2xx: çözülmüş JSON (204/boş gövde → null). Diğerleri [ApiException].
  Future<dynamic> send(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool auth = true,
    Map<String, String>? headers,
  }) async => _decode(path, await _send(method, path, body: body, query: query, auth: auth, headers: headers));

  /// [send]'in yanıt nesnesini döndüren hâli (başlıklar gerekince). Yenileme mantığı aynı.
  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool auth = true,
    Map<String, String>? headers,
  }) async {
    if (!BackendConfig.apiConfigured) throw const ApiException('not_configured');
    if (auth && !_store.hasFreshAccessToken) await refresh();
    final used = _store.accessToken;
    var res = await _raw(method, path, body: body, query: query, auth: auth, headers: headers);
    if (auth && res.statusCode == 401 && _refreshable(res)) {
      // Başka bir istek bu arada jetonu yenilediyse yeniden yenileme yapılmaz (dönüşüm boşa gitmesin).
      if (_store.accessToken == used) await refresh();
      res = await _raw(method, path, body: body, query: query, auth: auth, headers: headers);
    }
    return res;
  }

  // ---------------------------------------------------------------- ETag önbelleği
  /// Bellekte tutulan en çok kayıt (en eski kullanılan düşer).
  static const etagCacheSize = 100;
  final Map<String, ({String etag, Object? body})> _etagCache = {};

  /// ETag'li GET (açık içerik uçları, API_SOZLESME "P2.1"): önceki yanıtın `ETag`'i
  /// `If-None-Match` ile gönderilir; sunucu `304` dönerse bellekteki gövde döner. Önbellek
  /// oturumdaki kullanıcıya göre ayrılır ve çıkışta silinir. Dönen nesne paylaşılır:
  /// çağıran DEĞİŞTİRMEMELİ (kopyalayarak eşlemeli).
  Future<dynamic> getCached(String path, {Map<String, Object?>? query, bool auth = true}) async {
    final key = '${auth ? (_store.uid ?? '') : ''}|${uri(path, query)}';
    final hit = _etagCache.remove(key);
    final res = await _send(
      'GET',
      path,
      query: query,
      auth: auth,
      headers: hit == null ? null : {'If-None-Match': hit.etag},
    );
    if (res.statusCode == 304 && hit != null) {
      _etagCache[key] = hit; // en yeni kullanılan sona
      return hit.body;
    }
    final body = _decode(path, res);
    final etag = res.headers['etag'];
    if (etag != null && etag.isNotEmpty) {
      _etagCache[key] = (etag: etag, body: body);
      while (_etagCache.length > etagCacheSize) {
        _etagCache.remove(_etagCache.keys.first);
      }
    }
    return body;
  }

  /// ETag önbelleğini boşaltır (çıkışta kendiliğinden çağrılır).
  void clearEtagCache() => _etagCache.clear();

  Future<http.Response> _raw(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    required bool auth,
    Map<String, String>? headers,
  }) async {
    final req = http.Request(method, uri(path, query));
    req.headers['Accept'] = 'application/json';
    if (headers != null) req.headers.addAll(headers);
    if (auth) {
      final t = _store.accessToken;
      if (t == null || t.isEmpty) throw const ApiException('unauthenticated', statusCode: 401);
      req.headers['Authorization'] = 'Bearer $t';
    }
    if (body != null) {
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.bodyBytes = utf8.encode(jsonEncode(body));
    }
    try {
      final streamed = await _http.send(req).timeout(timeout);
      return await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw const ApiException('network');
    } on SocketException {
      throw const ApiException('network');
    } on HandshakeException {
      throw const ApiException('network');
    } on http.ClientException {
      throw const ApiException('network');
    }
  }

  /// 401 kodu yenilemeyle düzelir mi (API_SOZLESME §1). `reauth_required`, `invalid_credentials`
  /// gibi kodlarda yenileme denenmez.
  static const _refreshCodes = {'token_expired', 'invalid_token', 'token_revoked', 'unauthorized', ''};

  static bool _refreshable(http.Response res) {
    try {
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      return _refreshCodes.contains(j is Map ? '${j['error'] ?? ''}' : '');
    } catch (_) {
      return true;
    }
  }

  static dynamic _decode(String path, http.Response res) {
    dynamic json;
    if (res.bodyBytes.isNotEmpty) {
      try {
        json = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        json = null;
      }
    }
    final ok = res.statusCode >= 200 && res.statusCode < 300;
    if (ok) {
      if (res.bodyBytes.isNotEmpty && json == null) throw ApiException('bad_response', statusCode: res.statusCode);
      return json;
    }
    final m = json is Map ? Map<String, dynamic>.from(json) : null;
    final code = (m?['error'] ?? '').toString();
    final retry = m?['retry_after'] ?? res.headers['retry-after'];
    debugPrint('API $path → ${res.statusCode} $code');
    throw ApiException(
      code.isNotEmpty ? code : codeForStatus(res.statusCode),
      serverMessage: m?['message']?.toString(),
      statusCode: res.statusCode,
      retryAfter: retry is num ? retry.toInt() : int.tryParse('${retry ?? ''}'),
      body: m,
    );
  }

  static String codeForStatus(int s) {
    if (s == 401) return 'unauthorized';
    if (s == 403) return 'forbidden';
    if (s == 404) return 'not_found';
    if (s == 409) return 'conflict';
    if (s == 429) return 'rate_limited';
    if (s == 400 || s == 413 || s == 422) return 'invalid_request';
    if (s == 502 || s == 503) return 'upstream_error';
    if (s >= 500) return 'server_error';
    return 'bad_response';
  }
}
