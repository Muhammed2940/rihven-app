import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/services/local_notification_service.dart';
import '../models/sos_alert.dart';
import '../sos_strings.dart';
import 'sos_repository.dart';

/// Rehber / acente yöneticisi tarafı: acentenin aktif `sos_alerts` belgelerini dinler,
/// yeni uyarıda yüksek öncelikli, sesli yerel bildirim gösterir; uyarı kapanınca bildirimi kaldırır.
///
/// [NotificationWatcher] (yönetici hesaplarında) bunu başlatır; o da arka plan konum servisi
/// çalışıyorsa servis isolate'inde (uygulama arka plandayken/kaydırılıp kapatılmışken de),
/// değilse ana isolate'te çalışır. İki isolate aynı uyarıyı görürse SharedPreferences'taki
/// bildirilen kimlik listesi ve belge kimliğinden türeyen bildirim kimliği tekrarı önler.
class SosWatcher {
  SosWatcher({required this.agencyId});

  static const _notifiedKey = 'sos_notified_ids';

  /// Bundan eski aktif uyarılar ilk açılışta yeniden ötmez (panelde yine görünür).
  static const _maxAge = Duration(hours: 12);

  final String agencyId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  static String notificationKey(String id) => 'sos_$id';

  void start() {
    if (_sub != null || agencyId.isEmpty) return;
    _sub = SosRepository.activeFor(agencyId)
        .snapshots()
        .listen(_onSnapshot, onError: (Object e) => debugPrint('SosWatcher: $e'));
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  Future<void> _onSnapshot(QuerySnapshot<Map<String, dynamic>> snap) async {
    try {
      for (final c in snap.docChanges) {
        if (c.type == DocumentChangeType.removed) {
          await LocalNotificationService.cancelKey(notificationKey(c.doc.id));
        }
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final notified = prefs.getStringList(_notifiedKey) ?? <String>[];
      final now = DateTime.now();
      var changed = false;
      for (final a in SosRepository.sorted(snap)) {
        if (notified.contains(a.id)) continue;
        final at = a.createdAt;
        if (at != null && now.difference(at) > _maxAge) continue;
        notified.add(a.id);
        changed = true;
        await _notify(a);
      }
      if (changed) {
        final keep = notified.length > 50 ? notified.sublist(notified.length - 50) : notified;
        await prefs.setStringList(_notifiedKey, keep);
      }
    } catch (e) {
      debugPrint('SosWatcher._onSnapshot: $e');
    }
  }

  Future<void> _notify(SosAlert a) {
    final name = a.userName.isEmpty ? 'Misafir' : a.userName;
    final trip = [a.tripName, a.hotelName].where((s) => s.isNotEmpty).join(' / ');
    return LocalNotificationService.showSos(
      SosStrings.notifTitle(name),
      SosStrings.notifBody(trip, a.mapsUrl),
      key: notificationKey(a.id),
    );
  }
}
