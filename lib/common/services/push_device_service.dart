import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/backend/api_client.dart';
import '../../core/backend/backend_config.dart';
import '../../core/providers/locale_provider.dart';
import '../../features/auth/data/user_repository.dart';

/// Cihazın push jetonunu kaydeder (P6). Firebase kipinde `users/{uid}.fcm_token` + FCM konuları
/// (eski yol); API kipinde `POST /v1/push/devices` ve hedeflemeyi sunucu yapar, konuya abone olunmaz.
abstract class PushDeviceService {
  static PushDeviceService instance = BackendConfig.pick<PushDeviceService>(
    BackendFeature.push,
    firebase: FirebasePushDeviceService.new,
    api: ApiPushDeviceService.new,
  );

  /// Uygulama FCM konularına abone olmalı mı (eski yol).
  bool get usesTopics;

  Future<void> register(String uid, String token);

  /// Çıkış: bu cihaza bildirim gelmesin.
  Future<void> unregister(String uid);
}

class FirebasePushDeviceService implements PushDeviceService {
  @override
  bool get usesTopics => true;

  @override
  Future<void> register(String uid, String token) => UserRepository.instance.updateUserFcmToken(uid, token);

  @override
  Future<void> unregister(String uid) => UserRepository.instance.logoutUserFcmToken(uid);
}

class ApiPushDeviceService implements PushDeviceService {
  ApiPushDeviceService({ApiClient? client, Stream<String>? tokenRefresh, String? platform})
    : _client = client,
      _refresh = tokenRefresh,
      _platform = platform;

  final ApiClient? _client;
  final Stream<String>? _refresh;
  final String? _platform;

  ApiClient get _c => _client ?? ApiClient.instance;

  static const deviceIdKey = 'push_device_id';
  static const _timeout = Duration(seconds: 10);
  StreamSubscription<String>? _refreshSub;

  @override
  bool get usesTopics => false;

  String get _plat => _platform ?? (!kIsWeb && Platform.isIOS ? 'ios' : 'android');

  Future<void> _send(String token) async {
    final j = ApiClient.asMap(
      await _c.post(
        '/push/devices',
        body: {
          'provider': 'fcm',
          'platform': _plat,
          'token': token,
          'locale': _locale(),
        },
      ).timeout(_timeout),
    );
    final id = ApiClient.asMap(j['device'])['id']?.toString();
    if (id != null && id.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(deviceIdKey, id);
    }
  }

  static String? _locale() {
    try {
      final l = l10n.localeName;
      return l.isEmpty ? null : (l.length > 10 ? l.substring(0, 10) : l);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> register(String uid, String token) async {
    await _send(token);
    // FCM jetonu yenilenirse sunucudaki kayıt da yenilensin.
    await _refreshSub?.cancel();
    _refreshSub = (_refresh ?? FirebaseMessaging.instance.onTokenRefresh).listen((t) {
      _send(t).catchError((Object e) => debugPrint('Push jetonu yenilenemedi: $e'));
    });
  }

  @override
  Future<void> unregister(String uid) async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(deviceIdKey);
    if (id == null) return;
    try {
      await _c.delete('/push/devices/$id').timeout(_timeout);
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    await prefs.remove(deviceIdKey);
  }
}
