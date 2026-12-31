import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../../core/backend/api_client.dart';
import '../../core/backend/backend_config.dart';
import '../../core/providers/locale_provider.dart';
import '../../core/utils/auth_utils.dart';
import '../../features/auth/models/user_model.dart';
import '../../firebase_options.dart';
import 'auth_api_service.dart';
import 'staff_public_service.dart';

/// Bu TC ile kayıtlı (ve hâlâ `users` belgesi olan) bir hesap var.
class AccountExistsException implements Exception {
  const AccountExistsException();
  @override
  String toString() => l10n.coreAccountExists;
}

/// Yöneticinin istemciden kullanıcı hesabı açması (Cloud Functions olmadan).
///
/// Ana uygulamada `createUserWithEmailAndPassword` çağrılırsa oturum yeni
/// kullanıcıya geçer. Bu yüzden ikincil bir FirebaseApp ('secondary') kullanılır;
/// hesap orada açılır, uid alınır ve ikincil oturum hemen kapatılır.
class AuthAccountService {
  AuthAccountService._();

  static const _secondaryName = 'secondary';

  static Future<FirebaseApp> _secondaryApp() async {
    try {
      return Firebase.app(_secondaryName);
    } on FirebaseException {
      return Firebase.initializeApp(name: _secondaryName, options: DefaultFirebaseOptions.currentPlatform);
    }
  }

  static const _maxLoginIdAttempts = 8;

  /// Kullanıcı yönetimi PHP API'de mi (`BACKEND=api` ya da `BACKEND_API_FEATURES` içinde `users`).
  /// Öyleyse hesap ve rol tek kaynakta (`users`, sunucu) tutulur: ikincil FirebaseApp, `login_ids`
  /// ve RTDB `roles` KULLANILMAZ.
  static bool get usesApi => BackendConfig.usesApi(BackendFeature.users);

  /// API modu: `POST /v1/admin/accounts` (API_SOZLESME §7.1). Kayıt sunucuda TAM oluşur; [profile]
  /// (`user_name`, `user_tel`, `user_tc`, `cinsiyet`, `dogum_tarihi`, `rehber_uid`) aynı çağrıda yazılır.
  /// Bilgiler yalnız bu dönüşte bilinir; çağıran bir kez gösterir.
  static Future<IssuedCredentials> createApiAccount({
    required String userType,
    String? agencyId,
    Map<String, Object?> profile = const {},
  }) async {
    const allowed = {'user_name', 'user_tel', 'user_tc', 'cinsiyet', 'dogum_tarihi', 'rehber_uid'};
    final res = ApiClient.asMap(await ApiClient.instance.post('/admin/accounts', body: {
      'user_type': userType,
      if ((agencyId ?? '').isNotEmpty) 'agency_id': agencyId,
      for (final e in profile.entries)
        if (allowed.contains(e.key) && e.value != null && '${e.value}'.trim().isNotEmpty) e.key: e.value,
    }));
    final c = IssuedCredentials.fromJson(res, userType: userType);
    if (c.uid.isEmpty || c.loginId.isEmpty || c.secret.isEmpty) throw const AuthApiException('bad_response');
    return c;
  }

  /// API modu: `POST /v1/admin/reset-secret`; kişinin tüm oturumları kapanır.
  static Future<IssuedCredentials> resetApiSecret(String uid) async {
    final res = ApiClient.asMap(await ApiClient.instance.post('/admin/reset-secret', body: {'uid': uid}));
    final c = IssuedCredentials.fromJson(res);
    if (c.uid.isEmpty || c.loginId.isEmpty || c.secret.isEmpty) throw const AuthApiException('bad_response');
    return c;
  }

  /// Firebase kimlik modu (AUTH_API boş): Kullanıcı ID + rastgele şifre ile hesap açar.
  ///
  /// 1) Tekil 7 haneli ID üretilir; `login_ids/{id}` doluysa ya da `id<ID>@umrerehberim.app`
  ///    e-postası Auth'ta varsa yeni ID denenir.
  /// 2) Hesap ikincil FirebaseApp'te açılır (ana oturum bozulmaz).
  /// 3) `login_ids/{id}` = {uid} yazılır (users belgesindeki login_id kuralı bunu ister).
  ///    Yazılamazsa Auth hesabı silinir (yarım hesap kalmaz).
  /// Şifre misafirde 8, personelde 10 karakter (harf+rakam). `users/{uid}` belgesini çağıran yazar.
  /// Bilgiler yalnız bu dönüşte bilinir; çağıran bir kez gösterir.
  /// TODO PHP kurulunca kaldır: hesabı sunucu açar (AuthApiService.createAccount).
  ///
  /// API modunda ([usesApi]) hesabı sunucu açar ([createApiAccount]; acente [agencyId] verilmeli).
  static Future<IssuedCredentials> createIdAccount({required String userType, String? agencyId}) async {
    if (usesApi) return createApiAccount(userType: userType, agencyId: agencyId);
    final app = await _secondaryApp();
    final auth = FirebaseAuth.instanceFor(app: app);
    final password = generatePassword(length: userType == UserType.misafir ? 8 : 10);
    try {
      for (var i = 0; i < _maxLoginIdAttempts; i++) {
        final loginId = generateLoginId();
        final ref = FirebaseFirestore.instance.collection('login_ids').doc(loginId);
        final taken = await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 15));
        if (taken.exists) continue;

        final UserCredential cred;
        try {
          cred = await auth.createUserWithEmailAndPassword(email: loginIdToEmail(loginId), password: password);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'email-already-in-use') continue;
          rethrow;
        }
        final user = cred.user!;
        try {
          await ref.set({'uid': user.uid}).timeout(const Duration(seconds: 20));
        } catch (e) {
          debugPrint('login_ids/$loginId yazılamadı, Auth hesabı siliniyor: $e');
          try {
            await user.delete();
          } catch (_) {}
          rethrow;
        }
        return IssuedCredentials(uid: user.uid, loginId: loginId, secret: password, userType: userType);
      }
      throw const AuthApiException('fb_id_unavailable');
    } finally {
      try {
        await auth.signOut();
      } catch (_) {}
    }
  }

  /// Verilen e-posta/şifre ile Auth hesabı açar ve uid'sini döner
  /// (esnaf hesabı: `esnaf_<kod>@umrerehberim.app` + `esnaf-<pin>`).
  ///
  /// E-posta zaten kayıtlıysa [createAccount] ile aynı desen: aynı şifreyle
  /// giriş yapılabiliyor ve o uid'in `users` belgesi yoksa uid yeniden kullanılır;
  /// aksi halde (belge var ya da şifre farklı) [AccountExistsException].
  ///
  /// API modunda yok: esnaf hesabı dükkanla birlikte sunucuda açılır (P3).
  static Future<String> createAccountWithCredentials(String email, String password) async {
    if (usesApi) throw const AuthApiException('not_configured');
    final app = await _secondaryApp();
    final auth = FirebaseAuth.instanceFor(app: app);
    try {
      final cred = await auth.createUserWithEmailAndPassword(email: email, password: password);
      return cred.user!.uid;
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') rethrow;
      try {
        final cred = await auth.signInWithEmailAndPassword(email: email, password: password);
        final uid = cred.user?.uid;
        if (uid != null) {
          // Kendi belgesini okuma kuralı belge olmasa da izin verir.
          final doc = await FirebaseFirestore.instanceFor(app: app)
              .collection('users')
              .doc(uid)
              .get(const GetOptions(source: Source.server));
          if (!doc.exists) return uid;
        }
      } catch (err) {
        debugPrint('Mevcut hesap kontrolü: $err');
      }
      throw const AccountExistsException();
    } finally {
      try {
        await auth.signOut();
      } catch (_) {}
    }
  }

  // ------------------------------------------------------------ RTDB roles
  // RTDB kuralları Firestore'u okuyamaz; konum yetkileri için roles/{uid} = {role, agencyId}.

  static DatabaseReference _roleRef(String uid) => FirebaseDatabase.instance.ref('roles/$uid');

  static const _roleAttempts = 3;

  /// Geçici hatalarda yeniden dener; son denemenin hatası çağırana gider.
  static Future<void> _retry(Future<void> Function() write) async {
    for (var i = 1; ; i++) {
      try {
        return await write().timeout(const Duration(seconds: 8));
      } catch (e) {
        debugPrint('RTDB roles yazımı ($i/$_roleAttempts): $e');
        if (i >= _roleAttempts) rethrow;
        await Future<void>.delayed(Duration(seconds: i));
      }
    }
  }

  /// roles/{uid} yazar ve personelin açık kartını ([StaffPublicService]) eşitler.
  /// Rol yazılamazsa HATA FIRLATIR: rol olmadan konum yetkileri çalışmaz.
  /// API modunda işlem yok (rol tek kaynak: sunucudaki `users`).
  static Future<void> setRole(String uid, {required String role, String? agencyId}) async {
    if (usesApi) return;
    await _retry(() => _roleRef(uid).set({'role': role, if (agencyId != null && agencyId.isNotEmpty) 'agencyId': agencyId}));
    await StaffPublicService.sync(uid);
  }

  /// roles/{uid} ve açık kartı siler. Silinemezse HATA FIRLATIR.
  static Future<void> removeRole(String uid) async {
    if (usesApi) return;
    await StaffPublicService.remove(uid);
    await _retry(() => _roleRef(uid).remove());
  }
}
