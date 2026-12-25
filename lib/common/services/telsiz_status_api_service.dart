import 'dart:async';

import '../../core/backend/api_client.dart';
import '../../core/backend/realtime_hub.dart';
import '../../core/utils/firestore_utils.dart';
import '../../features/telsiz/models/telsiz_broadcast.dart';
import 'telsiz_status_service.dart';

/// [TelsizStatusService]'in PHP API uygulaması (`/v1/telsiz*`, `server/umre-api/src/Modules/Telsiz`).
///
/// - Olaylar `agency:<acente>` kanalında gelir (`telsiz.changed`, `telsiz.talk_requests`); kanal
///   kaçarsa [fallbackEvery] aralıkla yeniden çekilir.
/// - Sunucu yayın kimliğinin `<acente>_<sefer|all>` olmasını ister; acente ve sefer, gördüğümüz
///   yayınlardan önbelleğe alınır, yoksa `GET /telsiz/{id}` ile öğrenilir.
/// - Misafir yalnız kendi söz isteğini görür (sunucu süzer).
class ApiTelsizStatusService implements TelsizStatusService {
  ApiTelsizStatusService({ApiClient? client, RealtimeHub? hub, this.fallbackEvery = const Duration(seconds: 15)})
    : _client = client,
      _hub = hub;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final Duration fallbackEvery;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  static const _timeout = Duration(seconds: 15);
  final _meta = <String, ({String agency, String trip})>{};

  static String _p(String id) => '/telsiz/$id';

  TelsizBroadcast _parse(Map<String, dynamic> m) {
    final b = TelsizBroadcast.fromMap('${m['id']}', m);
    _meta[b.id] = (agency: b.agencyId, trip: b.tripId);
    return b;
  }

  Future<({String agency, String trip})?> _metaOf(String id) async {
    final known = _meta[id];
    if (known != null) return known;
    try {
      final j = await _c.getMap(_p(id)).timeout(_timeout);
      _parse(ApiClient.asMap(j['broadcast']));
    } catch (_) {}
    return _meta[id];
  }

  Future<({String agency, String trip})> _need(String id) async {
    final m = await _metaOf(id);
    if (m == null) throw const ApiException('not_found', serverMessage: 'Yayın bulunamadı.', statusCode: 404);
    return m;
  }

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

  /// Yayının acentesini öğrenip o kanalı dinler.
  Stream<T> _liveFor<T>(String id, Future<T> Function() fetch, bool Function(T a, T b) equals) async* {
    final m = await _metaOf(id);
    yield* _live([if (m != null) 'agency:${m.agency}'], fetch, equals);
  }

  static String _sig(TelsizBroadcast? b) => b == null
      ? '-'
      : '${b.id}|${b.live}|${b.guideId}|${b.guideName}|${b.speakerUid}|${b.speakerName}|${b.startedAt}|${b.updatedAt}';

  // ---------------------------------------------------------------- yayın

  @override
  Stream<List<TelsizBroadcast>> watchAgency(String agencyId) => _live(
    ['agency:$agencyId'],
    () async {
      final j = await _c.getMap('/telsiz', query: {'agency_id': agencyId}).timeout(_timeout);
      return [for (final m in ApiClient.asList(j['items'])) _parse(m)];
    },
    (a, b) => a.map(_sig).join(',') == b.map(_sig).join(','),
  );

  @override
  Stream<TelsizBroadcast?> watchBroadcast(String broadcastId) => _liveFor<TelsizBroadcast?>(
    broadcastId,
    () async {
      try {
        final j = await _c.getMap(_p(broadcastId)).timeout(_timeout);
        return _parse(ApiClient.asMap(j['broadcast']));
      } on ApiException catch (e) {
        if (e.statusCode == 404) return null;
        rethrow;
      }
    },
    (a, b) => _sig(a) == _sig(b),
  );

  Future<void> _put(String agencyId, String tripId, Map<String, Object?> body) async {
    final id = TelsizBroadcast.docId(agencyId, tripId);
    _meta[id] = (agency: agencyId, trip: tripId);
    await _c.put(_p(id), body: {'agency_id': agencyId, 'trip_id': tripId, ...body}).timeout(_timeout);
  }

  /// Kimliği ve rehberi sunucu oturumdan alır; önceki sözü temizler.
  @override
  Future<void> goLive({required String agencyId, required String tripId, required String guideId, required String guideName}) =>
      _put(agencyId, tripId, {'live': true, 'guide_name': guideName, 'speaker_uid': null});

  @override
  Future<void> heartbeat(String agencyId, String tripId) => _put(agencyId, tripId, {'live': true});

  /// Sunucu söz ve istekleri de temizler.
  @override
  Future<void> end(String agencyId, String tripId) => _put(agencyId, tripId, {'live': false});

  // ---------------------------------------------------------------- söz istekleri

  Future<List<TelsizTalkRequest>> _requests(String id) async {
    final j = await _c.getMap('${_p(id)}/talk-requests').timeout(_timeout);
    return [
      for (final m in ApiClient.asList(j['items']))
        TelsizTalkRequest(uid: '${m['uid']}', name: '${m['name'] ?? ''}', requestedAt: toDateTime(m['requested_at'])),
    ];
  }

  @override
  Stream<List<TelsizTalkRequest>> watchRequests(String broadcastId) => _liveFor(
    broadcastId,
    () => _requests(broadcastId),
    (a, b) => a.map((r) => '${r.uid}|${r.name}').join(',') == b.map((r) => '${r.uid}|${r.name}').join(','),
  );

  @override
  Stream<bool> watchMyRequest(String broadcastId, String uid) => _liveFor(
    broadcastId,
    () async => (await _requests(broadcastId)).any((r) => r.uid == uid),
    (a, b) => a == b,
  );

  @override
  Future<void> requestTalk(String broadcastId, String uid, String name) =>
      _c.post('${_p(broadcastId)}/talk-requests', body: {'name': name}).timeout(_timeout);

  @override
  Future<void> deleteRequest(String broadcastId, String uid) =>
      _c.delete('${_p(broadcastId)}/talk-requests/$uid').timeout(_timeout);

  @override
  Future<void> clearRequests(String broadcastId) => _c.delete('${_p(broadcastId)}/talk-requests').timeout(_timeout);

  /// Sunucu söz verilen kişinin isteğini de siler.
  @override
  Future<void> grantTalk(String broadcastId, String uid, String name) async {
    final m = await _need(broadcastId);
    await _put(m.agency, m.trip, {'speaker_uid': uid, 'speaker_name': name});
  }

  @override
  Future<void> clearSpeaker(String broadcastId) async {
    final m = await _need(broadcastId);
    await _put(m.agency, m.trip, {'speaker_uid': null});
  }

  @override
  Future<void> releaseSpeaker(String broadcastId) async {
    try {
      await _c.post('${_p(broadcastId)}/release').timeout(_timeout);
    } on ApiException catch (e) {
      // Söz zaten alınmışsa yapılacak bir şey yok.
      if (e.statusCode != 403) rethrow;
    }
  }
}
