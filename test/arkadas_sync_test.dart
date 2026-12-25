import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/arkadas_takibi/crypto/friend_crypto.dart';
import 'package:umrerehberim/features/arkadas_takibi/data/friend_backend.dart';
import 'package:umrerehberim/features/arkadas_takibi/data/friend_vault.dart';
import 'package:umrerehberim/features/arkadas_takibi/engine/friend_engine.dart';
import 'package:umrerehberim/features/arkadas_takibi/models/arkadas_models.dart';
import 'package:umrerehberim/features/arkadas_takibi/sync/friend_sync.dart';

/// Kural mantığını taklit eden bellek içi sunucu (asıl kurallar emülatörde test edilir:
/// tool/rules-test/arkadas_rules.test.mjs). Burada yalnız eşitleme akışı doğrulanır.
class FakeServer {
  final invites = <String, Map<String, Map<String, Object?>>>{};
  final codes = <String, Map<String, Object?>>{};
  final requests = <String, Map<String, Map<String, Object?>>>{};
  final links = <String, Set<String>>{};
  final keys = <String, Map<String, String>>{};
  final fixes = <String, String>{};
  final msgs = <String, Map<String, (String, String)>>{};
  final _changes = StreamController<void>.broadcast();
  int _msgId = 0;
  void changed() => _changes.add(null);

  bool linked(String owner, String friend) => links[owner]?.contains(friend) ?? false;
}

class PermissionError implements Exception {
  @override
  String toString() => 'PERMISSION_DENIED';
}

class FakeBackend implements FriendBackend {
  FakeBackend(this.s, this.uid);
  final FakeServer s;
  @override
  final String uid;
  final _conn = StreamController<bool>.broadcast();
  bool isOnline = false;

  void setOnline(bool v) {
    isOnline = v;
    _conn.add(v);
  }

  void _need() {
    if (!isOnline) throw StateError('çevrimdışı');
  }

  @override
  bool get available => true;
  @override
  Stream<bool> get connected => _conn.stream;

  @override
  Future<void> publishFix(String p) async {
    _need();
    s.fixes[uid] = p;
    s.changed();
  }

  @override
  Future<void> clearFix() async {
    _need();
    s.fixes.remove(uid);
    s.changed();
  }

  /// Okuma yetkisi: sahibi bizi bağlantı olarak eklemiş olmalı.
  @override
  Stream<String> watchFix(String friendUid) => _poll(() {
        if (!isOnline || !s.linked(friendUid, uid)) return const <String>[];
        final f = s.fixes[friendUid];
        return f == null ? const <String>[] : [f];
      });

  Stream<T> _poll<T>(List<T> Function() read) {
    late StreamController<T> c;
    StreamSubscription<void>? sub;
    final seen = <Object>{};
    void emit() {
      for (final v in read()) {
        if (seen.add(v as Object)) c.add(v);
      }
    }

    c = StreamController<T>(onListen: () {
      sub = s._changes.stream.listen((_) => emit());
      emit();
    }, onCancel: () => sub?.cancel());
    return c.stream;
  }

  @override
  Future<void> publishInvite(FriendInvite inv, {required String name, required String pubB64}) async {
    _need();
    final mine = s.invites.putIfAbsent(uid, () => {});
    if (mine.containsKey(inv.id)) throw PermissionError();
    mine[inv.id] = {'secret': inv.secret, 'exp': inv.expiresAt};
    if (inv.code != null) {
      s.codes[inv.code!] = {'owner': uid, 'invite': inv.id, 'exp': inv.expiresAt, 'name': name, 'pub': pubB64, 'secret': inv.secret};
    }
  }

  @override
  Future<void> deleteInvite(FriendInvite inv) async {
    s.invites[uid]?.remove(inv.id);
    if (inv.code != null) s.codes.remove(inv.code);
  }

  @override
  Future<FriendQr?> lookupCode(String code) async {
    _need();
    final c = s.codes[code];
    if (c == null) return null;
    return FriendQr(
      uid: c['owner'] as String,
      name: c['name'] as String,
      pub: unb64u(c['pub'] as String),
      inviteId: c['invite'] as String,
      secret: c['secret'] as String,
      expiresAt: c['exp'] as DateTime,
    );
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
    _need();
    final inv = s.invites[ownerUid]?[inviteId];
    if (inv == null || inv['secret'] != secret || inv['used'] != null) throw PermissionError();
    inv['used'] = uid;
    s.requests.putIfAbsent(ownerUid, () => {})[uid] = {'invite': inviteId, 'secret': secret, 'name': name, 'pub': pubB64};
    s.links.putIfAbsent(uid, () => {}).add(ownerUid);
    s.keys.putIfAbsent(ownerUid, () => {})[uid] = keyPacketB64;
    s.changed();
  }

  @override
  Future<void> acceptRequest({required String requesterUid, required String keyPacketB64}) async {
    _need();
    s.links.putIfAbsent(uid, () => {}).add(requesterUid);
    s.keys.putIfAbsent(requesterUid, () => {})[uid] = keyPacketB64;
    s.requests[uid]?.remove(requesterUid);
    s.changed();
  }

  @override
  Future<void> rejectRequest(String requesterUid) async {
    _need();
    s.requests[uid]?.remove(requesterUid);
  }

  @override
  Future<void> putKey(String toUid, String p) async {
    _need();
    s.links.putIfAbsent(uid, () => {}).add(toUid);
    s.keys.putIfAbsent(toUid, () => {})[uid] = p;
    s.changed();
  }

  @override
  Future<void> sendMessage(String toUid, String p, {bool unfriend = false}) async {
    _need();
    if (!s.linked(uid, toUid)) throw PermissionError();
    s.msgs.putIfAbsent(toUid, () => {})['m${s._msgId++}'] = (uid, p);
    s.changed();
  }

  @override
  Future<void> removeFriend(String friendUid, {String? packetB64}) async {
    _need();
    if (packetB64 != null) {
      try {
        await sendMessage(friendUid, packetB64);
      } catch (_) {}
    }
    s.links[uid]?.remove(friendUid);
    s.links[friendUid]?.remove(uid);
    s.keys[friendUid]?.remove(uid);
    s.keys[uid]?.remove(friendUid);
    s.changed();
  }

  @override
  Stream<BackendRequest> watchRequests() => _poll(() => [
        for (final e in (s.requests[uid] ?? const <String, Map<String, Object?>>{}).entries)
          BackendRequest(
            requesterUid: e.key,
            name: e.value['name'] as String,
            pub: e.value['pub'] as String,
            inviteId: e.value['invite'] as String,
            secret: e.value['secret'] as String,
          ),
      ]).distinct((a, b) => a.requesterUid == b.requesterUid);

  @override
  Stream<({String fromUid, String packet})> watchKeys() => _poll(() => [
        for (final e in (s.keys[uid] ?? const <String, String>{}).entries) (fromUid: e.key, packet: e.value),
      ]);

  @override
  Stream<BackendMessage> watchMessages() => _poll(() => [
        for (final e in (s.msgs[uid] ?? const <String, (String, String)>{}).entries) BackendMessage(e.key, e.value.$1, e.value.$2),
      ]);

  @override
  Future<void> deleteMessage(String id) async => s.msgs[uid]?.remove(id);
}

Future<void> settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

class Node {
  Node(this.engine, this.backend, this.sync);
  final FriendEngine engine;
  final FakeBackend backend;
  final FriendSync sync;
}

Future<Node> node(FakeServer s, String uid, String name, {bool online = true}) async {
  final e = FriendEngine(storage: MemoryFriendVaultStorage());
  await e.load();
  e.setIdentityInfo(uid: uid, name: name);
  final b = FakeBackend(s, uid);
  final sync = FriendSync(e, b)..start();
  // Motor kuyruğa iş ekledikçe (sağlayıcıdaki gibi) eşitle.
  e.addListener(() {
    if (e.outbox.isNotEmpty) unawaited(sync.syncNow());
    sync.syncFixWatchers();
  });
  if (online) b.setOnline(true);
  await settle();
  return Node(e, b, sync);
}

void main() {
  test('yalnız internet: kodla ekleme, onay, konum sunucudan gelir', () async {
    final s = FakeServer();
    final a = await node(s, 'ua', 'Ali');
    final b = await node(s, 'ub', 'Banu');

    final inv = a.engine.createInvite(withCode: true);
    await a.backend.publishInvite(inv, name: 'Ali', pubB64: a.engine.myId);
    final qr = await b.backend.lookupCode(inv.code!);
    expect(await b.engine.startRequest(qr!), isNull);
    await settle();
    expect(a.engine.requests.containsKey(b.engine.myId), isTrue, reason: 'istek sunucudan geldi');
    expect(s.invites['ua']![inv.id]!['used'], 'ub', reason: 'davet tek kullanımlık işaretlendi');

    await a.engine.acceptRequest(b.engine.myId);
    await settle();
    expect(b.engine.friends[a.engine.myId]!.status, FriendStatus.active);
    expect(a.engine.friends[b.engine.myId]!.senderKeys, isNotEmpty, reason: 'B anahtarı friend_keys ile geldi');

    await a.sync.publishOwn(await a.engine.makeOwnFix(const FixPlain(lat: 21.42, lon: 39.82)), force: true);
    await settle();
    final fx = b.engine.friends[a.engine.myId]!.lastFix!;
    expect(fx.source, FixSource.internet);
    expect(fx.lat, closeTo(21.42, 1e-6));
    expect(s.fixes['ua'], isNot(contains('21.42')), reason: 'sunucu açık konum görmez');

    // B'den A'ya da.
    await b.sync.publishOwn(await b.engine.makeOwnFix(const FixPlain(lat: 21.43, lon: 39.83)), force: true);
    await settle();
    expect(a.engine.friends[b.engine.myId]!.lastFix!.lat, closeTo(21.43, 1e-6));
  });

  test('çevrimdışı kurulan arkadaşlık, internet gelince sunucuya da kurulur', () async {
    final s = FakeServer();
    final a = await node(s, 'ua', 'Ali', online: false);
    final b = await node(s, 'ub', 'Banu', online: false);

    // Yüz yüze QR + Bluetooth (sunucusuz).
    await b.engine.startRequest(a.engine.qrFor(a.engine.createInvite()));
    for (final p in b.engine.relay.selectFor('x', maxBytes: 100000)) {
      await a.engine.ingest(p, FixSource.bluetooth);
    }
    await a.engine.acceptRequest(b.engine.myId);
    for (final p in a.engine.relay.selectFor('y', maxBytes: 100000)) {
      await b.engine.ingest(p, FixSource.bluetooth);
    }
    expect(b.engine.friends[a.engine.myId]!.status, FriendStatus.active);
    expect(s.links, isEmpty, reason: 'henüz sunucuda bağlantı yok');

    // Son konumlar internet yokken üretildi.
    await a.sync.publishOwn(await a.engine.makeOwnFix(const FixPlain(lat: 21.5, lon: 39.9)));
    expect(s.fixes, isEmpty);

    // İnternet geldi: kuyruk + son konum otomatik gider.
    a.backend.setOnline(true);
    b.backend.setOnline(true);
    await settle();
    expect(s.linked('ua', 'ub') && s.linked('ub', 'ua'), isTrue);
    expect(s.fixes.containsKey('ua'), isTrue, reason: 'bağlanınca son konum yayınlandı');
    expect(b.engine.friends[a.engine.myId]!.lastFix!.lat, closeTo(21.5, 1e-6));
    expect(a.engine.outbox, isEmpty);
  });

  test('bağlantı kopunca konum bekler, gelince gider; arkadaş çıkarılınca okuma kapanır', () async {
    final s = FakeServer();
    final a = await node(s, 'ua', 'Ali');
    final b = await node(s, 'ub', 'Banu');
    final inv = a.engine.createInvite(withCode: true);
    await a.backend.publishInvite(inv, name: 'Ali', pubB64: a.engine.myId);
    await b.engine.startRequest((await b.backend.lookupCode(inv.code!))!);
    await settle();
    await a.engine.acceptRequest(b.engine.myId);
    await settle();

    a.backend.setOnline(false);
    await settle();
    expect(a.sync.online, isFalse);
    await Future<void>.delayed(const Duration(seconds: 1));
    await a.sync.publishOwn(await a.engine.makeOwnFix(const FixPlain(lat: 1, lon: 2)), force: true);
    expect(s.fixes['ua'], isNull);
    a.backend.setOnline(true);
    await settle();
    expect(b.engine.friends[a.engine.myId]!.lastFix!.lat, closeTo(1, 1e-6));

    // A, B'yi çıkarır: B'ye bildirim gider, sunucudaki bağlantılar silinir.
    await a.engine.removeFriend(b.engine.myId);
    await settle();
    expect(b.engine.friends.containsKey(a.engine.myId), isFalse);
    expect(s.linked('ua', 'ub') || s.linked('ub', 'ua'), isFalse);
    await Future<void>.delayed(const Duration(seconds: 1));
    await a.sync.publishOwn(await a.engine.makeOwnFix(const FixPlain(lat: 5, lon: 5)), force: true);
    await settle();
    expect(b.engine.friends, isEmpty);
  });

  test('kullanılmış koda ikinci istek sunucu kuralıyla reddedilir; davet süresince yeniden denenir', () async {
    final s = FakeServer();
    final a = await node(s, 'ua', 'Ali');
    final b = await node(s, 'ub', 'Banu');
    final c = await node(s, 'uc', 'Cem');
    final inv = a.engine.createInvite(withCode: true);
    await a.backend.publishInvite(inv, name: 'Ali', pubB64: a.engine.myId);
    final qr = (await b.backend.lookupCode(inv.code!))!;
    await b.engine.startRequest(qr);
    await settle();
    await c.engine.startRequest(qr);
    await settle();
    // İzin reddi istek için davet süresi dolana kadar geçici sayılır (davet sahibi çevrimdışıyken
    // davet sunucuda henüz olmayabilir); sonra kuyruktan düşer.
    expect(c.engine.outbox.single.kind, 'request');
    expect(a.engine.requests.keys, [b.engine.myId]);
    expect(FriendCrypto.periodOf(0), 0);
  });
}
