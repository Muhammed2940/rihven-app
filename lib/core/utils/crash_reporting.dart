import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../backend/api_client.dart';
import '../backend/backend_config.dart';
import '../../features/auth/data/api_auth_service.dart';

/// Çökme/hata kaydı, tek yerden (main.dart buradan kurar).
///
/// - Firebase kipi (eski derleme): Crashlytics, yalnız sürüm derlemesinde (önceki davranış).
/// - API kipi (`BACKEND=api`): Crashlytics KAPALI (`setCrashlyticsCollectionEnabled(false)`; yerel
///   ayar, Google'a veri gitmez). Hatalar [ClientErrorReporter] ile kendi sunucumuza gider
///   (`POST /v1/client-errors`, `docs/gecis/ISTEKLER.md` U3). Kişisel veri gönderilmez.
class CrashReporting {
  CrashReporting._();

  /// Crashlytics bu kipte kullanılıyor mu.
  static bool get usesCrashlytics => !BackendConfig.isApi;

  /// Firebase başlatıldıktan sonra çağrılır.
  static Future<void> init() async {
    if (!usesCrashlytics) {
      // Native toplama da kapansın (ayar cihazda kalıcıdır). Hata açılışı durdurmaz.
      try {
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
      } catch (e) {
        debugPrint('Crashlytics kapatılamadı: $e');
      }
      if (kDebugMode) return;
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        ClientErrorReporter.instance.record(details.exception, details.stack, fatal: false);
        previous?.call(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        ClientErrorReporter.instance.record(error, stack, fatal: true);
        return true;
      };
      return;
    }
    if (kDebugMode) return;
    // Manifest'te toplama varsayılan kapalı (API kipinde ilk açılışta bile veri gitmesin);
    // Firebase kipinde burada açılır.
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    } catch (e) {
      debugPrint('Crashlytics açılamadı: $e');
    }
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }

  /// Açılış hatası (Firebase başlamamış olabilir).
  static void recordStartupError(Object error, StackTrace stack) {
    if (kDebugMode) return;
    if (!usesCrashlytics) {
      ClientErrorReporter.instance.record(error, stack, fatal: true, reason: 'acilis');
      return;
    }
    if (Firebase.apps.isEmpty) return;
    unawaited(FirebaseCrashlytics.instance.recordError(error, stack, reason: 'acilis'));
  }
}

/// Hataları küçük partiler halinde sunucuya yollar. Oturum başına en çok [maxPerSession] kayıt,
/// aynı hata bir kez; uç yoksa (404/405) oturum boyunca bir daha denenmez. Hata fırlatmaz.
class ClientErrorReporter {
  ClientErrorReporter({ApiClient? client, Duration debounce = const Duration(seconds: 3)})
    : _client = client,
      _debounce = debounce;

  static final ClientErrorReporter instance = ClientErrorReporter();

  static const maxPerSession = 20;
  static const maxBatch = 10;

  final ApiClient? _client;
  final Duration _debounce;
  final List<Map<String, Object?>> _queue = [];
  final Set<String> _seen = {};
  Timer? _timer;
  bool _disabled = false;
  bool _sending = false;
  int _count = 0;

  ApiClient get _api => _client ?? ApiClient.instance;

  @visibleForTesting
  List<Map<String, Object?>> get pending => List.unmodifiable(_queue);

  static String _cut(String s, int n) => s.length <= n ? s : s.substring(0, n);

  void record(Object error, StackTrace? stack, {bool fatal = false, String? reason}) {
    if (_disabled || _count >= maxPerSession) return;
    final text = _cut(error.toString(), 1000);
    final st = _cut((stack ?? StackTrace.empty).toString(), 8000);
    final key = '$text|${st.length > 300 ? st.substring(0, 300) : st}';
    if (!_seen.add(key)) return;
    _count++;
    _queue.add({
      'at': DateTime.now().toUtc().toIso8601String(),
      'fatal': fatal,
      if (reason != null) 'reason': _cut(reason, 100),
      'error': text,
      'stack': st,
      'platform': _platform,
      if (!kIsWeb) 'os': _cut(Platform.operatingSystemVersion, 100),
    });
    _timer ??= Timer(_debounce, () {
      _timer = null;
      unawaited(flush());
    });
  }

  static String get _platform {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return 'diger';
    }
  }

  Future<void> flush() async {
    if (_sending || _disabled || _queue.isEmpty) return;
    _sending = true;
    try {
      while (_queue.isNotEmpty && !_disabled) {
        final batch = _queue.take(maxBatch).toList();
        final id = (await ApiAuthService.device())['id'];
        await _api.post('/client-errors', auth: false, body: {
          'items': [
            for (final m in batch) {...m, 'device_id': ?id},
          ],
        });
        _queue.removeRange(0, batch.length);
      }
    } on ApiException catch (e) {
      if (e.isNotFound || e.statusCode == 405 || e.code == 'not_configured') {
        _disabled = true;
        _queue.clear();
      }
      debugPrint('İstemci hata kaydı gönderilemedi: ${e.code}');
    } catch (e) {
      debugPrint('İstemci hata kaydı gönderilemedi: $e');
    } finally {
      _sending = false;
    }
  }
}
