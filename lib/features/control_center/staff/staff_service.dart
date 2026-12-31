import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../common/services/auth_account_service.dart';
import '../../../common/services/auth_api_service.dart';
import '../../../core/backend/api_client.dart';
import '../../../core/config/auth_api_config.dart';
import '../../auth/models/user_model.dart';
import '../shared/audit_log.dart';
import '../../auth/data/user_repository.dart';

/// Platform personeli (süper admin, destek, muhasebe) işlemleri.
/// Personel hesabı Kullanıcı ID + şifre ile açılır (PHP servisi ya da Firebase kimlik modu),
/// `agency_id` boştur ve RTDB `roles/{uid}` kaydı yazılır.
///
/// API modunda ([AuthAccountService.usesApi]) kayıtlar PostgreSQL'de: liste `GET /v1/admin/staff`,
/// hesap profille TEK çağrıda `POST /v1/admin/accounts`, rol `PATCH /v1/admin/staff/{uid}`, silme
/// `UserRepository.deleteUser`. Denetim kaydını sunucu yazar (istemci ayrıca yazmaz).
class StaffService {
  StaffService._();

  /// Testte sahte istemci için.
  static ApiClient? debugClient;
  static ApiClient get _api => debugClient ?? ApiClient.instance;

  static const staffTypes = [UserType.superAdmin, UserType.destek, UserType.muhasebe];

  /// Süper admin bu iki rolü açıp değiştirebilir.
  static const editableTypes = [UserType.destek, UserType.muhasebe];

  /// Son [create] çağrısında hesap açıldı ama RTDB rolü yazılamadı.
  static bool roleWriteFailed = false;

  /// [AuthAccountService.setRole] hata fırlatır; kişi kaydı yine geçerlidir (giriş bilgisi
  /// kaybolmasın), çağıran uyarı gösterir.
  static Future<bool> _writeRole(String uid, String role) async {
    try {
      await AuthAccountService.setRole(uid, role: role, agencyId: '');
      return true;
    } catch (e) {
      debugPrint('roles/$uid yazılamadı: $e');
      return false;
    }
  }

  static CollectionReference<Map<String, dynamic>> get _users => FirebaseFirestore.instance.collection('users');

  static Future<List<UserModel>> load() async {
    final List<UserModel> list;
    if (AuthAccountService.usesApi) {
      list = (await _api.getList('/admin/staff')).map(UserModel.fromJson).toList();
    } else {
      final s = await _users.where('user_type', whereIn: staffTypes).get();
      list = s.docs.map(UserModel.fromFirestore).toList();
    }
    list.sort((a, b) {
      final r = staffTypes.indexOf(a.userType).compareTo(staffTypes.indexOf(b.userType));
      return r != 0 ? r : a.userName.toLowerCase().compareTo(b.userName.toLowerCase());
    });
    return list;
  }

  /// Hesap açar; TC kayıtlıysa [AccountExistsException].
  /// AUTH_API açıkken hesabı servis açar; kapalıyken Firebase kimlik modu (`id<loginId>@` hesabı +
  /// login_ids kaydı). Bir kez dönen giriş bilgisi her iki modda da verilir.
  static Future<({UserModel user, IssuedCredentials? credentials})> create({
    required UserModel actor,
    required String name,
    required String tc,
    required String phone,
    required String role,
    IssuedCredentials? reuse,
  }) async {
    assert(editableTypes.contains(role));
    roleWriteFailed = false;
    final existing = await UserRepository.instance.getUserByTc(tc);
    if (existing != null) throw const AccountExistsException();
    if (AuthAccountService.usesApi) return _createApi(name: name, tc: tc, phone: phone, role: role);
    // [reuse]: önceki denemede hesap açılıp belge yazılamadıysa aynı hesap kullanılır.
    final base = reuse != null && reuse.userType == role
        ? reuse
        : authApiEnabled && !AuthAccountService.usesApi
            ? await AuthApiService.createAccount(userType: role, agencyId: '')
            : await AuthAccountService.createIdAccount(userType: role);
    final issued = base.withUser(name, role);
    final uid = issued.uid;
    final user = UserModel(
      id: uid,
      userName: name,
      userType: role,
      userTel: phone,
      userTc: tc,
      agencyId: '',
      loginId: issued.loginId,
    );
    try {
      await _users.doc(uid).set(user.toFirestore(isNew: true));
    } catch (e) {
      throw AccountDocWriteException(issued, e);
    }
    roleWriteFailed = !await _writeRole(uid, role);
    await AuditLog.write(
      action: AuditAction.userCreate,
      actor: actor,
      targetType: 'user',
      targetId: uid,
      targetName: name,
      details: {'user_type': role, 'staff': true},
    );
    return (
      user: UserModel.fromMap(uid, {...user.toJson(), 'created_at': DateTime.now().toIso8601String()}),
      credentials: issued,
    );
  }

  /// API: profil (ad, TC, telefon) hesapla aynı çağrıda PostgreSQL'e yazılır; Firestore'a yazılmaz.
  static Future<({UserModel user, IssuedCredentials? credentials})> _createApi({
    required String name,
    required String tc,
    required String phone,
    required String role,
  }) async {
    // AuthAccountService.createApiAccount ile aynı istek; burada [_api] üzerinden (testte sahte istemci).
    final res = ApiClient.asMap(await _api.post('/admin/accounts', body: {
      'user_type': role,
      'user_name': name,
      if (tc.trim().isNotEmpty) 'user_tc': tc.trim(),
      if (phone.trim().isNotEmpty) 'user_tel': phone.trim(),
    }));
    final issued = IssuedCredentials.fromJson(res, userName: name, userType: role);
    if (issued.uid.isEmpty || issued.loginId.isEmpty || issued.secret.isEmpty) {
      throw const AuthApiException('bad_response');
    }
    final user = UserModel(
      id: issued.uid,
      userName: name,
      userType: role,
      userTel: phone,
      userTc: tc,
      agencyId: '',
      loginId: issued.loginId,
    );
    return (
      user: UserModel.fromMap(issued.uid, {...user.toJson(), 'created_at': DateTime.now().toIso8601String()}),
      credentials: issued,
    );
  }

  /// false: rol değişti ama RTDB rolü yazılamadı.
  static Future<bool> changeRole({required UserModel actor, required UserModel target, required String role}) async {
    assert(editableTypes.contains(role) && editableTypes.contains(target.userType));
    if (AuthAccountService.usesApi) {
      // Sunucu son 15 dk içinde giriş ister (yoksa 401 reauth); geçmişi staff_changes'e yazar.
      await _api.patch('/admin/staff/${Uri.encodeComponent(target.id)}', body: {'user_type': role});
      return true;
    }
    await _users.doc(target.id).update({'user_type': role, 'updated_at': FieldValue.serverTimestamp()});
    final roleOk = await _writeRole(target.id, role);
    await AuditLog.write(
      action: AuditAction.roleChange,
      actor: actor,
      targetType: 'user',
      targetId: target.id,
      targetName: target.userName,
      details: {'from': target.userType, 'to': role},
    );
    return roleOk;
  }

  /// `users` belgesini ve RTDB rolünü siler (Auth hesabı istemciden silinemez;
  /// belgesiz hesap giriş yapamaz).
  static Future<void> delete({required UserModel actor, required UserModel target}) async {
    assert(editableTypes.contains(target.userType));
    if (AuthAccountService.usesApi) {
      await UserRepository.instance.deleteUser(target.id);
      return;
    }
    await _users.doc(target.id).delete();
    try {
      await AuthAccountService.removeRole(target.id);
    } catch (e) {
      // users belgesi silindi; kalan rol düğümü işlemi geri almaz.
      debugPrint('roles/${target.id} silinemedi: $e');
    }
    await AuditLog.write(
      action: AuditAction.userDelete,
      actor: actor,
      targetType: 'user',
      targetId: target.id,
      targetName: target.userName,
      details: {'user_type': target.userType, 'staff': true},
    );
  }
}
