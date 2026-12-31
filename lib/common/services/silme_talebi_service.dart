import 'package:cloud_firestore/cloud_firestore.dart';

import 'account_delete_service.dart';
import '../../core/backend/api_client.dart';
import '../../core/backend/realtime_hub.dart';
import '../../features/auth/data/api_auth_service.dart';
import '../../features/auth/models/user_model.dart';

/// Bekleyen talep; [tarih] henüz sunucudan gelmediyse null.
typedef SilmeTalebiDurumu = ({DateTime? tarih});

/// Hesap silme talebi (App Store 5.1.1(v)): acentenin açtığı hesaplar (Kullanıcı ID ile giren
/// misafir, acente admini) kullanıcı tarafından doğrudan silinemez (Auth hesabını yalnız yönetim
/// kaldırır). Kullanıcı uygulamadan talep açar; Kontrol Merkezi › Hesap Silme Talepleri'nde
/// görünür, yönetim hesabı ve verileri siler, talebi kapatır. Bireysel (Google/Apple) kullanıcı
/// hesabını kendisi hemen siler (LoginProvider.deleteBireyselAccount).
///
/// `deletion_requests/{uid}`: {uid, user_name, user_type, agency_id, login_id, created_at}.
class SilmeTalebiService {
  SilmeTalebiService._();
  static final instance = SilmeTalebiService._();

  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('deletion_requests');

  static bool get _api => ApiAuthService.enabled;

  /// Kullanıcının bekleyen talebi; yoksa null.
  Stream<SilmeTalebiDurumu?> talepDurumu(String uid) => _api
      ? RealtimeHub.instance.refreshing<SilmeTalebiDurumu?>(['user:$uid'], () async {
          final r = (await ApiClient.instance.getMap('/me/deletion-request'))['request'];
          return r == null ? null : (tarih: r is Map ? DateTime.tryParse('${r['created_at']}') : null);
        })
      : _col.doc(uid).snapshots().map((s) {
          if (!s.exists) return null;
          final t = s.data()?['created_at'];
          return (tarih: t is Timestamp ? t.toDate() : null);
        });

  Future<void> talepEt(UserModel u) async {
    if (_api) {
      await ApiClient.instance.post('/me/deletion-request');
      return;
    }
    await _col.doc(u.id).set({
        'uid': u.id,
        'user_name': u.userName.length > 60 ? u.userName.substring(0, 60) : u.userName,
        'user_type': u.userType,
        'agency_id': u.agencyId ?? '',
        'login_id': u.loginId ?? '',
        'created_at': FieldValue.serverTimestamp(),
      });
  }

  Future<void> geriCek(String uid) => _api ? ApiClient.instance.delete('/me/deletion-request') : _col.doc(uid).delete();

  /// Yönetim: bekleyen talepler (eskiden yeniye).
  Future<List<Map<String, dynamic>>> liste() async {
    if (_api) {
      final j = await ApiClient.instance.getMap('/admin/deletion-requests');
      return [for (final m in ApiClient.asList(j['items'])) {...m, 'id': m['uid']}];
    }
    final s = await _col.orderBy('created_at').limit(300).get();
    return s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
  }

  /// Yönetim (süper admin / genel yönetici): hesabı Worker ile siler ve talebi kapatır.
  /// Yalnız [hesapSilinebilir] iken çağrılır.
  Future<void> hesabiSilVeKapat(String uid) async {
    await AccountDeleteService.sil(uid);
    await kapat(uid);
  }

  bool get hesapSilinebilir => !_api && AccountDeleteService.kullanilabilir;

  /// Yönetim: hesap silindikten sonra talebi kapatır.
  Future<void> kapat(String uid) =>
      _api ? ApiClient.instance.delete('/admin/deletion-requests/$uid') : _col.doc(uid).delete();
}
