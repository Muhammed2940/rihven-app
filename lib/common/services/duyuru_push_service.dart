import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/backend/backend_config.dart';
import '../../core/config/worker_config.dart';

/// Acente duyurusunu uygulaması kapalı olanlara da ulaştırır: Worker'ın `/push/duyuru` ucu
/// (server/telsiz-token-worker/src/duyuru_push.js) kaydı okuyup acentenin / seferin FCM konusuna
/// gönderir. Worker yoksa bugünkü davranış: yalnız açık uygulamalar (NotificationWatcher) görür.
class DuyuruPushService {
  DuyuruPushService._();

  /// [id]: `notifications` belge kimliği. Push gönderildiyse true; hata duyuruyu bozmaz.
  static Future<bool> gonder(String id) async {
    // API kipinde push'u sunucu gönderir.
    if (!WorkerConfig.isConfigured || BackendConfig.usesApi(BackendFeature.notifications)) return false;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return false;
      final r = await http
          .post(
            Uri.parse('${WorkerConfig.baseUrl}/push/duyuru'),
            headers: {'authorization': 'Bearer $token', 'content-type': 'application/json'},
            body: jsonEncode({'id': id}),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) debugPrint('DuyuruPush ${r.statusCode}: ${r.body}');
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('DuyuruPush: $e');
      return false;
    }
  }
}
