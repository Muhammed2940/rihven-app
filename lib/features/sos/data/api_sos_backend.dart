import 'dart:async';
import 'dart:math';

import 'package:geolocator/geolocator.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../mesh/sos_mesh.dart';
import '../models/sos_alert.dart';
import 'sos_backend.dart';

/// [SosBackend]'in PHP API uygulaması (`/v1/sos*`, `server/umre-api/src/Modules/Sos`).
///
/// - Kişi başına tek aktif uyarı sunucuda zorunludur: ikinci açma mevcut uyarıyı döndürür
///   (`create().committed` gerçek kimliği verir).
/// - İnternetsiz ağ kimliği yoksa istemci 16 haneli onaltılık bir kimlik üretir; tekrar gönderimde
///   aynı uyarı açılır (`sos_<kimlik>`), çift kayıt olmaz.
/// - Canlılık: `sos:<acente>` (personel) ve `user:<sahibi>` kanalları; kaçan olay için [fallbackEvery].
class ApiSosBackend implements SosBackend {
  ApiSosBackend({ApiClient? client, RealtimeHub? hub, this.fallbackEvery = const Duration(seconds: 20), Random? random})
    : _client = client,
      _hub = hub,
      _rnd = random ?? Random.secure();

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final Random _rnd;
  final Duration fallbackEvery;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  static String _e(String s) => Uri.encodeComponent(s);

  String _meshLikeId() => List.generate(8, (_) => _rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  static Map<String, dynamic> _loc(Position? p) => {
    'latitude': p?.latitude,
    'longitude': p?.longitude,
    'accuracy': p?.accuracy,
    'location_at': p?.timestamp.toUtc().toIso8601String(),
  };

  static String? _nz(String s) => s.isEmpty ? null : s;

  SosAlert _alert(Object? j) {
    final m = ApiClient.asMap(j);
    return SosAlert.fromMap('${m['id']}', m);
  }

  @override
  ({String id, Future<String> committed}) create({
    required String uid,
    required String agencyId,
    required String userName,
    required String userTel,
    required String tripId,
    required String tripName,
    required String hotelName,
    Position? position,
    String? meshId,
    String? sosType,
    int? battery,
  }) {
    final mesh = meshId ?? _meshLikeId();
    final body = <String, dynamic>{
      'user_name': userName,
      'user_tel': userTel,
      'trip_id': _nz(tripId),
      'trip_name': tripName,
      'hotel_name': hotelName,
      if (position != null) ..._loc(position),
      'mesh_id': mesh,
      'sos_type': ?sosType,
      if (battery != null) 'battery': battery.clamp(0, 100),
    };
    final committed = _c.post('/sos', body: body).then((j) => '${ApiClient.asMap(ApiClient.asMap(j)['alert'])['id']}');
    return (id: 'sos_$mesh', committed: committed);
  }

  @override
  Future<void> updateLocation(String id, Position? p, {String? sosType, int? battery}) => _c.patch(
    '/sos/${_e(id)}',
    body: {if (p != null) ..._loc(p), 'sos_type': ?sosType, if (battery != null) 'battery': battery.clamp(0, 100)},
  );

  @override
  Future<bool> relayFromMesh(
    MeshSosAlert a, {
    required bool cancelled,
    required String agencyId,
    required String staffUid,
    required String staffName,
  }) async {
    final id = 'sos_${a.id}';
    if (cancelled) {
      try {
        await _c.post('/sos/${_e(id)}/resolve', body: {'resolution': 'cancelled'});
        return true;
      } on ApiException catch (e) {
        // Hiç sunucuya çıkmamış (404) ya da zaten kapanmış (409): taşınacak bir şey yok.
        if (e.statusCode == 404 || e.statusCode == 409) return true;
        rethrow;
      }
    }
    final p = a.plain;
    await _c.post(
      '/sos/relay',
      body: {
        'uid': p.uid,
        'user_name': p.name,
        'mesh_id': a.id,
        if (p.hasLocation) ...{
          'latitude': p.lat,
          'longitude': p.lon,
          'accuracy': p.accuracy.toDouble(),
          'location_at': p.fixAt?.toUtc().toIso8601String(),
        },
        'sos_type': p.kind.code,
        'battery': ?p.battery,
      },
    );
    return true;
  }

  @override
  Future<void> closeBySelf(String id, {required String uid, required String name, required String resolution}) =>
      _c.patch('/sos/${_e(id)}', body: {'status': SosAlert.statusResolved, 'resolution': resolution});

  @override
  Future<void> acknowledge(String id, {required String uid, required String name}) => _c.post('/sos/${_e(id)}/ack');

  @override
  Future<void> resolveByStaff(String id, {required String uid, required String name}) =>
      _c.post('/sos/${_e(id)}/resolve', body: {'resolution': 'resolved'});

  Future<List<SosAlert>> _list(Map<String, Object?> q) async {
    final j = await _c.getMap('/sos', query: {'status': SosAlert.statusActive, ...q});
    return [
      for (final i in ApiClient.asList(j['items'])) SosAlert.fromMap('${i['id']}', i),
    ].where((a) => a.isActive).toList();
  }

  @override
  Future<List<SosAlert>> myActiveOnce(String uid) => _list({'uid': uid});

  static bool _sameList(List<SosAlert> a, List<SosAlert> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (_sig(a[i]) != _sig(b[i])) return false;
    }
    return true;
  }

  static String _sig(SosAlert a) =>
      '${a.id}|${a.status}|${a.latitude}|${a.longitude}|${a.ackedBy}|${a.battery}|${a.sosType}|${a.locationAt}';

  /// Kanal olayı + zamanlı yenileme.
  Stream<T> _live<T>(List<String> channels, Future<T> Function() fetch, bool Function(T a, T b) equals) {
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
        sub = _rt.refreshing<T>(channels, fetch, equals: equals).listen(emit, onError: out.addError);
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
  Stream<List<SosAlert>> watchActiveFor(String? agencyId) => _live(
    [if ((agencyId ?? '').isNotEmpty) 'sos:$agencyId'],
    () => _list({if ((agencyId ?? '').isNotEmpty) 'agency_id': agencyId}),
    _sameList,
  );

  /// Sunucu rehberin görebildiklerini (atandığı seferler + kişi bazlı hacıları) zaten süzer; liste
  /// yine de verilen kapsamla daraltılır.
  @override
  Stream<List<SosAlert>> activeForGuide({
    required String agencyId,
    required Iterable<String> tripIds,
    Iterable<String> guestUids = const [],
  }) {
    final trips = tripIds.where((t) => t.isNotEmpty).toSet();
    final guests = guestUids.where((u) => u.isNotEmpty).toSet();
    if (agencyId.isEmpty || (trips.isEmpty && guests.isEmpty)) return Stream.value(const []);
    return _live(['sos:$agencyId'], () async {
      final all = await _list({'agency_id': agencyId});
      return all.where((a) => trips.contains(a.tripId) || guests.contains(a.uid)).toList();
    }, _sameList);
  }

  @override
  Stream<SosAlertState> watchAlert(String id) async* {
    Future<SosAlertState> fetch() async {
      try {
        return SosAlertState(
          _alert(ApiClient.asMap(await _c.getMap('/sos/${_e(id)}'))['alert']),
          serverConfirmed: true,
        );
      } on ApiException catch (e) {
        if (e.statusCode == 404) return const SosAlertState(null, serverConfirmed: true);
        rethrow;
      }
    }

    final first = await fetch();
    yield first;
    final a = first.alert;
    if (a == null) return;
    yield* _live(
      ['sos:${a.agencyId}', 'user:${a.uid}'],
      fetch,
      (x, y) => (x.alert == null) == (y.alert == null) && (x.alert == null || _sig(x.alert!) == _sig(y.alert!)),
    );
  }
}
