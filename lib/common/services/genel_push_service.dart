import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/backend/backend_config.dart';
import '../../core/config/worker_config.dart';

/// Genel bildirimi uygulaması kapalı olanlara da ulaştırır: Worker'ın `/push/genel` ucu
/// (server/telsiz-token-worker/src/push.js) kaydı okuyup FCM `genel` konusuna gönderir.
/// Bütün uygulamalar (Google/Apple/TC girişi ya da girişsiz) bu konuya açılışta abone olur.
///
/// TODO PHP kurulunca: `/v1/genel-bildirimler` push'u sunucu yapar, bu sınıf kalkar.
class GenelPushService {
  GenelPushService._();

  static const topic = 'genel';

  /// Push gönderildiyse true. Worker adresi yoksa ya da hata olursa false (kayıt yine durur;
  /// uygulaması açık olanlar ve sonradan açanlar görür).
  static Future<bool> gonder(String id) async {
    // API kipinde push'u sunucu gönderir.
    if (!WorkerConfig.isConfigured || BackendConfig.usesApi(BackendFeature.notifications)) return false;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return false;
      final r = await http
          .post(
            Uri.parse('${WorkerConfig.baseUrl}/push/genel'),
            headers: {'authorization': 'Bearer $token', 'content-type': 'application/json'},
            body: jsonEncode({'id': id}),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) debugPrint('GenelPush ${r.statusCode}: ${r.body}');
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('GenelPush: $e');
      return false;
    }
  }
}
