import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/backend/backend_config.dart';
import '../../core/config/worker_config.dart';

/// Başka bir kişinin hesabını ve verilerini silme (App Store 5.1.1(v), Google Play).
///
/// Worker yapılandırılmışsa `/account/delete` (server/telsiz-token-worker/src/account_delete.js):
/// Auth hesabı, `users/{uid}` ve bağlı veriler. Worker yoksa Auth hesabı silinemez; yalnız
/// istemcinin kurallarca silebildiği bağlı belgeler [temizle] ile kaldırılır.
/// API kipinde sunucu `DELETE /users/{uid}` her şeyi kendisi yapar.
class AccountDeleteService {
  AccountDeleteService._();

  static bool get kullanilabilir => WorkerConfig.isConfigured && !BackendConfig.usesApi(BackendFeature.users);

  /// Worker büyük silmeleri parçalar hâlinde yapar (`done: false, next`). Başarısızsa fırlatır.
  static Future<void> sil(String uid) async {
    var from = 0;
    for (var i = 0; i < 20; i++) {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw StateError('no_token');
      final r = await http
          .post(
            Uri.parse('${WorkerConfig.baseUrl}/account/delete'),
            headers: {'authorization': 'Bearer $token', 'content-type': 'application/json'},
            body: jsonEncode({'uid': uid, 'from': from}),
          )
          .timeout(const Duration(seconds: 60));
      if (r.statusCode != 200) throw StateError('account_delete ${r.statusCode}: ${r.body}');
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      if (j['done'] == true) return;
      from = (j['next'] as num).toInt();
    }
    throw StateError('account_delete: tamamlanamadı');
  }

  /// Worker yokken: `users/{uid}` silindikten SONRA kişiye ait giriş kayıtları
  /// (`login_ids`: kural, sahipsiz kalan kaydı sildirir) ve `ilk_sifreler`. Hata silmeyi bozmaz.
  static Future<void> temizle(String uid, {String? loginId}) async {
    if (BackendConfig.usesApi(BackendFeature.users)) return;
    final db = FirebaseFirestore.instance;
    for (final ref in [
      db.collection('ilk_sifreler').doc(uid),
      if ((loginId ?? '').isNotEmpty) db.collection('login_ids').doc(loginId),
    ]) {
      try {
        await ref.delete().timeout(const Duration(seconds: 8));
      } catch (e) {
        debugPrint('${ref.path} silinemedi: $e');
      }
    }
  }
}
