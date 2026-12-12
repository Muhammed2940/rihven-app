import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/services/local_notification_service.dart';
import '../../rehber/data/rehber_scope.dart';
import '../models/sos_alert.dart';
import '../sos_strings.dart';
import 'sos_repository.dart';

/// Rehber / acente yöneticisi tarafı: acentenin (rehberde yalnız kendi seferlerinin ve hacılarının)
/// aktif `sos_alerts` belgelerini dinler,
/// yeni uyarıda yüksek öncelikli, sesli yerel bildirim gösterir; uyarı kapanınca bildirimi kaldırır.
///
/// [NotificationWatcher] (yönetici hesaplarında) bunu başlatır; o da arka plan konum servisi
/// çalışıyorsa servis isolate'inde (uygulama arka plandayken/kaydırılıp kapatılmışken de),
/// değilse ana isolate'te çalışır. İki isolate aynı uyarıyı görürse SharedPreferences'taki
/// bildirilen kimlik listesi ve belge kimliğinden türeyen bildirim kimliği tekrarı önler.
class SosWatcher {
  /// [guideUid] doluysa rehber modu: acente geneli yerine yalnız rehberin seferlerinin
  /// (`trip_managers/{tripId}_{uid}`) ve kişi bazlı hacılarının (`rehber_uid`) uyarıları dinlenir.
  SosWatcher({required this.agencyId, this.guideUid});

  static const _notifiedKey = 'sos_notified_ids';

  /// Bundan eski aktif uyarılar ilk açılışta yeniden ötmez (panelde yine görünür).
  static const _maxAge = Duration(hours: 12);

  final String agencyId;
  final String? guideUid;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  StreamSubscription<List<SosAlert>>? _guideSub;
  bool _stopped = false;

  /// Rehber modunda son görülen aktif uyarılar (kapananların bildirimi kaldırılır).
  Set<String> _activeIds = {};

  static String notificationKey(String id) => 'sos_$id';

  bool get _isGuide => (guideUid ?? '').isNotEmpty;

  void start() {
    if (_sub != null || _guideSub != null || agencyId.isEmpty) return;
    _stopped = false;
    if (_isGuide) {
      unawaited(_startGuide());
      return;
    }
    _sub = SosRepository.activeFor(agencyId)
        .snapshots()
        .listen(_onSnapshot, onError: (Object e) => debugPrint('SosWatcher: $e'));
  }

  Future<void> _startGuide() async {
    try {
      final uid = guideUid!;
      final trips = await RehberScope.tripIds(uid, agencyId);
      final guests = await RehberScope.directGuestIds(uid, agencyId);
      if (_stopped || _guideSub != null) return;
      _guideSub = SosRepository.activeForGuide(agencyId: agencyId, tripIds: trips, guestUids: guests)
          .listen(_onGuideAlerts, onError: (Object e) => debugPrint('SosWatcher (rehber): $e'));
    } catch (e) {
      debugPrint('SosWatcher rehber kapsamı okunamadı: $e');
    }
  }

  Future<void> stop() async {
    _stopped = true;
    await _sub?.cancel();
    _sub = null;
    await _guideSub?.cancel();
    _guideSub = null;
  }

  Future<void> _onSnapshot(QuerySnapshot<Map<String, dynamic>> snap) async {
    try {
      for (final c in snap.docChanges) {
        if (c.type == DocumentChangeType.removed) {
          await LocalNotificationService.cancelKey(notificationKey(c.doc.id));
        }
      }
      await _notifyNew(SosRepository.sorted(snap));
    } catch (e) {
      debugPrint('SosWatcher._onSnapshot: $e');
    }
  }

  Future<void> _onGuideAlerts(List<SosAlert> alerts) async {
    try {
      final now = alerts.map((a) => a.id).toSet();
      for (final id in _activeIds.difference(now)) {
        await LocalNotificationService.cancelKey(notificationKey(id));
      }
      _activeIds = now;
      await _notifyNew(alerts);
    } catch (e) {
      debugPrint('SosWatcher._onGuideAlerts: $e');
    }
  }

  Future<void> _notifyNew(List<SosAlert> alerts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final notified = prefs.getStringList(_notifiedKey) ?? <String>[];
    final now = DateTime.now();
    var changed = false;
    for (final a in alerts) {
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
