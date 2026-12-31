import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../core/backend/backend_config.dart';
import '../../features/auth/models/user_model.dart';

/// `staff_public/{uid}`: personelin misafire açık kartı `{user_name, user_tel, agency_id, updated_at}`.
///
/// Misafir personelin `users` belgesini okuyamaz (TC, doğum tarihi, fcm_token). Kartı personelin
/// kendisi (oturum açılışında) ya da hesabı yöneten admin (rol yazımında) günceller; kurallar
/// kartın `users/{uid}` ile birebir aynı olmasını ister. API modunda işlem yok.
class StaffPublicService {
  StaffPublicService._();

  static const staffTypes = {UserType.acenteAdmin, UserType.rehber, UserType.yonetici};

  static DocumentReference<Map<String, dynamic>> _card(String uid) =>
      FirebaseFirestore.instance.collection('staff_public').doc(uid);

  /// `users/{uid}`'den kartı yazar; kişi artık personel değilse (ya da silindiyse) kartı kaldırır.
  /// Hata fırlatmaz: kart eksikse misafir yalnız acente iletişimini görür.
  static Future<void> sync(String uid) async {
    if (BackendConfig.usesApi(BackendFeature.users)) return;
    try {
      final d = (await FirebaseFirestore.instance.collection('users').doc(uid).get()).data();
      final staff = d != null && staffTypes.contains(d['user_type']) && '${d['agency_id'] ?? ''}'.isNotEmpty;
      if (!staff) return remove(uid);
      await _card(uid)
          .set({
            'user_name': d['user_name'] ?? '',
            'user_tel': d['user_tel'] ?? '',
            'agency_id': d['agency_id'],
            'updated_at': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('staff_public/$uid yazılamadı: $e');
    }
  }

  static Future<void> remove(String uid) async {
    if (BackendConfig.usesApi(BackendFeature.users)) return;
    try {
      await _card(uid).delete().timeout(const Duration(seconds: 8));
    } catch (e) {
      // Kart yoksa acente admini için kural reddeder; sorun değil.
      debugPrint('staff_public/$uid silinemedi: $e');
    }
  }

  /// Kartı [UserModel] olarak okur (misafirin rehber adı/telefonu). Yoksa null.
  static Future<UserModel?> read(String uid) async {
    final d = (await _card(uid).get()).data();
    if (d == null) return null;
    return UserModel.fromMap(uid, {
      'user_name': d['user_name'],
      'user_tel': d['user_tel'],
      'agency_id': d['agency_id'],
      'user_type': UserType.rehber,
    });
  }
}
