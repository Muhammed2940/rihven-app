import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/backend/api_client.dart';
import '../../core/backend/realtime_hub.dart';
import 'location_backend.dart';

/// [LocationBackend]'in PHP API uygulaması (`/v1/locations*`, `server/umre-api/src/Modules/Location`).
///
/// - Yazma: `PUT /v1/locations/me` (sunucu kullanıcı başına `location_min_interval` sn sınırı uygular;
///   429 sessizce geçilir, sonraki noktada yeniden denenir). Acente/kişisel ayrımını sunucu oturumdan yapar.
/// - Okuma: REST'ten çekilir, `konum:<acente>` (personel) ve `agency:<acente>` (misafir, personel konumu)
///   kanallarında olay gelince yenilenir. Yetkisiz kanal sunucuda sessizce düşer. Olay kaçarsa diye ayrıca
///   [fallbackEvery] aralıkla yeniden çekilir.
class ApiLocationBackend implements LocationBackend {
  ApiLocationBackend({ApiClient? client, RealtimeHub? hub, this.fallbackEvery = const Duration(seconds: 30)})
    : _client = client,
      _hub = hub;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final Duration fallbackEvery;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  static String _e(String s) => Uri.encodeComponent(s);

  static Map<String, dynamic> _point(Position p) => {
    'latitude': p.latitude,
    'longitude': p.longitude,
    'accuracy': p.accuracy,
    'timestamp': p.timestamp.millisecondsSinceEpoch,
  };

  Future<void> _put(Position p) async {
    try {
      await _c.put('/locations/me', body: _point(p));
    } on ApiException catch (e) {
      if (e.statusCode == 429) return; // sıklık sınırı: bir sonraki nokta gider
      rethrow;
    }
  }

  Future<void> _delete() async {
    try {
      await _c.delete('/locations/me');
    } catch (e) {
      debugPrint('Konum silinemedi: $e');
    }
  }

  @override
  Future<void> updateUserLocation({
    required String agencyId,
    required String uid,
    required String userName,
    required Position position,
  }) => _put(position);

  @override
  Future<void> removeUserLocation({required String agencyId, required String uid}) => _delete();

  @override
  Future<void> updatePersonalLocation({required String uid, required Position position}) => _put(position);

  @override
  Future<void> removePersonalLocation(String uid) => _delete();

  /// API DTO'su → RTDB biçimi.
  static Map<String, dynamic> toRtdb(Map<String, dynamic> j) => {
    'latitude': j['latitude'],
    'longitude': j['longitude'],
    'accuracy': j['accuracy'],
    'userName': j['user_name'],
    'userType': j['user_type'],
    'timestamp': j['timestamp'],
  };

  List<String> _channels(String agencyId) => ['konum:$agencyId', 'agency:$agencyId'];

  /// Kanal yenilemesine ek olarak zamanlı yenileme (kaçan olay, sunucu seyreltmesi).
  Stream<T> _live<T>(String agencyId, Future<T> Function() fetch, bool Function(T a, T b) equals) {
    late StreamController<T> out;
    StreamSubscription<T>? sub;
    Timer? timer;
    T? last;
    var has = false;
    void emit(T v) {
      if (has && equals(last as T, v)) return;
      has = true;
      last = v;
      out.add(v);
    }

    out = StreamController<T>(
      onListen: () {
        sub = _rt.refreshing<T>(_channels(agencyId), fetch, equals: equals).listen(emit, onError: out.addError);
        timer = Timer.periodic(fallbackEvery, (_) async {
          try {
            emit(await fetch());
          } catch (_) {}
        });
      },
      onCancel: () async {
        timer?.cancel();
        await sub?.cancel();
      },
    );
    return out.stream;
  }

  @override
  Stream<Map<String, Map<String, dynamic>>> watchAgency(String agencyId) => _live(agencyId, () async {
    final j = await _c.getMap('/locations', query: {'agency_id': agencyId});
    return {
      for (final i in ApiClient.asList(j['items']))
        if (i['uid'] is String) i['uid'] as String: toRtdb(i),
    };
  }, (a, b) => mapEquals(_sig(a), _sig(b)));

  @override
  Stream<Map<String, dynamic>?> watchUser(String agencyId, String uid) => _live(agencyId, () async {
    try {
      final j = await _c.getMap('/locations/${_e(uid)}');
      final l = j['location'];
      return l is Map ? toRtdb(Map<String, dynamic>.from(l)) : null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }, (a, b) => a?['timestamp'] == b?['timestamp'] && a?['latitude'] == b?['latitude']);

  static Map<String, Object?> _sig(Map<String, Map<String, dynamic>> m) => {
    for (final e in m.entries) e.key: '${e.value['timestamp']}|${e.value['latitude']}|${e.value['longitude']}',
  };
}
