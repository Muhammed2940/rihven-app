import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/backend/backend_config.dart';
import '../../core/providers/locale_provider.dart';
import '../../core/utils/firestore_utils.dart';
import '../../features/rehber/data/rehber_scope.dart';
import '../../features/sos/data/sos_watcher.dart';
import 'local_notification_service.dart';

/// Sunucusuz duyuru bildirimi: Firestore `notifications` koleksiyonunu dinler,
/// son görülenden yeni olan duyuruları yerel bildirim olarak gösterir.
///
/// Aynı anda yalnızca bir isolate'te çalışması hedeflenir: arka plan servisi
/// çalışıyorsa serviste, değilse ana isolate'te. Yine de çakışırsa son görülen
/// zaman SharedPreferences'ta paylaşılır ve bildirim kimliği belge kimliğinden
/// türetildiği için aynı duyuru ekranda iki kez görünmez.
class NotificationWatcher {
  NotificationWatcher({
    required this.uid,
    required this.agencyId,
    this.isGuest = true,
    this.tripIds = const {},
    this.watchSos = false,
    this.isGuide = false,
  });

  static const lastSeenKey = 'last_seen_notification_ms';

  final String uid;
  final String agencyId;
  final bool isGuest;
  final Set<String> tripIds;

  /// Rehber / acente yöneticisi: acentenin SOS uyarılarını da dinle (lib/features/sos).
  final bool watchSos;

  /// `rehber` rolü (tool/REHBER_SEMA.md): acente geneli duyuru listesi okunamaz; yalnız
  /// atandığı seferlerin duyuruları (`agency_id` + `trip_id`) dinlenir, SOS de yalnız kendi
  /// seferleri/hacıları için.
  final bool isGuide;
  SosWatcher? _sos;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _multiSubs = [];
  final Map<String, List<QueryDocumentSnapshot<Map<String, dynamic>>>> _parts = {};
  bool _multi = false;
  bool _pushOnly = false;
  bool get isRunning => _sub != null || _multi || _pushOnly;

  /// `cached_user` JSON'undan (veya Firestore users belgesinden) kurar.
  static NotificationWatcher? fromUserMap(String uid, Map<String, dynamic> u) {
    final agency = u['agency_id']?.toString();
    if (agency == null || agency.isEmpty) return null;
    final type = u['user_type']?.toString() ?? 'misafir';
    return NotificationWatcher(
      uid: uid,
      agencyId: agency,
      isGuest: type == 'misafir',
      watchSos: const {'acente_admin', 'yonetici', 'super_admin', 'rehber'}.contains(type),
      isGuide: type == 'rehber',
      tripIds: {
        for (final k in ['mekke_seferi_id', 'medine_seferi_id'])
          if ((u[k]?.toString() ?? '').isNotEmpty) u[k].toString(),
      },
    );
  }

  void start() {
    if (isRunning) return;
    if (watchSos) _sos = SosWatcher(agencyId: agencyId, guideUid: isGuide ? uid : null)..start();
    // P6: duyuruyu sunucu push ile gönderir; Firestore'u dinleyip yerel bildirim gösterme (çift olur).
    if (BackendConfig.usesApi(BackendFeature.push)) {
      _pushOnly = true;
      return;
    }
    if (isGuide) {
      _multi = true;
      unawaited(_startGuide());
      return;
    }
    final agency = FirebaseFirestore.instance.collection('notifications').where('agency_id', isEqualTo: agencyId);
    // Yönetim (watchSos) acentenin tüm duyurularını okur. Diğerlerine kural yalnız genel ve kendine
    // özel duyuruları açar: iki ayrı sorgu (yalnız eşitlik filtresi, bileşik indeks gerekmez).
    if (!watchSos) {
      _multi = true;
      _listenAll({
        'genel': agency.where('user_token', isNull: true),
        'kisisel': agency.where('user_token', isEqualTo: uid),
      });
      return;
    }
    _sub = agency
        .orderBy('created_at', descending: true)
        .limit(5)
        .snapshots()
        .listen(_onSnapshot, onError: (Object e) => debugPrint('NotificationWatcher: $e'));
  }

  Future<void> stop() async {
    await _sos?.stop();
    _sos = null;
    await _sub?.cancel();
    _sub = null;
    _multi = false;
    _pushOnly = false;
    for (final s in _multiSubs) {
      await s.cancel();
    }
    _multiSubs.clear();
    _parts.clear();
  }

  /// Rehber: her sefer için ayrı sorgu (`agency_id` == acente, `trip_id` == sefer; yalnız eşitlik).
  Future<void> _startGuide() async {
    try {
      final trips = await RehberScope.tripIds(uid, agencyId);
      if (!_multi) return;
      _listenAll({
        for (final t in trips)
          t: FirebaseFirestore.instance
              .collection('notifications')
              .where('agency_id', isEqualTo: agencyId)
              .where('trip_id', isEqualTo: t),
      });
    } catch (e) {
      debugPrint('NotificationWatcher rehber seferleri okunamadı: $e');
    }
  }

  /// Birden çok sorgu: hepsinin ilk sonucu gelince birleşik liste işlenir (son görülen zaman ortak).
  /// Hata veren sorgu boş liste sayılır; diğerlerinin bildirimlerini tutmaz.
  void _listenAll(Map<String, Query<Map<String, dynamic>>> queries) {
    void sonuc(String key, List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
      _parts[key] = docs;
      if (_parts.length < queries.length) return;
      _onDocs([for (final l in _parts.values) ...l]);
    }

    for (final e in queries.entries) {
      _multiSubs.add(e.value.snapshots().listen((snap) => sonuc(e.key, snap.docs), onError: (Object err) {
        debugPrint('NotificationWatcher (${e.key}): $err');
        sonuc(e.key, const []);
      }));
    }
  }

  Future<void> _onSnapshot(QuerySnapshot<Map<String, dynamic>> snap) => _onDocs(snap.docs);

  Future<void> _onDocs(List<QueryDocumentSnapshot<Map<String, dynamic>>> all) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload(); // Diğer isolate'in yazdığı değeri gör.
      final lastSeen = prefs.getInt(lastSeenKey);

      // Sunucu zamanı henüz atanmamış (yerel bekleyen) belgeler sonraki snapshot'ta gelir.
      final docs = all
          .map((d) => (doc: d, at: toDateTime(d.data()['created_at'])?.millisecondsSinceEpoch))
          .where((e) => e.at != null)
          .toList();
      if (docs.isEmpty) {
        if (lastSeen == null) await prefs.setInt(lastSeenKey, DateTime.now().millisecondsSinceEpoch);
        return;
      }
      final newest = docs.map((e) => e.at!).reduce((a, b) => a > b ? a : b);

      // İlk açılış: eski duyurular bildirim yapılmaz.
      if (lastSeen == null) {
        await prefs.setInt(lastSeenKey, newest);
        return;
      }
      if (newest <= lastSeen) return;
      await prefs.setInt(lastSeenKey, newest);

      final fresh = docs.where((e) => e.at! > lastSeen).toList()..sort((a, b) => a.at!.compareTo(b.at!));
      for (final e in fresh) {
        final d = e.doc.data();
        final token = d['user_token']?.toString() ?? '';
        if (token.isNotEmpty && token != uid) continue;
        final trip = d['trip_id']?.toString() ?? '';
        if (isGuest && trip.isNotEmpty && !tripIds.contains(trip)) continue;
        final title = d['title']?.toString() ?? '';
        final body = d['message']?.toString() ?? '';
        await LocalNotificationService.show(title.isEmpty ? l10n.coreAnnouncement : title, body,
            key: 'notif_${e.doc.id}');
      }
    } catch (e) {
      debugPrint('NotificationWatcher._onSnapshot: $e');
    }
  }
}
