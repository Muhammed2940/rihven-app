import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/friend_backend.dart';
import '../engine/friend_engine.dart';
import '../models/arkadas_models.dart';

/// Motor ile sunucu arasındaki eşitleme (Flutter eklentisi kullanmaz, testlenebilir).
///
/// - Bağlantı [FriendBackend.connected] ile izlenir; bağlanınca ([syncNow]) kalıcı kuyruk
///   (istek, onay, anahtar zarfı, mesaj, ayrılma) sırayla gönderilir, çevrimdışı oluşturulan
///   davetler yayınlanır ve son konum yazılır.
/// - Gelen istek, anahtar, mesaj ve arkadaş konumları motora aynı yoldan (paket) girer;
///   Bluetooth/yerel ağdan da gelmişse tekrar işlenmez.
/// - Sunucuya konum en çok [minPublishGap] aralıkla yazılır.
class FriendSync {
  FriendSync(this.engine, this.backend, {this.onChanged});

  final FriendEngine engine;
  final FriendBackend backend;
  final VoidCallback? onChanged;

  static const minPublishGap = Duration(seconds: 10);

  /// Ağ çağrıları takılmasın (RTDB bağlantı yokken yazıyı sonsuza dek bekletebilir).
  static const callTimeout = Duration(seconds: 15);

  bool _online = false;
  bool get online => _online && backend.available;

  StreamSubscription<bool>? _connSub;
  final List<StreamSubscription<Object?>> _subs = [];
  final Map<String, StreamSubscription<String>> _fixSubs = {};
  final Map<String, Timer> _fixRetry = {};
  bool _started = false;

  /// İsteği beklerken gelen anahtar zarfları: istek gelince yeniden işlenir.
  final Map<String, String> _pendingKeys = {};

  Uint8List? _lastOwn;
  DateTime? _lastPublish;
  bool _syncing = false;
  bool _again = false;

  void start() {
    if (_started || !backend.available) return;
    _started = true;
    _connSub = backend.connected.listen((c) {
      final was = _online;
      _online = c;
      onChanged?.call();
      if (c && !was) unawaited(syncNow());
    });
    _subs
      ..add(backend.watchRequests().listen((r) {
        final ok = engine.ingestOnlineRequest(
          requesterUid: r.requesterUid,
          name: r.name,
          pubB64: r.pub,
          inviteId: r.inviteId,
          secret: r.secret,
        );
        // Geçersiz ya da zaten (Bluetooth ile) sonuçlanmış istek sunucuda kalmasın.
        if (!ok) unawaited(backend.rejectRequest(r.requesterUid).timeout(callTimeout).catchError((_) {}));
        // Zarf istekten önce geldiyse şimdi çözülebilir.
        final k = _pendingKeys.remove(r.requesterUid);
        if (k != null) unawaited(_ingest(k, force: true));
      }))
      ..add(backend.watchKeys().listen((k) {
        _pendingKeys[k.fromUid] = k.packet;
        while (_pendingKeys.length > 50) {
          _pendingKeys.remove(_pendingKeys.keys.first);
        }
        unawaited(_ingest(k.packet));
      }))
      ..add(backend.watchMessages().listen((m) async {
        await _ingest(m.packet);
        try {
          await backend.deleteMessage(m.id).timeout(callTimeout);
        } catch (_) {}
      }));
    syncFixWatchers();
  }

  Future<void> stop() async {
    _started = false;
    await _connSub?.cancel();
    _connSub = null;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    for (final s in _fixSubs.values) {
      await s.cancel();
    }
    _fixSubs.clear();
    for (final t in _fixRetry.values) {
      t.cancel();
    }
    _fixRetry.clear();
    _pendingKeys.clear();
    _online = false;
  }

  /// Arkadaşların sunucudaki konumlarını dinle (yalnız etkin ve çevrimiçi kimliği olanlar).
  void syncFixWatchers() {
    if (!_started) return;
    final want = {
      for (final f in engine.friends.values)
        if (f.status == FriendStatus.active && f.uid.isNotEmpty) f.uid,
    };
    for (final uid in _fixSubs.keys.where((u) => !want.contains(u)).toList()) {
      _fixSubs.remove(uid)?.cancel();
      _fixRetry.remove(uid)?.cancel();
    }
    for (final uid in want) {
      if (_fixSubs.containsKey(uid) || _fixRetry.containsKey(uid)) continue;
      _fixSubs[uid] = backend.watchFix(uid).listen(
        (b) => _ingest(b),
        // Karşı taraf bizi sunucuda henüz eklememişse izin hatası gelir ve dinleyici kapanır:
        // ölü abonelik tutulmaz, bir süre sonra yeniden denenir.
        onError: (Object e) => _retryFix(uid),
        onDone: () => _retryFix(uid),
        cancelOnError: true,
      );
    }
  }

  void _retryFix(String uid) {
    _fixSubs.remove(uid);
    if (!_started) return;
    _fixRetry[uid]?.cancel();
    _fixRetry[uid] = Timer(const Duration(seconds: 30), () {
      _fixRetry.remove(uid);
      syncFixWatchers();
    });
  }

  Future<void> _ingest(String b64, {bool force = false}) async {
    try {
      await engine.ingest(Uint8List.fromList(base64.decode(b64)), FixSource.internet, force: force);
    } catch (_) {}
  }

  /// Kendi son konum paketimizi sunucuya yazar (bağlı değilse bağlanınca yazılır).
  Future<void> publishOwn(Uint8List packet, {bool force = false}) async {
    _lastOwn = packet;
    if (!online) return;
    final now = DateTime.now();
    if (!force && _lastPublish != null && now.difference(_lastPublish!) < minPublishGap) return;
    _lastPublish = now;
    try {
      await backend.publishFix(base64.encode(packet)).timeout(callTimeout);
    } catch (e) {
      debugPrint('ARKADAS konum yayını: $e');
    }
  }

  Future<void> clearOwn() async {
    _lastOwn = null;
    if (!online) return;
    try {
      await backend.clearFix().timeout(callTimeout);
    } catch (_) {}
  }

  /// Kuyruğu boşaltır. Çalışırken yeni iş gelirse bir tur daha döner.
  Future<void> syncNow() async {
    if (!online) return;
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _again = false;
        engine.compactOutbox();
        for (final o in List.of(engine.outbox)) {
          if (!online) break;
          try {
            await _deliver(o).timeout(callTimeout);
            engine.outboxDone(o.id);
          } catch (e) {
            debugPrint('ARKADAS kuyruk (${o.kind}): $e');
            if (_permanent(o, e)) engine.outboxDone(o.id);
          }
        }
        // Çevrimdışıyken oluşturulan geçerli davetler (zaten varsa kural reddeder, sorun değil).
        for (final inv in engine.invites.values.where((i) => i.isValid() && i.code == null).toList()) {
          try {
            await backend.publishInvite(inv, name: engine.myName, pubB64: engine.myId).timeout(callTimeout);
          } catch (_) {}
        }
        final own = _lastOwn;
        if (own != null) await publishOwn(own, force: true);
        syncFixWatchers();
      } while (_again && online);
    } finally {
      _syncing = false;
    }
  }

  /// Kalıcı ret mi? Zaman aşımı ve ağ hatası geçicidir. İzin reddi çoğu işte kalıcıdır,
  /// ama istek için değil: davet sahibi çevrimdışıyken davet sunucuda henüz yoktur; davet
  /// süresi dolana kadar yeniden denenir.
  bool _permanent(OutboxItem o, Object e) {
    if (e is TimeoutException) return false;
    final msg = '$e'.toLowerCase();
    if (!msg.contains('permission')) return false;
    if (backend.uid.isEmpty) return false; // oturum geçici olarak yok
    // Anahtar: karşı taraf henüz bağlantısını yazmadıysa reddedilir; arkadaşlık sürdükçe beklet.
    if (o.kind == 'key') return !engine.friends.values.any((f) => f.uid == o.toUid);
    if (o.kind == 'request') {
      final exp = (o.data['exp'] as num?)?.toInt() ?? 0;
      return DateTime.now().millisecondsSinceEpoch > exp;
    }
    return true;
  }

  Future<void> _deliver(OutboxItem o) async {
    final d = o.data;
    switch (o.kind) {
      case 'request':
        await backend.sendRequest(
          ownerUid: o.toUid,
          inviteId: '${d['invite']}',
          secret: '${d['secret']}',
          name: '${d['name']}',
          pubB64: '${d['pub']}',
          keyPacketB64: '${d['key']}',
        );
      case 'accept':
        await backend.acceptRequest(requesterUid: o.toUid, keyPacketB64: '${d['p']}');
      case 'reject':
        await backend.rejectRequest(o.toUid);
      case 'key':
        await backend.putKey(o.toUid, '${d['p']}');
      case 'msg':
        await backend.sendMessage(o.toUid, '${d['p']}');
      case 'unfriend':
        await backend.removeFriend(o.toUid, packetB64: d['p'] as String?);
    }
  }
}
