import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../../core/backend/backend_config.dart';

/// RTDB `guide_assignments/{rehberUid}/{hacıUid} = true` aynası (tool/REHBER_SEMA.md).
///
/// RTDB kuralları Firestore'u okuyamaz; rehberin `locations/{agencyId}/{hacıUid}` okuma yetkisi
/// buradan doğar. Acente tarafı (acente_admin / genel admin) hem kişi bazlı (`rehber_uid`) hem
/// sefer bazlı (`trip_managers`) atanan hacıların hepsi için yazar.
///
/// API modunda (`users` özelliği API'de) ayna sunucuda tutulur: `users.rehber_uid` değişikliği ve
/// `guide_assignments` aynı SQL işleminde yazılır (API_SOZLESME §7.1); buradaki çağrılar işlem yapmaz.
class GuideAssignmentService {
  GuideAssignmentService._();

  static bool get _serverSide => BackendConfig.usesApi(BackendFeature.users);

  static DatabaseReference get _root => FirebaseDatabase.instance.ref();

  static String _path(String rehberUid, String guestUid) => 'guide_assignments/$rehberUid/$guestUid';

  static Future<void> _retry(Future<void> Function() write) async {
    for (var i = 1; ; i++) {
      try {
        return await write().timeout(const Duration(seconds: 8));
      } catch (e) {
        debugPrint('guide_assignments yazımı ($i/3): $e');
        if (i >= 3) rethrow;
        await Future<void>.delayed(Duration(seconds: i));
      }
    }
  }

  /// [before] ve [after]: hacı uid → o hacıyı gören rehber uid'leri. Farkı tek çok yollu
  /// güncellemeyle yazar (eklenen → true, çıkan → null). Yazılamazsa (yeniden denemeden sonra)
  /// HATA FIRLATIR: sessiz geçilirse eski rehber konumu görmeye devam eder.
  static Future<void> applyDiff(Map<String, Set<String>> before, Map<String, Set<String>> after) async {
    if (_serverSide) return;
    final updates = <String, Object?>{};
    for (final guest in {...before.keys, ...after.keys}) {
      final b = before[guest] ?? const <String>{};
      final a = after[guest] ?? const <String>{};
      for (final r in a.difference(b)) {
        updates[_path(r, guest)] = true;
      }
      for (final r in b.difference(a)) {
        updates[_path(r, guest)] = null;
      }
    }
    if (updates.isEmpty) return;
    await _retry(() => _root.update(updates));
  }

  /// Rehber silindi ya da rolü değişti: tüm atamalarını kaldırır.
  static Future<void> removeGuide(String rehberUid) async {
    if (_serverSide) return;
    await _retry(() => _root.child('guide_assignments/$rehberUid').remove());
  }
}
