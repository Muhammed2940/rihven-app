import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/backend_config.dart';
import '../models/user_model.dart';

/// `GET /v1/me` yanıtı (`server/umre-api/API_SOZLESME.md` §3.1).
class ApiMe {
  const ApiMe({
    required this.user,
    required this.role,
    required this.amr,
    this.isRoot = false,
    this.agencyActive,
    this.tripManagerOf = const [],
    this.entitlement,
    this.raw = const {},
  });

  /// Kullanıcı. `userType` alanı sunucunun **etkin rolüdür** (`role`): Google/Apple oturumunda
  /// her zaman `misafir`, kök hesapta `super_admin`. Uygulamadaki tüm yetki denetimleri
  /// (`isAdmin`, `isRehber` …) böylece sunucuyla aynı rolü görür.
  final UserModel user;

  /// Sunucunun etkin rolü (= [user.userType]).
  final String role;

  /// `pin` | `password` | `google` | `apple`.
  final String amr;
  final bool isRoot;

  /// Acente durumu (`agency.is_active`); acentesizse null.
  final bool? agencyActive;

  /// Rehber/personel için atandığı sefer kimlikleri.
  final List<String> tripManagerOf;

  /// Bireysel paket hakkı (`{paket, status, paid_until, active}`) ya da null.
  final Map<String, dynamic>? entitlement;
  final Map<String, dynamic> raw;

  bool get isSocial => amr == 'google' || amr == 'apple';

  factory ApiMe.fromJson(Map<String, dynamic> j) {
    final u = j['user'];
    if (u is! Map) throw const ApiException('bad_response');
    final user = Map<String, dynamic>.from(u);
    final id = (user['id'] ?? '').toString();
    if (id.isEmpty) throw const ApiException('bad_response');
    final role = (j['role'] ?? user['user_type'] ?? UserType.misafir).toString();
    final agency = j['agency'];
    final ent = j['entitlement'];
    final trips = j['trip_manager_of'];
    return ApiMe(
      user: UserModel.fromMap(id, {...user, 'user_type': role}),
      role: role,
      amr: (j['amr'] ?? '').toString(),
      isRoot: j['is_root'] == true,
      agencyActive: agency is Map && agency['is_active'] is bool ? agency['is_active'] as bool : null,
      tripManagerOf: trips is List ? [for (final t in trips) '$t'] : const [],
      entitlement: ent is Map ? Map<String, dynamic>.from(ent) : null,
      raw: j,
    );
  }
}

/// Giriş/Google yanıtı: jeton çifti saklandıktan sonra kalanlar.
class ApiLoginResult {
  const ApiLoginResult({required this.me, this.mustChangeSecret = false, this.created = false});
  final ApiMe me;
  final bool mustChangeSecret;

  /// Google: yeni bireysel hesap açıldı mı.
  final bool created;
}

/// PHP API kimlik uçları (`/v1/auth/*`, `/v1/me`). Yalnız `BackendFeature.auth` API'deyken
/// kullanılır; Firebase kimlik akışı (`LoginProvider`'ın diğer dalları) değişmez.
///
/// Geçiş döneminde sunucu `firebase_token` (custom token) döndürürse Firebase'de kalan
/// özellikler için `signInWithCustomToken` da yapılır (köprü). Hata olursa giriş sürer.
class ApiAuthService {
  ApiAuthService._();

  /// Testlerde sahte istemci (yalnız test).
  @visibleForTesting
  static ApiClient? debugClient;

  static ApiClient get _api => debugClient ?? ApiClient.instance;

  /// Kimlik API'de mi?
  static bool get enabled => BackendConfig.usesApi(BackendFeature.auth);

  static const _deviceKey = 'api_device_id';

  /// Kurulum başına sabit rastgele cihaz kimliği (sözleşmedeki isteğe bağlı `device`).
  static Future<Map<String, String>> device() async {
    String? id;
    try {
      final prefs = await SharedPreferences.getInstance();
      id = prefs.getString(_deviceKey);
      if (id == null || id.isEmpty) {
        final r = Random.secure();
        id = base64Url.encode(List<int>.generate(18, (_) => r.nextInt(256))).replaceAll('=', '');
        await prefs.setString(_deviceKey, id);
      }
    } catch (e) {
      debugPrint('Cihaz kimliği: $e');
    }
    return {if (id != null && id.isNotEmpty) 'id': id, 'platform': _platform};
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

  /// Kullanıcı ID (ya da TC) + PIN/şifre.
  static Future<ApiLoginResult> login(String loginId, String secret) async {
    final j = await _api.authenticate('/auth/login', {
      'login_id': loginId.trim(),
      'secret': secret,
      'device': await device(),
    });
    return _result(j);
  }

  /// Esnaf: dükkan kodu + 6 haneli PIN (`POST /v1/auth/merchant`, `docs/gecis/ISTEKLER.md` U1).
  /// Yanıt [login] ile aynıdır; `me.user` esnaf hesabıdır.
  static Future<ApiLoginResult> merchant(String code, String pin) async {
    final j = await _api.authenticate('/auth/merchant', {
      'merchant_code': code.trim().toUpperCase(),
      'pin': pin.trim(),
      'device': await device(),
    });
    return _result(j);
  }

  /// Google kimlik jetonu. İlk girişte KVKK onayı yoksa sunucu `400 kvkk_required` döner
  /// ([ApiException.code]); ekran Kayıt Tamamla'yı açar ve [kvkkAccepted] ile tekrar çağrılır.
  static Future<ApiLoginResult> google(
    String idToken, {
    bool kvkkAccepted = false,
    String? kvkkVersion,
    String? userName,
  }) async {
    final j = await _api.authenticate('/auth/google', {
      'id_token': idToken,
      if (kvkkAccepted) 'kvkk_accepted': true,
      if (kvkkAccepted) 'kvkk_version': kvkkVersion ?? currentKvkkVersion,
      if ((userName ?? '').trim().isNotEmpty) 'user_name': userName!.trim(),
      'device': await device(),
    });
    return _result(j);
  }

  static Future<ApiLoginResult> _result(Map<String, dynamic> j) async {
    final me = j['me'] is Map ? ApiMe.fromJson(Map<String, dynamic>.from(j['me'] as Map)) : await fetchMe();
    final fb = (j['firebase_token'] ?? '').toString();
    if (shouldBridgeFirebase(fb)) await _bridgeFirebase(fb);
    return ApiLoginResult(me: me, mustChangeSecret: j['must_change_secret'] == true, created: j['created'] == true);
  }

  /// Firebase köprüsü yalnız karışık kipte (`BACKEND=firebase` + `BACKEND_API_FEATURES=auth,…`):
  /// tam API derlemesinde (`BACKEND=api`) sunucu `firebase_token` gönderse bile Firebase Auth'a
  /// giriş yapılmaz (hiçbir veri Firebase'e gitmez).
  @visibleForTesting
  static bool shouldBridgeFirebase(String customToken) => customToken.isNotEmpty && !BackendConfig.isApi;

  static Future<void> _bridgeFirebase(String customToken) async {
    try {
      await FirebaseAuth.instance.signInWithCustomToken(customToken).timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('Firebase köprüsü açılamadı (Firebase özellikleri çalışmayabilir): $e');
    }
  }

  static Future<ApiMe> fetchMe() async => ApiMe.fromJson(await _api.getMap('/me'));

  /// `PATCH /v1/me` (`location_consent`, `touch`, bireyselde `user_name`).
  static Future<ApiMe> updateMe(Map<String, Object?> fields) async =>
      ApiMe.fromJson(ApiClient.asMap(await _api.patch('/me', body: fields)));

  /// `POST /v1/auth/change-secret`. Sunucu bu cihaz dahil tüm oturumları kapatır; [loginId]
  /// verilirse bu cihaz yeni bilgiyle sessizce yeniden girer. Dönüş: true = oturum yenilendi;
  /// false = kullanıcı çıkış yapıp yeniden girmeli.
  static Future<bool> changeSecret(String oldSecret, String newSecret, {String? loginId}) async {
    await _api.post('/auth/change-secret', body: {'old_secret': oldSecret, 'new_secret': newSecret});
    final id = (loginId ?? '').trim();
    if (id.isEmpty) return false;
    try {
      await login(id, newSecret);
      return true;
    } catch (e) {
      debugPrint('changeSecret sonrası yeniden giriş yapılamadı: $e');
      return false;
    }
  }

  /// Saklı oturum var mı (açılış).
  static Future<bool> hasSession() => _api.hasSession();

  /// Oturumdaki uid (saklı; çevrimdışı açılışta önbellek eşlemesi için).
  static Future<String?> sessionUid() async {
    await _api.store.load();
    return _api.store.uid;
  }

  /// Sunucuda ve yerelde çıkış; Firebase köprüsü de kapanır. Hata fırlatmaz.
  static Future<void> logout() async {
    await _api.logout();
    if (BackendConfig.isApi) return; // tam API kipinde köprü hiç açılmaz
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }
}
