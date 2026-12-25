/// Veri arka ucunun seçimi (Firebase → PHP API + PostgreSQL geçişi, `docs/POSTGRES_GECIS.md` §7).
///
/// Derleme bayrakları (`--dart-define` ya da `--dart-define-from-file`):
/// - `BACKEND=firebase|api`: varsayılan `firebase`. `api` ise tüm özellikler API'yi kullanır.
/// - `BACKEND_API_FEATURES=auth,trips,…`: `BACKEND=firebase` iken yalnız bu özellikler API'ye
///   geçer (karışık mod, aşamalı geçiş). Adlar [BackendFeature] değerleridir.
/// - `API_BASE=https://alanadi/umre-api`: API kökü. Boşsa eski `AUTH_API` kullanılır. `/v1`
///   öneki istemci tarafından eklenir. `https://` ile başlamayan adres KAPALI sayılır.
///
/// API uygulaması henüz yazılmamış bir özellik için API istenirse Firebase uygulaması kullanılır
/// ve bir kez uyarı yazılır ([pick]).
library;

import 'package:flutter/foundation.dart';

import '../config/auth_api_config.dart';

/// Repository arayüzüne alınmış özellikler. Yeni bir özellik eklenince buraya da eklenir.
enum BackendFeature {
  auth,
  users,
  session,
  agencies,
  trips,
  hotels,
  rooms,
  events,
  currencies,
  notifications,
  prayerTimes,
  // P2: içerik
  content,
  cami,
  files,
  settings,
  paketler,
  // P3: esnaf ve finans
  shops,
  esnaf,
  coupons,
  finance,
  controlCenter,
  // P4: hatim, mesajlaşma, arkadaşlık
  hatim,
  mesajlar,
  arkadas,
  friendE2e,
  // P5: konum, SOS, takip, telsiz
  location,
  sos,
  tracking,
  telsiz,

  // P6: push cihaz kaydı (FCM yalnız taşıyıcı)
  push,
}

enum BackendKind { firebase, api }

class BackendConfig {
  BackendConfig._();

  static const _backendRaw = String.fromEnvironment('BACKEND', defaultValue: 'firebase');
  static const _featuresRaw = String.fromEnvironment('BACKEND_API_FEATURES', defaultValue: '');
  static const _apiBaseRaw = String.fromEnvironment('API_BASE', defaultValue: '');

  /// Testlerde bayrakları taklit etmek için (yalnız test).
  @visibleForTesting
  static BackendKind? debugKindOverride;
  @visibleForTesting
  static Set<BackendFeature>? debugFeaturesOverride;
  @visibleForTesting
  static String? debugApiBaseOverride;

  static BackendKind get kind {
    final o = debugKindOverride;
    if (o != null) return o;
    return _backendRaw.trim().toLowerCase() == 'api' ? BackendKind.api : BackendKind.firebase;
  }

  static bool get isApi => kind == BackendKind.api;

  /// `BACKEND_API_FEATURES` ile API'ye alınan özellikler (bilinmeyen adlar yok sayılır).
  static Set<BackendFeature> get apiFeatures {
    final o = debugFeaturesOverride;
    if (o != null) return o;
    final names = _featuresRaw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
    return {
      for (final f in BackendFeature.values)
        if (names.contains(f.name)) f,
    };
  }

  /// API kökü (sonunda `/` yok, `/v1` yok). Boşsa API kapalı.
  static String get apiBase {
    var base = (debugApiBaseOverride ?? (_apiBaseRaw.isNotEmpty ? _apiBaseRaw : authApiBaseUrl)).trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.endsWith('/v1')) base = base.substring(0, base.length - 3);
    return base;
  }

  static bool _warnedBase = false;

  /// Yalnız debug derlemede `http://` kabul edilen yerel adresler (yerel sunucu: `bin/yerel.ps1`;
  /// `10.0.2.2` = Android emülatöründen bilgisayar).
  static const localDebugHosts = {'127.0.0.1', 'localhost', '10.0.2.2'};

  /// Testlerde debug istisnasını kapatmak için (yalnız test).
  @visibleForTesting
  static bool? debugAllowLocalHttpOverride;

  static bool get _allowLocalHttp => debugAllowLocalHttpOverride ?? kDebugMode;

  /// API adresi geçerli mi: `https://` + ana makine. Debug derlemede [localDebugHosts] için
  /// `http://` da kabul edilir (sürüm derlemesinde asla).
  static bool get apiConfigured {
    final url = apiBase;
    if (url.isEmpty) return false;
    final u = Uri.tryParse(url);
    final host = u?.host ?? '';
    final scheme = u?.scheme.toLowerCase() ?? '';
    final ok =
        host.isNotEmpty &&
        (scheme == 'https' || (scheme == 'http' && _allowLocalHttp && localDebugHosts.contains(host)));
    if (!ok && !_warnedBase) {
      _warnedBase = true;
      debugPrint('API_BASE "https://" ile başlamıyor ya da geçersiz; API kapalı sayılıyor.');
    }
    return ok;
  }

  /// [feature] API'den mi okunacak? API adresi geçersizse her zaman false.
  static bool usesApi(BackendFeature feature) => apiConfigured && (isApi || apiFeatures.contains(feature));

  static final Set<BackendFeature> _warnedMissing = {};

  /// Özelliğin uygulamasını seçer. [api] henüz yazılmamışsa (null) Firebase döner.
  static T pick<T>(BackendFeature feature, {required T Function() firebase, T Function()? api}) {
    if (!usesApi(feature)) return firebase();
    if (api != null) return api();
    if (_warnedMissing.add(feature)) {
      debugPrint('BACKEND: "${feature.name}" için API uygulaması yok; Firebase kullanılıyor.');
    }
    return firebase();
  }
}
