import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// API oturum jetonları (`docs/POSTGRES_GECIS.md` §3.3).
///
/// - Erişim jetonu (JWT, ~15 dk) yalnız bellekte tutulur.
/// - Yenileme jetonu (opak, 60 gün, dönüşümlü) `flutter_secure_storage` içinde saklanır.
///
/// Firebase modunda kullanılmaz; boş kalır.
class SessionStore {
  SessionStore({FlutterSecureStorage? storage}) : _storage = storage ?? _defaultStorage;

  static final SessionStore instance = SessionStore();

  static const _defaultStorage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const _kRefresh = 'api_refresh_token';
  static const _kUid = 'api_session_uid';

  final FlutterSecureStorage _storage;

  String? _accessToken;
  DateTime? _accessExpiresAt;
  String? _refreshToken;
  String? _uid;
  bool _loaded = false;

  final _changes = StreamController<String?>.broadcast();

  /// Oturum açıldığında uid, kapandığında null yayar.
  Stream<String?> get changes => _changes.stream;

  String? get accessToken => _accessToken;
  String? get uid => _uid;

  /// Erişim jetonu var ve süresinin dolmasına en az 30 sn var mı.
  bool get hasFreshAccessToken {
    final t = _accessToken, e = _accessExpiresAt;
    if (t == null || t.isEmpty) return false;
    return e == null || DateTime.now().isBefore(e.subtract(const Duration(seconds: 30)));
  }

  /// Saklanan yenileme jetonunu belleğe alır (açılışta bir kez).
  Future<void> load() async {
    if (_loaded) return;
    try {
      _refreshToken = await _storage.read(key: _kRefresh);
      _uid = await _storage.read(key: _kUid);
    } catch (e) {
      debugPrint('SessionStore.load: $e');
    }
    _loaded = true;
  }

  Future<String?> refreshToken() async {
    await load();
    return _refreshToken;
  }

  /// Yenilemeden hemen önce: jetonu depodan YENİDEN okur. Arka plan konum servisi ayrı bir
  /// isolate'te kendi kopyasıyla çalışır; öteki isolate jetonu döndürdüyse yenisi buradan gelir
  /// (eskisini göndermek sunucuda "yeniden kullanım" sayılırdı).
  Future<String?> latestRefreshToken() async {
    await load();
    try {
      final stored = await _storage.read(key: _kRefresh);
      if (stored != null && stored.isNotEmpty && stored != _refreshToken) {
        _refreshToken = stored;
        _accessToken = null; // öteki isolate'in jetonu; erişim jetonu da yenilenecek
        _accessExpiresAt = null;
      }
    } catch (e) {
      debugPrint('SessionStore.latestRefreshToken: $e');
    }
    return _refreshToken;
  }

  /// Giriş ya da yenileme yanıtını kaydeder.
  Future<void> save({
    required String accessToken,
    required String refreshToken,
    int? expiresInSeconds,
    String? uid,
  }) async {
    _accessToken = accessToken;
    _accessExpiresAt = expiresInSeconds == null ? null : DateTime.now().add(Duration(seconds: expiresInSeconds));
    _refreshToken = refreshToken;
    final changedUid = uid != null && uid != _uid;
    if (uid != null) _uid = uid;
    _loaded = true;
    try {
      await _storage.write(key: _kRefresh, value: refreshToken);
      if (uid != null) await _storage.write(key: _kUid, value: uid);
    } catch (e) {
      debugPrint('SessionStore.save: $e');
    }
    if (changedUid) _changes.add(_uid);
  }

  /// Oturumu siler (çıkış ya da yenileme reddi).
  Future<void> clear() async {
    final had = _uid != null || _refreshToken != null;
    _accessToken = null;
    _accessExpiresAt = null;
    _refreshToken = null;
    _uid = null;
    _loaded = true;
    try {
      await _storage.delete(key: _kRefresh);
      await _storage.delete(key: _kUid);
    } catch (e) {
      debugPrint('SessionStore.clear: $e');
    }
    if (had) _changes.add(null);
  }
}
