import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../common/services/tracking_public_service.dart';
import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../models/tracking_link.dart';
import 'tracking_backend.dart';

/// [TrackingBackend]'in PHP API uygulaması (`/v1/tracking-links*`, `server/umre-api/src/Modules/Tracking`).
///
/// - Web sayfası artık `/v1/track` ile sunucudan okur; ayrı bir "açık düğüm" yoktur. Konum bağlantının
///   kendisine yazılır (`PUT …/position`); yaklaşık bağlantıda yuvarlamayı sunucu yapar.
/// - Bağlantı listesi için sunucu olayı yok: kendi değişikliklerimizden sonra hemen, ayrıca
///   `user:<ben>` kanalında ve [refreshEvery] aralıkla yeniden çekilir.
class ApiTrackingBackend implements TrackingBackend {
  ApiTrackingBackend({ApiClient? client, RealtimeHub? hub, this.refreshEvery = const Duration(seconds: 60)})
    : _client = client,
      _hub = hub;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final Duration refreshEvery;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  static const _timeout = Duration(seconds: 15);
  final _changed = StreamController<void>.broadcast();

  static String _p(String hash) => '/tracking-links/$hash';

  Future<List<TrackingLink>> _mine() async {
    final j = await _c.getMap('/tracking-links').timeout(_timeout);
    return [for (final i in ApiClient.asList(j['items'])) TrackingLink.fromDoc('${i['hash']}', i)];
  }

  static String _sig(List<TrackingLink> l) => l
      .map((x) => '${x.hash}|${x.label}|${x.approx}|${x.hiddenUntil}|${x.revoked}|${x.expiresAt}')
      .join(',');

  @override
  Stream<List<TrackingLink>> watchMine(String uid) {
    late StreamController<List<TrackingLink>> out;
    final subs = <StreamSubscription<Object?>>[];
    Timer? timer;
    String? last;
    var busy = false;

    Future<void> load() async {
      if (busy) return;
      busy = true;
      try {
        final v = await _mine();
        final s = _sig(v);
        if (s != last && !out.isClosed) {
          last = s;
          out.add(v);
        }
      } catch (e, st) {
        if (!out.isClosed) out.addError(e, st);
      } finally {
        busy = false;
      }
    }

    out = StreamController<List<TrackingLink>>(
      onListen: () {
        subs.add(_changed.stream.listen((_) => load()));
        subs.add(_rt.watch('user:$uid').listen((_) => load()));
        timer = Timer.periodic(refreshEvery, (_) => load());
        load();
      },
      onCancel: () async {
        timer?.cancel();
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  @override
  Future<void> create(TrackingLink l) async {
    await _c.post(
      '/tracking-links',
      body: {'hash': l.hash, 'label': l.label, 'approx': l.approx, 'expires_at': l.expiresAt.toUtc().toIso8601String()},
    ).timeout(_timeout);
    _changed.add(null);
  }

  @override
  Future<void> update(
    String hash, {
    String? label,
    bool? approx,
    DateTime? hiddenUntil,
    bool clearHidden = false,
    bool? revoked,
  }) async {
    await _c.patch(
      _p(hash),
      body: {
        'label': ?label,
        'approx': ?approx,
        if (clearHidden) 'hidden_until': null else if (hiddenUntil != null) 'hidden_until': hiddenUntil.toUtc().toIso8601String(),
        'revoked': ?revoked,
      },
    ).timeout(_timeout);
    _changed.add(null);
  }

  @override
  Future<List<TrackingView>> views(String hash) async {
    final j = await _c.getMap('${_p(hash)}/views').timeout(_timeout);
    return [for (final i in ApiClient.asList(j['items'])) TrackingView.fromDoc(i)];
  }

  @override
  Future<void> deleteAllFor(String uid) async {
    for (final l in await _mine()) {
      await _c.delete(_p(l.hash)).timeout(_timeout);
    }
    _changed.add(null);
  }

  Future<void> _clear(String hash) async {
    try {
      await _c.put('${_p(hash)}/position', body: {'latitude': null}).timeout(_timeout);
    } on ApiException catch (e) {
      // İptal edilmiş / süresi dolmuş / silinmiş bağlantıda temizlenecek bir şey yok.
      if (!const {404, 409, 410}.contains(e.statusCode)) debugPrint('Takip konumu temizlenemedi: $e');
    } catch (e) {
      debugPrint('Takip konumu temizlenemedi: $e');
    }
  }

  @override
  Future<void> publish({
    required TrackingLink link,
    required String ownerUid,
    required String userName,
    double? lat,
    double? lng,
    double? accuracy,
    int? updatedAtMs,
  }) async {
    final now = DateTime.now();
    if (!link.isActive(now)) return;
    if (link.isHidden(now) || lat == null || lng == null) return _clear(link.hash);
    try {
      await _c.put(
        '${_p(link.hash)}/position',
        body: {
          'name': TrackingPublicService.displayName(userName),
          'latitude': lat,
          'longitude': lng,
          'accuracy': accuracy ?? 50,
          'updated_at': ?updatedAtMs,
        },
      ).timeout(_timeout);
    } catch (e) {
      debugPrint('Takip konumu yazılamadı: $e');
    }
  }

  /// Yaklaşığa geçişte sunucu eski konumu kendisi siler; gizlenince burada temizlenir.
  @override
  Future<void> refreshMeta({required TrackingLink link, required String ownerUid, required String userName}) async {
    if (link.isHidden()) await _clear(link.hash);
  }

  /// İptal edilen bağlantıyı sunucu zaten göstermez; ayrı bir açık kayıt yok.
  @override
  Future<void> removePublic(String hash) async {}

  @override
  Future<void> clearLocationsFor(String uid, String userName) async {
    try {
      for (final l in await _mine()) {
        if (l.isActive()) await _clear(l.hash);
      }
    } catch (e) {
      debugPrint('Takip konumları temizlenemedi: $e');
    }
  }

  @override
  Future<void> removeAllPublicFor(String uid) => clearLocationsFor(uid, '');
}
