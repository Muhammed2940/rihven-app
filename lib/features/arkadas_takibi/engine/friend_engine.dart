import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../crypto/friend_crypto.dart';
import '../data/friend_vault.dart';
import '../mesh/relay_store.dart';
import '../models/arkadas_models.dart';
import '../protocol/friend_messages.dart';
import '../protocol/friend_packet.dart';

/// SOS katmanının motora bağlandığı yer: SOS ve alındı paketleri ona gider.
typedef SosPacketHandler = Future<void> Function(Uint8List packet, FixSource source);

/// Motorun üst katmana bildirdiği olaylar.
sealed class FriendEvent {
  const FriendEvent();
}

class FixUpdated extends FriendEvent {
  final String friendId;
  const FixUpdated(this.friendId);
}

class RequestReceived extends FriendEvent {
  final IncomingRequest request;
  const RequestReceived(this.request);
}

class RequestAccepted extends FriendEvent {
  final String friendId;
  const RequestAccepted(this.friendId);
}

class FriendRemoved extends FriendEvent {
  final String friendId;
  final String name;
  final bool byThem;
  const FriendRemoved(this.friendId, this.name, {required this.byThem});
}

class MeetingReceived extends FriendEvent {
  final String friendId;
  final MeetingPoint? point;
  const MeetingReceived(this.friendId, this.point);
}

/// Sunucuya gidecek iş (internet gelince gönderilir; o zamana kadar kalıcı kuyrukta bekler).
class OutboxItem {
  /// request | accept | reject | key | msg | unfriend
  final String kind;
  final String toUid;
  final Map<String, Object?> data;
  final String id;
  OutboxItem(this.kind, this.toUid, this.data, {String? id}) : id = id ?? b64u(FriendCrypto.randomBytes(12));

  Map<String, Object?> toJson() => {'k': kind, 'to': toUid, 'd': data, 'id': id};
  static OutboxItem? fromJson(Object? j) {
    if (j is! Map || j['k'] is! String || j['to'] is! String) return null;
    return OutboxItem(j['k'] as String, j['to'] as String, Map<String, Object?>.from(j['d'] as Map? ?? {}),
        id: j['id'] as String?);
  }
}

/// Arkadaş Konum Takibi çekirdeği. Ağdan bağımsızdır: paket üretir ve işler; taşıma
/// (internet, Bluetooth, yerel ağ) üst katmandadır. Tüm gizli durum [FriendVaultStorage]'da.
class FriendEngine extends ChangeNotifier {
  FriendEngine({FriendVaultStorage? storage, DateTime Function()? clock, RelayStore? relay})
      : _storage = storage ?? SecureFriendVaultStorage(),
        _now = clock ?? DateTime.now,
        relay = relay ?? RelayStore(clock: clock),
        _guard = ReplayGuard(clock: clock);

  final FriendVaultStorage _storage;
  final DateTime Function() _now;
  final RelayStore relay;
  final ReplayGuard _guard;

  late IdentityKeys identity;
  late SigningKeys signing;
  late SenderKeyMaterial _myKey;

  /// SOS katmanı ([SosMesh]) kendini buraya bağlar.
  SosPacketHandler? sosHandler;

  /// İnternetsiz sohbet katmanı (`lib/features/mesajlar/mesh/mesh_chat.dart`) kendini buraya bağlar.
  SosPacketHandler? chatHandler;

  /// Kasa okunamadı (cihaz anahtarı bozuk olabilir): veri üzerine yazılmaz.
  bool vaultError = false;
  int _seq = 0;
  int _lastTs = 0;

  String myUid = '';
  String myName = '';

  final Map<String, Friend> friends = {};
  final Map<String, IncomingRequest> requests = {};
  final Map<String, FriendInvite> invites = {};
  final Map<String, FriendGroup> groups = {};
  final Map<String, MeetingPoint> meetings = {};
  final List<OutboxItem> outbox = [];
  SharingSettings sharing = SharingSettings.initial;
  Map<String, Object?> prefs = {};

  final _events = StreamController<FriendEvent>.broadcast();
  Stream<FriendEvent> get events => _events.stream;

  bool _loaded = false;
  bool get loaded => _loaded;
  Timer? _saveTimer;

  DateTime get now => _now();
  int get _nowSec => _now().millisecondsSinceEpoch ~/ 1000;

  String get myId => b64u(identity.pub);
  int get myEpoch => _myKey.epoch;

  // ---------------------------------------------------------------- kalıcılık

  Future<void> load() async {
    if (_loaded) return;
    Map<String, dynamic>? j;
    vaultError = false;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final raw = await _storage.read();
        if (raw != null && raw.isNotEmpty) j = jsonDecode(raw) as Map<String, dynamic>;
        vaultError = false;
        break;
      } catch (e) {
        // "Kayıt yok" değil, okuma hatası: eski kasanın üzerine yazılmasın.
        debugPrint('ARKADAS kasa okunamadı ($attempt): $e');
        vaultError = true;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    if (j != null && j['seed'] is String) {
      identity = await FriendCrypto.identityFromSeed(unb64u(j['seed'] as String));
      _myKey = await FriendCrypto.senderKey((j['ep'] as num).toInt(), unb64u(j['key'] as String));
      _seq = (j['seq'] as num?)?.toInt() ?? 0;
      _lastTs = (j['ts'] as num?)?.toInt() ?? 0;
      for (final f in (j['friends'] as List? ?? const [])) {
        final v = Friend.fromJson(f);
        if (v != null) friends[v.id] = v;
      }
      for (final r in (j['requests'] as List? ?? const [])) {
        final v = IncomingRequest.fromJson(r);
        if (v != null) requests[v.id] = v;
      }
      for (final i in (j['invites'] as List? ?? const [])) {
        final v = FriendInvite.fromJson(i);
        if (v != null) invites[v.id] = v;
      }
      for (final g in (j['groups'] as List? ?? const [])) {
        final v = FriendGroup.fromJson(g);
        if (v != null) groups[v.id] = v;
      }
      for (final m in (j['meetings'] as List? ?? const [])) {
        final v = MeetingPoint.fromJson(m);
        if (v != null) meetings[v.fromId] = v;
      }
      for (final o in (j['outbox'] as List? ?? const [])) {
        final v = OutboxItem.fromJson(o);
        if (v != null) outbox.add(v);
      }
      sharing = SharingSettings.fromJson(j['sharing']);
      prefs = Map<String, Object?>.from(j['prefs'] as Map? ?? {});
      final g = j['guard'];
      if (g is Map<String, dynamic>) _guard.loadJson(g);
    } else {
      identity = await FriendCrypto.newIdentity();
      _myKey = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      prefs['signShared'] = true; // yeni kimlik: zarflar zaten imza anahtarını taşır
      await _saveNow();
    }
    signing = await FriendCrypto.signingKeys(identity);
    _loaded = true;
    _cleanup();
    notifyListeners();
  }

  Map<String, Object?> _toJson() => {
        'v': 1,
        'seed': b64u(identity.seed),
        'ep': _myKey.epoch,
        'key': b64u(_myKey.raw),
        'seq': _seq,
        'ts': _lastTs,
        'friends': friends.values.map((f) => f.toJson()).toList(),
        'requests': requests.values.map((r) => r.toJson()).toList(),
        'invites': invites.values.map((i) => i.toJson()).toList(),
        'groups': groups.values.map((g) => g.toJson()).toList(),
        'meetings': meetings.values.map((m) => m.toJson()).toList(),
        'outbox': outbox.map((o) => o.toJson()).toList(),
        'sharing': sharing.toJson(),
        'prefs': prefs,
        'guard': _guard.toJson(),
      };

  Future<void> _saveNow() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (vaultError) return; // okunamayan kasanın üzerine yazma
    try {
      await _storage.write(jsonEncode(_toJson()));
    } catch (e) {
      debugPrint('ARKADAS kasa yazılamadı: $e');
    }
  }

  void _changed({bool saveSoon = true}) {
    if (saveSoon) {
      _saveTimer ??= Timer(const Duration(seconds: 2), _saveNow);
    }
    notifyListeners();
  }

  Future<void> flush() => _saveNow();

  /// Tüm arkadaşlık verisini ve anahtarları siler (hesaptan çıkış / sıfırlama).
  Future<void> wipe() async {
    _saveTimer?.cancel();
    await _storage.wipe();
    friends.clear();
    requests.clear();
    invites.clear();
    groups.clear();
    meetings.clear();
    outbox.clear();
    relay.clear();
    sharing = SharingSettings.initial;
    prefs = {};
    _guard.clear();
    _seq = 0;
    _lastTs = 0;
    _senderCache.clear();
    _pairCache.clear();
    _reqTags.clear();
    _recentIds.clear();
    vaultError = false;
    _loaded = false;
    _invalidate();
    await load();
  }

  void _cleanup() {
    final n = _now();
    invites.removeWhere((_, i) => n.isAfter(i.expiresAt.add(const Duration(hours: 1))));
    meetings.removeWhere((_, m) => !m.isActive(n));
    requests.removeWhere((_, r) => n.difference(r.receivedAt) > const Duration(days: 7));
  }

  void setIdentityInfo({required String uid, required String name}) {
    if (myUid == uid && myName == name) return;
    myUid = uid;
    myName = name;
  }

  // ---------------------------------------------------------------- etiket tabloları

  final Map<String, SenderKeyMaterial> _senderCache = {};
  final Map<String, PairKeyMaterial> _pairCache = {};
  final Map<int, Map<String, (String, int)>> _fixTables = {};
  final Map<int, Map<String, String>> _msgTables = {};
  final Map<int, String> _reqTags = {};

  int _tableVersion = 0;

  void _invalidate() {
    _tableVersion++;
    _fixTables.clear();
    _msgTables.clear();
    _sosTables.clear();
  }

  static String _hex(List<int> b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  Future<SenderKeyMaterial> _senderOf(String friendId, int epoch, Uint8List raw) async {
    final k = '$friendId#$epoch#${b64u(raw.sublist(0, 4))}';
    return _senderCache[k] ??= await FriendCrypto.senderKey(epoch, raw);
  }

  Future<PairKeyMaterial> pairOf(Uint8List pub) async {
    final id = b64u(pub);
    return _pairCache[id] ??= await FriendCrypto.pairKey(identity, pub);
  }

  // Tablolar kurulurken arkadaş listesi değişirse ([_invalidate]) bayat tablo saklanmaz.

  Future<Map<String, (String, int)>> _fixTable(int period) async {
    final cached = _fixTables[period];
    if (cached != null) return cached;
    final v = _tableVersion;
    final t = <String, (String, int)>{};
    for (final f in friends.values.toList()) {
      for (final e in f.senderKeys.entries.toList()) {
        final k = await _senderOf(f.id, e.key, e.value);
        t[_hex(await FriendCrypto.fixTag(k, period))] = (f.id, e.key);
      }
    }
    if (v != _tableVersion) return t;
    while (_fixTables.length > 8) {
      _fixTables.remove(_fixTables.keys.first);
    }
    return _fixTables[period] = t;
  }

  Future<Map<String, String>> _msgTable(int period) async {
    final cached = _msgTables[period];
    if (cached != null) return cached;
    final v = _tableVersion;
    final t = <String, String>{};
    final pubs = <Uint8List>[...friends.values.map((f) => f.pub), ...requests.values.map((r) => r.pub)];
    for (final p in pubs) {
      final k = await pairOf(p);
      t[_hex(await FriendCrypto.msgTag(k, identity.pub, period))] = b64u(p);
    }
    if (v != _tableVersion) return t;
    while (_msgTables.length > 8) {
      _msgTables.remove(_msgTables.keys.first);
    }
    return _msgTables[period] = t;
  }

  Future<String> _reqTag(int period) async {
    final c = _reqTags[period];
    if (c != null) return c;
    while (_reqTags.length > 8) {
      _reqTags.remove(_reqTags.keys.first);
    }
    return _reqTags[period] = _hex(await FriendCrypto.reqTag(identity.pub, period));
  }

  // ---------------------------------------------------------------- SOS katmanı için

  final Map<int, Map<String, (String, int)>> _sosTables = {};

  /// Kendi gönderen anahtarımız (SOS paketini arkadaş kitlesine şifrelemek için).
  SenderKeyMaterial get mySenderKey => _myKey;

  Future<SenderKeyMaterial> senderOf(String friendId, int epoch) async {
    final raw = friends[friendId]?.senderKeys[epoch];
    if (raw == null) throw StateError('anahtar yok');
    return _senderOf(friendId, epoch, raw);
  }

  /// SOS kitle etiketi → (arkadaş, dönem). Etiket türetmesi SOS katmanından verilir.
  Future<Map<String, (String, int)>> sosTable(
      int period, Future<Uint8List> Function(SenderKeyMaterial k, int period) tagOf) async {
    final cached = _sosTables[period];
    if (cached != null) return cached;
    final v = _tableVersion;
    final t = <String, (String, int)>{};
    for (final f in friends.values.toList()) {
      if (f.status != FriendStatus.active) continue;
      for (final e in f.senderKeys.entries.toList()) {
        t[_hex(await tagOf(await _senderOf(f.id, e.key, e.value), period))] = (f.id, e.key);
      }
    }
    if (v != _tableVersion) return t;
    while (_sosTables.length > 8) {
      _sosTables.remove(_sosTables.keys.first);
    }
    return _sosTables[period] = t;
  }

  // ---------------------------------------------------------------- kendi konumumuz

  /// Kendi konum paketimizi üretir ve aktarma deposuna (öncelikli) koyar.
  Future<Uint8List> makeOwnFix(FixPlain fix) async {
    var ts = _nowSec;
    if (ts <= _lastTs) {
      ts = _lastTs;
      _seq = (_seq + 1) & 0xffff;
    } else {
      _seq = 0;
    }
    _lastTs = ts;
    final p = await FriendCrypto.sealFix(_myKey, ts: ts, seq: _seq, fix: fix, signer: signing);
    relay.add(p, own: true);
    _changed(saveSoon: true);
    return p;
  }

  // ---------------------------------------------------------------- gelen paket

  /// Herhangi bir yoldan gelen paketi işler. [peer] aynı paketi o eşe geri yollamamak için.
  ///
  /// Pahalı işten (tablo, X25519, şifre çözme) önce ucuz denetimler: biçim, zaman aralığı
  /// ve yakın zamanda görülmüş paket. [force] daha önce görülmüş paketi yeniden işletir
  /// (ör. isteği beklerken gelmiş anahtar zarfı).
  Future<void> ingest(Uint8List packet, FixSource source, {String? peer, bool force = false}) async {
    if (!_loaded || !FriendPacket.isWellFormed(packet)) return;
    final id = FriendPacket.idOf(packet);
    if (peer != null) relay.markSeenFrom(peer, id);
    final type = FriendPacket.typeOf(packet);
    final ts = FriendPacket.timeOf(packet);
    final nowSec = _nowSec;
    if (ts > nowSec + RelayStore.futureSkew.inSeconds) return;
    // Sunucudaki son konum ve bekleyen zarflar günlerce eski olabilir; daha eskisi işlenmez.
    if (ts < nowSec - const Duration(days: 30).inSeconds) return;
    if (!force && !_recentIds.add(id)) {
      // Aynı paket başka yoldan da geldi: yalnız daha kısa yol bilgisi aktarmaya yansır.
      if (source != FixSource.internet) relay.add(packet);
      return;
    }
    while (_recentIds.length > 4000) {
      _recentIds.remove(_recentIds.first);
    }
    final period = FriendCrypto.periodOf(ts);
    final tag = _hex(FriendPacket.tagOf(packet));

    switch (type) {
      case FriendPacket.typeFix:
        relay.add(packet);
        final hit = (await _fixTable(period))[tag];
        if (hit != null) await _onFix(packet, hit.$1, hit.$2, ts, source);
      case FriendPacket.typeMsg:
        final from = (await _msgTable(period))[tag];
        if (from == null) {
          relay.add(packet);
          return;
        }
        await _onMsg(packet, id, from, ts);
      case FriendPacket.typeReq:
        if (tag != await _reqTag(period)) {
          relay.add(packet);
          return;
        }
        // Etiketi QR'daki açık anahtarı bilen herkes üretebilir: X25519 işini sınırla.
        if (!_reqBudget()) return;
        await _onReq(packet, id, ts);
      case FriendPacket.typeSos || FriendPacket.typeSosAck:
        relay.add(packet);
        await sosHandler?.call(packet, source);
      case FriendPacket.typeChatGroup || FriendPacket.typeChatDm:
        // Okuyamadığımız sohbet de kafilede aktarılır.
        relay.add(packet);
        await chatHandler?.call(packet, source);
    }
  }

  final LinkedHashSet<String> _recentIds = LinkedHashSet();
  final List<int> _reqOpens = [];

  bool _reqBudget() {
    final now = _nowSec;
    _reqOpens.removeWhere((t) => t < now - 60);
    if (_reqOpens.length >= 20) return false;
    _reqOpens.add(now);
    return true;
  }

  Future<void> _onFix(Uint8List p, String friendId, int epoch, int ts, FixSource source) async {
    final f = friends[friendId];
    final raw = f?.senderKeys[epoch];
    if (f == null || raw == null) return;
    final plain = await FriendCrypto.openFix(p, await _senderOf(friendId, epoch, raw));
    if (plain == null) return; // sahte ya da bozuk
    // İmza: gönderen anahtarını bilen başka bir arkadaş bu kişi adına konum üretemez.
    // (İmza anahtarı henüz öğrenilmemiş eski arkadaşta yalnız AEAD doğrulaması kalır.)
    final sp = f.signPub;
    if (sp != null && !await FriendCrypto.verifySignature(p, sp)) return;
    if (!_guard.acceptFix(friendId, epoch, ts, FriendCrypto.fixSeqOf(p))) return; // tekrar
    final fixTime = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    final prev = f.lastFix;
    if (f.status == FriendStatus.pending) f.status = FriendStatus.active;
    if (plain.paused) {
      // Duraklatma işareti konum taşımaz: son bilinen konum "durdurdu" olarak kalır.
      if (prev == null || prev.paused) return;
      f.lastFix = FriendFix(
        lat: prev.lat,
        lon: prev.lon,
        accuracy: prev.accuracy,
        fixTime: prev.fixTime,
        receivedAt: _now(),
        source: source,
        hops: FriendPacket.hopOf(p),
        paused: true,
      );
      _events.add(FixUpdated(friendId));
      _changed();
      return;
    }
    if (prev != null && !fixTime.isAfter(prev.fixTime)) return;
    f.lastFix = FriendFix(
      lat: plain.lat,
      lon: plain.lon,
      accuracy: plain.accuracy,
      fixTime: fixTime,
      receivedAt: _now(),
      source: source,
      hops: FriendPacket.hopOf(p),
      paused: plain.paused,
      moving: plain.moving,
    );
    _events.add(FixUpdated(friendId));
    _changed();
  }

  Future<void> _onMsg(Uint8List p, String packetId, String fromId, int ts) async {
    final pub = unb64u(fromId);
    final plain = await FriendCrypto.openMsg(p, await pairOf(pub));
    if (plain == null) return;
    if (!_guard.acceptOnce(packetId, ts)) return;
    final msg = FriendMsg.decode(plain);
    if (msg == null) return;
    final f = friends[fromId];
    switch (msg) {
      case SenderKeyMsg():
        if (f != null) {
          // Başka bir arkadaşın anahtarıyla aynı anahtar: etiketler çakışır, reddet.
          if (_keyUsedByOther(fromId, msg.key)) return;
          final wasPending = f.status == FriendStatus.pending;
          f.putSenderKey(msg.epoch, msg.key);
          if (f.signPub == null && msg.signPub != null) f.signPub = msg.signPub;
          f.status = FriendStatus.active;
          if (f.uid.isEmpty && msg.uid.isNotEmpty) f.uid = msg.uid;
          if (msg.name.isNotEmpty) f.name = msg.name;
          _invalidate();
          if (wasPending) {
            // Onaylandık: karşı taraf imza anahtarımızı öğrensin (istek paketinde yer yoktu) ve
            // sunucuda da bağlantımız ve anahtarımız olsun (çevrimdışı kurulduysa yoktur).
            await _send(f, _keyMsg(), kind: 'key');
            _events.add(RequestAccepted(fromId));
          }
          _changed();
        } else {
          final r = requests[fromId];
          if (r != null) {
            if (_keyUsedByOther(fromId, msg.key)) return;
            r.epoch = msg.epoch;
            r.senderKey = msg.key;
            r.signPub ??= msg.signPub;
            if (r.uid.isEmpty) r.uid = msg.uid;
            _changed();
          }
        }
      case MeetingMsg():
        if (f == null || f.status != FriendStatus.active) return;
        // Buluşma noktası en çok 24 saat geçerli.
        final until = msg.untilSec > _nowSec + 86400 ? _nowSec + 86400 : msg.untilSec;
        if (msg.untilSec == 0 || until <= _nowSec) {
          meetings.remove(fromId);
          _events.add(MeetingReceived(fromId, null));
        } else {
          final m = MeetingPoint(
            lat: msg.lat,
            lon: msg.lon,
            label: msg.label,
            until: DateTime.fromMillisecondsSinceEpoch(until * 1000),
            fromId: fromId,
          );
          meetings[fromId] = m;
          _events.add(MeetingReceived(fromId, m));
        }
        _changed();
      case UnfriendMsg():
        if (f == null) {
          requests.remove(fromId);
          _changed();
          return;
        }
        await _dropFriend(fromId, byThem: true);
    }
  }

  bool _keyUsedByOther(String id, Uint8List key) {
    for (final o in friends.values) {
      if (o.id == id) continue;
      for (final k in o.senderKeys.values) {
        if (_secretEquals(b64u(k), b64u(key))) return true;
      }
    }
    return false;
  }

  static bool _secretEquals(String a, String b) {
    final x = utf8.encode(a), y = utf8.encode(b);
    var d = x.length ^ y.length;
    for (var i = 0; i < x.length && i < y.length; i++) {
      d |= x[i] ^ y[i];
    }
    return d == 0;
  }

  /// Davet kanıtını doğrular ve daveti tüketir (tek kullanım).
  /// Süre, alınma anına göre denetlenir (paket zamanı gönderenin elindedir, geri alınabilir).
  /// Kafile aktarmasıyla geç ulaşan istek için kısa tolerans; davet yine tek kullanımlık.
  FriendInvite? _consumeInvite(String inviteId, String secret) {
    final inv = invites[inviteId];
    if (inv == null || inv.used) return null;
    if (!_secretEquals(inv.secret, secret)) return null;
    if (_now().isAfter(inv.expiresAt.add(inviteGrace))) return null;
    inv.used = true;
    return inv;
  }

  static const inviteGrace = Duration(minutes: 15);

  Future<void> _onReq(Uint8List p, String packetId, int ts) async {
    final opened = await FriendCrypto.openReq(p, identity);
    if (opened == null) return;
    if (!_guard.acceptOnce(packetId, ts)) return;
    final plain = FriendRequestPlain.decode(opened.plain);
    if (plain == null) return;
    final id = b64u(opened.senderPub);
    if (id == myId) return;
    final existing = friends[id];
    if (existing != null && existing.status == FriendStatus.active) return;
    if (requests.containsKey(id)) return;
    final inv = _consumeInvite(plain.inviteId, plain.secret);
    if (inv == null) return;
    final r = IncomingRequest(
      pub: opened.senderPub,
      uid: plain.uid,
      name: plain.name,
      inviteId: inv.id,
      receivedAt: _now(),
      epoch: plain.epoch,
      senderKey: plain.senderKey,
    );
    _addRequest(r);
  }

  void _addRequest(IncomingRequest r) {
    requests[r.id] = r;
    _invalidate();
    _events.add(RequestReceived(r));
    _changed();
  }

  /// Sunucudan gelen (çevrimiçi) istek. Gönderen anahtarı ayrıca friend_keys ile gelir.
  /// Davet sunucu kuralıyla da doğrulandı; burada yerel tek kullanım ve süre tekrar denetlenir.
  bool ingestOnlineRequest({
    required String requesterUid,
    required String name,
    required String pubB64,
    required String inviteId,
    required String secret,
  }) {
    final Uint8List pub;
    try {
      pub = unb64u(pubB64);
    } catch (_) {
      return false;
    }
    if (pub.length != 32) return false;
    final id = b64u(pub);
    if (id == myId || requests.containsKey(id)) return requests.containsKey(id);
    if (friends[id]?.status == FriendStatus.active) return false;
    if (_consumeInvite(inviteId, secret) == null) return false;
    _addRequest(IncomingRequest(pub: pub, uid: requesterUid, name: name, inviteId: inviteId, receivedAt: _now()));
    return true;
  }

  // ---------------------------------------------------------------- davet ve istek

  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String newCode() {
    final r = FriendCrypto.randomBytes(8);
    return String.fromCharCodes(r.map((v) => _codeAlphabet.codeUnitAt(v % _codeAlphabet.length)));
  }

  /// Süreli, tek kullanımlık davet. [withCode] ise elle yazılabilen 8 karakterlik kod da
  /// üretilir; kod yalnız sunucuda davete ulaşmak içindir, sır her zaman rastgele ve uzundur.
  FriendInvite createInvite({bool withCode = false}) {
    _cleanup();
    final code = withCode ? newCode() : null;
    final inv = FriendInvite(
      id: b64u(FriendCrypto.randomBytes(12)),
      secret: b64u(FriendCrypto.randomBytes(18)),
      expiresAt: _now().add(FriendInvite.validFor),
      code: code,
    );
    invites[inv.id] = inv;
    _changed();
    return inv;
  }

  FriendQr qrFor(FriendInvite inv) => FriendQr(
        uid: myUid,
        name: myName,
        pub: identity.pub,
        inviteId: inv.id,
        secret: inv.secret,
        expiresAt: inv.expiresAt,
      );

  void cancelInvite(String id) {
    invites.remove(id);
    _changed();
  }

  /// QR ya da kodla bulunan kişiye istek gönderir. Sonuç: hata kodu ya da null.
  /// İstek hem aktarma deposuna (çevrimdışı yol) hem sunucu kuyruğuna (çevrimiçi yol) girer.
  Future<String?> startRequest(FriendQr qr) async {
    final id = b64u(qr.pub);
    if (id == myId) return 'self';
    if (_now().isAfter(qr.expiresAt)) return 'expired';
    if (friends[id]?.status == FriendStatus.active) return 'exists';
    friends[id] = Friend(pub: qr.pub, uid: qr.uid, name: qr.name, status: FriendStatus.pending);
    _invalidate();
    final plain = FriendRequestPlain(
      inviteId: qr.inviteId,
      secret: qr.secret,
      uid: myUid,
      name: myName,
      epoch: _myKey.epoch,
      senderKey: _myKey.raw,
    );
    final req = await FriendCrypto.sealReq(identity, qr.pub, ts: _nowSec, plain: plain.encode());
    relay.add(req, own: true);
    if (qr.uid.isNotEmpty && myUid.isNotEmpty) {
      final keyPacket = await _sealTo(qr.pub, _keyMsg());
      outbox.add(OutboxItem('request', qr.uid, {
        'invite': qr.inviteId,
        'secret': qr.secret,
        'name': myName.isEmpty ? '-' : myName,
        'pub': b64u(identity.pub),
        'key': base64.encode(keyPacket),
        'exp': qr.expiresAt.add(inviteGrace).millisecondsSinceEpoch,
      }));
    }
    _changed();
    await flush();
    return null;
  }

  SenderKeyMsg _keyMsg() =>
      SenderKeyMsg(epoch: _myKey.epoch, key: _myKey.raw, uid: myUid, name: myName, signPub: signing.pub);

  /// İmza anahtarı eklenmeden önce kurulan arkadaşlıklar: zarfı bir kez yeniden gönder.
  Future<void> shareSigningKeyOnce() async {
    if (prefs['signShared'] == true) return;
    for (final f in friends.values.toList()) {
      if (f.status == FriendStatus.active) await _send(f, _keyMsg(), kind: 'key');
    }
    prefs['signShared'] = true;
    _changed();
  }

  Future<Uint8List> _sealTo(Uint8List pub, FriendMsg msg) async =>
      FriendCrypto.sealMsg(await pairOf(pub), pub, ts: _nowSec, plain: msg.encode());

  /// Paketi kafile ağına koyar ve sunucu kuyruğuna ekler.
  Future<void> _send(Friend to, FriendMsg msg, {required String kind}) async {
    final p = await _sealTo(to.pub, msg);
    relay.add(p, own: true);
    if (to.uid.isNotEmpty && myUid.isNotEmpty) {
      outbox.add(OutboxItem(kind, to.uid, {'p': base64.encode(p)}));
    }
  }

  /// Onay. İsteyen, açık anahtarının sahibi olduğunu henüz kanıtlamadıysa ([IncomingRequest.verified])
  /// onay yapılmaz (false): başkasının açık anahtarıyla sahte istek atılamasın.
  Future<bool> acceptRequest(String id) async {
    final pending = requests[id];
    if (pending == null || !pending.verified) return false;
    final r = requests.remove(id)!;
    final f = friends[id] ?? Friend(pub: r.pub, uid: r.uid, name: r.name, status: FriendStatus.active);
    f.status = FriendStatus.active;
    if (f.uid.isEmpty) f.uid = r.uid;
    if (r.senderKey != null && r.epoch != null) f.putSenderKey(r.epoch!, r.senderKey!);
    f.signPub ??= r.signPub;
    friends[id] = f;
    _invalidate();
    await _send(f, _keyMsg(), kind: 'accept');
    _events.add(RequestAccepted(id));
    _changed();
    await flush();
    return true;
  }

  Future<void> rejectRequest(String id) async {
    final r = requests.remove(id);
    if (r == null) return;
    if (r.uid.isNotEmpty) outbox.add(OutboxItem('reject', r.uid, const {}));
    _invalidate();
    _changed();
  }

  /// Arkadaşlığı sonlandırır: karşıya bildirim gider, anahtarlar silinir ve kendi gönderen
  /// anahtarımız yenilenip yalnız kalan arkadaşlara dağıtılır (çıkarılan kişi yeni
  /// konumları çözemez).
  Future<void> removeFriend(String id) async {
    final f = friends[id];
    if (f == null) return;
    await _send(f, const UnfriendMsg(), kind: 'unfriend');
    await _dropFriend(id, byThem: false);
  }

  Future<void> _dropFriend(String id, {required bool byThem}) async {
    final f = friends.remove(id);
    if (f == null) return;
    meetings.remove(id);
    for (final g in groups.values) {
      g.members.remove(id);
    }
    _guard.forgetSender(id);
    _senderCache.removeWhere((k, _) => k.startsWith('$id#'));
    _pairCache.remove(id);
    _invalidate();
    if (byThem && f.uid.isNotEmpty) outbox.add(OutboxItem('unfriend', f.uid, const {}));
    await rotateSenderKey();
    _events.add(FriendRemoved(id, f.name, byThem: byThem));
    _changed();
    await flush();
  }

  /// Yeni gönderen anahtarı üretir ve tüm etkin arkadaşlara ikili şifreli zarfla gönderir.
  Future<void> rotateSenderKey() async {
    _myKey = await FriendCrypto.senderKey((_myKey.epoch + 1) & 0xffff, FriendCrypto.randomBytes(32));
    _seq = 0;
    for (final f in friends.values.toList()) {
      if (f.status == FriendStatus.active) await _send(f, _keyMsg(), kind: 'key');
    }
    _changed();
  }

  /// Sunucu kuyruğunda (kişi başına) yalnız en son anahtar zarfı tutulur.
  void compactOutbox() {
    final seen = <String>{};
    for (var i = outbox.length - 1; i >= 0; i--) {
      final o = outbox[i];
      if (o.kind != 'key' && o.kind != 'accept') continue;
      if (!seen.add(o.toUid)) outbox.removeAt(i);
    }
  }

  void outboxDone(String id) {
    outbox.removeWhere((o) => o.id == id);
    _changed();
  }

  // ---------------------------------------------------------------- buluşma noktası

  Future<void> setMeeting(MeetingPoint? point, Iterable<String> friendIds) async {
    if (point == null) {
      meetings.remove('');
    } else {
      meetings[''] = point;
    }
    final msg = MeetingMsg(
      lat: point?.lat ?? 0,
      lon: point?.lon ?? 0,
      untilSec: point == null ? 0 : point.until.millisecondsSinceEpoch ~/ 1000,
      label: point?.label ?? '',
    );
    for (final id in friendIds.toList()) {
      final f = friends[id];
      if (f != null && f.status == FriendStatus.active) await _send(f, msg, kind: 'msg');
    }
    _changed();
  }

  // ---------------------------------------------------------------- gruplar ve ayarlar

  FriendGroup createGroup(String name) {
    final g = FriendGroup(id: b64u(FriendCrypto.randomBytes(6)), name: name.trim());
    groups[g.id] = g;
    _changed();
    return g;
  }

  void renameGroup(String id, String name) {
    groups[id]?.name = name.trim();
    _changed();
  }

  void deleteGroup(String id) {
    groups.remove(id);
    _changed();
  }

  void toggleMember(String groupId, String friendId) {
    final g = groups[groupId];
    if (g == null) return;
    if (!g.members.remove(friendId)) g.members.add(friendId);
    _changed();
  }

  void renameFriend(String id, String name) {
    final f = friends[id];
    if (f == null || name.trim().isEmpty) return;
    f.name = name.trim();
    _changed();
  }

  void setFriendAlerts(String id, bool on) {
    friends[id]?.alertsEnabled = on;
    _changed();
  }

  void setSharing(SharingSettings s) {
    sharing = s;
    _changed();
  }

  void setPref(String key, Object? value) {
    prefs[key] = value;
    _changed();
  }

  bool _disposed = false;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _saveTimer?.cancel();
    _events.close();
    super.dispose();
  }
}
