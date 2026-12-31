import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../../core/providers/app_state_provider.dart';
import '../splash/providers/splash_provider.dart';
import 'screens/sos_detail_screen.dart';

/// SOS bildirimine (push ya da yerel) dokununca uyarı detayını açar.
class SosOpen {
  SosOpen._();

  static const _prefix = 'sos:';
  static String payload(String id) => '$_prefix$id';

  static String? _pending;
  static bool _waiting = false;
  static String? _openId;

  static void fromPayload(String? p) {
    if (p != null && p.startsWith(_prefix)) open(p.substring(_prefix.length));
  }

  /// Uygulama kapalıyken açıldıysa oturum henüz yüklenmemiştir: personel oturumu hazır olana
  /// kadar (en çok ~30 sn) beklenir; oturum yoksa sessizce vazgeçilir.
  static Future<void> open(String id) async {
    if (id.isEmpty || id == _openId) return;
    _pending = id;
    if (_waiting) return;
    _waiting = true;
    try {
      for (var i = 0; i < 100; i++) {
        final ctx = AppRoutes.navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          final user = ctx.read<AppStateProvider>().currentUser;
          if (!ctx.read<SplashProvider>().isLoading && user != null && user.usesStaffLogin) {
            _push(_pending!);
            return;
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    } finally {
      _waiting = false;
    }
  }

  static void _push(String id) {
    if (id == _openId) return;
    _openId = id;
    AppRoutes.navigatorKey.currentState
        ?.push(MaterialPageRoute(builder: (_) => SosDetailScreen(alertId: id)))
        .whenComplete(() {
          if (_openId == id) _openId = null;
        });
  }
}
