import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../../../core/backend/session_store.dart';
import '../models/arkadas_models.dart';
import 'friend_backend.dart';

/// [FriendBackend]'in PHP API uygulaması (`/v1/friend/*`, API_SOZLESME §P4.4). Sunucu yalnız opak
/// paketleri saklar; yetki (kim kimi okur), tek kullanımlık davet ve kuyruk sunucudadır.
///
/// Gelen kutusu (istekler, anahtar zarfları, mesajlar) tek bir yoklayıcıyla izlenir: `friend:<ben>`
/// kanalında olay gelince ve ayrıca [inboxEvery] aralıkla `GET /v1/friend/inbox` çekilir. Her
/// dinleyici ilk dinlemede mevcut kayıtları da alır (Firebase `onChildAdded` gibi). Konum
/// `friend_fix:<uid>` kanalıyla yenilenir; izin yoksa akışa hata düşer, dinleyen yeniden dener.
class ApiFriendBackend implements FriendBackend {
  ApiFriendBackend({ApiClient? client, RealtimeHub? hub, SessionStore? store, this.inboxEvery = const Duration(seconds: 30)})
    : _client = client,
      _hub = hub,
      _store = store;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final SessionStore? _store;
  final Duration inboxEvery;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;
  SessionStore get _s => _store ?? SessionStore.instance;

  static String _e(String s) => Uri.encodeComponent(s);

  @override
  bool get available => (_s.uid ?? '').isNotEmpty;

  @override
  String get uid => _s.uid ?? '';

  // ---------------------------------------------------------------- gelen kutusu yoklayıcısı

  final _listeners = <void Function(Map<String, dynamic>)>{};
  final _conn = StreamController<bool>.broadcast();
  StreamSubscription<RtEvent>? _rtSub;
  Timer? _timer;
  Map<String, dynamic>? _lastInbox;
  bool? _lastConn;
  bool _busy = false, _again = false;

  void _setConn(bool v) {
    if (_lastConn == v) return;
    _lastConn = v;
    _conn.add(v);
  }

  Future<void> _pull() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        if (!available) return;
        final j = await _c.getMap('/friend/inbox');
        _lastInbox = j;
        _setConn(true);
        for (final l in _listeners.toList()) {
          l(j);
        }
      } while (_again);
    } on ApiException catch (e) {
      if (e.isNetwork || (e.statusCode ?? 0) >= 500) _setConn(false);
      debugPrint('ARKADAS gelen kutusu: ${e.code}');
    } catch (e) {
      debugPrint('ARKADAS gelen kutusu: $e');
    } finally {
      _busy = false;
    }
  }

  void _addListener(void Function(Map<String, dynamic>) l) {
    _listeners.add(l);
    final last = _lastInbox;
    if (last != null) l(last);
    if (_rtSub == null && available) {
      _rtSub = _rt.watch('friend:$uid').listen((_) => _pull());
      _timer = Timer.periodic(inboxEvery, (_) => _pull());
    }
    unawaited(_pull());
  }

  void _removeListener(void Function(Map<String, dynamic>) l) {
    _listeners.remove(l);
    if (_listeners.isEmpty && !_conn.hasListener) _stopPolling();
  }

  void _stopPolling() {
    _rtSub?.cancel();
    _rtSub = null;
    _timer?.cancel();
    _timer = null;
  }

  /// Gelen kutusundaki bir bölümü olay akışına çevirir; [key] tekrarları eler.
  Stream<T> _inboxStream<T>(String section, T? Function(Map<String, dynamic>) map, String Function(T) key) {
    late StreamController<T> c;
    final seen = <String>{};
    void onInbox(Map<String, dynamic> j) {
      for (final raw in ApiClient.asList(j[section])) {
        final v = map(raw);
        if (v == null || !seen.add(key(v))) continue;
        if (!c.isClosed) c.add(v);
      }
    }

    c = StreamController<T>(onListen: () => _addListener(onInbox), onCancel: () => _removeListener(onInbox));
    return c.stream;
  }

  @override
  Stream<bool> get connected {
    late StreamController<bool> c;
    StreamSubscription<bool>? sub;
    void noop(Map<String, dynamic> _) {}
    c = StreamController<bool>(
      onListen: () {
        final v = _lastConn;
        if (v != null) c.add(v);
        sub = _conn.stream.listen(c.add);
        _addListener(noop);
      },
      onCancel: () async {
        await sub?.cancel();
        _removeListener(noop);
      },
    );
    return c.stream;
  }

  @override
  Stream<BackendRequest> watchRequests() => _inboxStream<BackendRequest>(
    'requests',
    (r) => BackendRequest(
      requesterUid: '${r['requester_uid'] ?? ''}',
      name: '${r['name'] ?? ''}',
      pub: '${r['pub'] ?? ''}',
      inviteId: '${r['invite_id'] ?? ''}',
      secret: '${r['secret'] ?? ''}',
    ),
    (r) => '${r.requesterUid}|${r.inviteId}',
  );

  /// Anahtar eklenince ya da değişince (aynı gönderenden yeni paket) gelir.
  @override
  Stream<({String fromUid, String packet})> watchKeys() => _inboxStream<({String fromUid, String packet})>(
    'keys',
    (r) => r['p'] is String ? (fromUid: '${r['from_uid'] ?? ''}', packet: r['p'] as String) : null,
    (k) => '${k.fromUid}|${k.packet}',
  );

  @override
  Stream<BackendMessage> watchMessages() => _inboxStream<BackendMessage>(
    'msgs',
    (r) => r['p'] is String ? BackendMessage('${r['id'] ?? ''}', '${r['from_uid'] ?? ''}', r['p'] as String) : null,
    (m) => m.id,
  );

  // ---------------------------------------------------------------- konum

  @override
  Future<void> publishFix(String packetB64) async {
    await _c.put('/friend/fixes/${_e(uid)}', body: {'p': packetB64});
  }

  @override
  Future<void> clearFix() async {
    await _c.delete('/friend/fixes/${_e(uid)}');
  }

  @override
  Stream<String> watchFix(String friendUid) => _rt
      .refreshing<String>(['friend_fix:$friendUid'], () async {
        try {
          return '${(await _c.getMap('/friend/fixes/${_e(friendUid)}'))['p'] ?? ''}';
        } on ApiException catch (e) {
          if (e.isNotFound) return '';
          rethrow;
        }
      })
      .where((s) => s.isNotEmpty);

  // ---------------------------------------------------------------- davet ve istek

  @override
  Future<void> publishInvite(FriendInvite invite, {required String name, required String pubB64}) async {
    await _c.post(
      '/friend/invites',
      body: {
        'invite_id': invite.id,
        'secret': invite.secret,
        'expires_at': invite.expiresAt.millisecondsSinceEpoch,
        if (invite.code != null) 'code': invite.code,
        if (invite.code != null) 'name': name.isEmpty ? '-' : (name.length > 60 ? name.substring(0, 60) : name),
        if (invite.code != null) 'pub': pubB64,
      },
    );
  }

  @override
  Future<void> deleteInvite(FriendInvite invite) async {
    try {
      await _c.delete('/friend/invites/${_e(invite.id)}');
    } on ApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  @override
  Future<FriendQr?> lookupCode(String code) async {
    final c = code.trim().toUpperCase();
    if (!RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(c)) return null;
    try {
      final v = await _c.getMap('/friend/codes/${_e(c)}');
      final exp = DateTime.fromMillisecondsSinceEpoch((v['expires_at'] as num).toInt());
      if (DateTime.now().isAfter(exp)) return null;
      return FriendQr(
        uid: '${v['owner']}',
        name: '${v['name'] ?? ''}',
        pub: unb64u('${v['pub']}'),
        inviteId: '${v['invite']}',
        secret: '${v['secret'] ?? ''}',
        expiresAt: exp,
      );
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> sendRequest({
    required String ownerUid,
    required String inviteId,
    required String secret,
    required String name,
    required String pubB64,
    required String keyPacketB64,
  }) async {
    await _c.post(
      '/friend/requests',
      body: {
        'owner_uid': ownerUid,
        'invite_id': inviteId,
        'secret': secret,
        'name': name.length > 60 ? name.substring(0, 60) : name,
        'pub': pubB64,
        'key_packet': keyPacketB64,
      },
    );
  }

  @override
  Future<void> acceptRequest({required String requesterUid, required String keyPacketB64}) async {
    await _c.post('/friend/requests/${_e(requesterUid)}/accept', body: {'key_packet': keyPacketB64});
  }

  @override
  Future<void> rejectRequest(String requesterUid) async {
    try {
      await _c.delete('/friend/requests/${_e(requesterUid)}');
    } on ApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  // ---------------------------------------------------------------- anahtar ve mesaj

  @override
  Future<void> putKey(String toUid, String keyPacketB64) async {
    await _c.put('/friend/keys/${_e(toUid)}', body: {'p': keyPacketB64});
  }

  @override
  Future<void> sendMessage(String toUid, String packetB64, {bool unfriend = false}) async {
    await _c.post('/friend/msgs', body: {'to': toUid, 'p': packetB64, if (unfriend) 'u': true});
  }

  @override
  Future<void> removeFriend(String friendUid, {String? packetB64}) async {
    if (packetB64 != null) {
      try {
        await sendMessage(friendUid, packetB64, unfriend: true);
      } catch (e) {
        debugPrint('ARKADAS ayrılma bildirimi: $e');
      }
    }
    await _c.delete('/friend/links/${_e(friendUid)}');
  }

  @override
  Future<void> deleteMessage(String id) async {
    try {
      await _c.delete('/friend/msgs/${_e(id)}');
    } on ApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }
}
