import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/backend/backend_config.dart';
import '../../../core/config/worker_config.dart';

/// SOS uyarısını uygulaması kapalı rehbere / acente yöneticisine de ulaştırır: Worker'ın
/// `/push/sos` ucu (server/telsiz-token-worker/src/sos_push.js) belgeyi okuyup FCM
/// `sos_<acente>` konusuna gönderir.
///
/// API arka ucunda (BACKEND=api) Firestore belgesi yoktur; push'u sunucunun yapması gerekir.
class SosPushService {
  SosPushService._();

  /// Push gönderildiyse true. Worker adresi yoksa ya da hata olursa false (uyarı yine durur;
  /// uygulaması açık olan personel SosWatcher ile görür).
  static Future<bool> gonder(String id) async {
    if (!WorkerConfig.isConfigured || BackendConfig.usesApi(BackendFeature.sos)) return false;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return false;
      final r = await http
          .post(
            Uri.parse('${WorkerConfig.baseUrl}/push/sos'),
            headers: {'authorization': 'Bearer $token', 'content-type': 'application/json'},
            body: jsonEncode({'id': id}),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) debugPrint('SosPush ${r.statusCode}: ${r.body}');
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('SosPush: $e');
      return false;
    }
  }
}
