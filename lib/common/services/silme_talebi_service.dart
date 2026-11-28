import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/auth/models/user_model.dart';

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

  Stream<bool> talepVarMi(String uid) => _col.doc(uid).snapshots().map((s) => s.exists);

  Future<void> talepEt(UserModel u) => _col.doc(u.id).set({
        'uid': u.id,
        'user_name': u.userName.length > 60 ? u.userName.substring(0, 60) : u.userName,
        'user_type': u.userType,
        'agency_id': u.agencyId ?? '',
        'login_id': u.loginId ?? '',
        'created_at': FieldValue.serverTimestamp(),
      });

  Future<void> geriCek(String uid) => _col.doc(uid).delete();

  /// Yönetim: bekleyen talepler (eskiden yeniye).
  Future<List<Map<String, dynamic>>> liste() async {
    final s = await _col.orderBy('created_at').limit(300).get();
    return s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
  }

  /// Yönetim: hesap silindikten sonra talebi kapatır.
  Future<void> kapat(String uid) => _col.doc(uid).delete();
}
