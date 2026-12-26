import 'dart:collection';
import 'dart:typed_data';

import '../protocol/friend_packet.dart';

/// Kafile aktarma deposu (store-and-forward).
///
/// Telefon, okuyabilsin ya da okuyamasın, gördüğü geçerli biçimli paketleri bir süre
/// saklar ve karşılaştığı telefonlara iletir. Böylece zincirdeki herkes, menzil dışındaki
/// arkadaşının son konumunu öğrenebilir. Okunamayan paketler şifreli kalır.
///
/// İki kuyruk vardır:
///  - **Acil kuyruk** (SOS ve SOS alındı paketleri): her değişimde ilk gider, ayrı
///    kapasitesi vardır ([sosCapacity]); konum paketleri onu dolduramaz. Bir SOS'un
///    yalnız en yeni durumu (sıra numarası) tutulur; iptal paketi de böyle yayılır.
///  - **Normal kuyruk** (konum, mesaj, istek).
///
/// Trafik sınırları:
///  - Aynı paket (kimlik: [FriendPacket.idOf]) bir kez saklanır.
///  - Aynı etiketten en çok [fixesPerTag] konum tutulur (en yeniler). Aktarıcı paketi
///    doğrulayamadığı için tek kopya tutmak, sahte "daha yeni" paketle gerçek olanın
///    silinmesine yol açardı.
///  - [maxHops] (SOS için [sosMaxHops]) sıçramadan fazlası aktarılmaz.
///  - Konum [fixTtl], mesaj [msgTtl], SOS [sosTtl] sonra düşer.
///  - Bir eşe daha önce gönderilen paket ona tekrar gönderilmez; eş kaydı sınırlıdır.
class RelayStore {
  RelayStore({this.capacity = 200, this.maxHops = 6, DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final int capacity;
  final int maxHops;
  final DateTime Function() _now;

  static const sosCapacity = 64;
  static const sosMaxHops = 12;
  static const fixesPerTag = 3;
  static const fixTtl = Duration(minutes: 30);
  static const msgTtl = Duration(hours: 6);
  static const sosTtl = Duration(hours: 12);

  /// İnternetsiz sohbet mesajı: gönderen bir gün içinde internete çıkmazsa da kafilede dolaşır.
  static const chatTtl = Duration(hours: 24);

  /// Gelecekten gelen paket için tolerans (çevrimdışı telefonlarda saat farkı olabilir).
  static const futureSkew = Duration(minutes: 10);

  final LinkedHashMap<String, _Entry> _items = LinkedHashMap();
  final LinkedHashMap<String, _Entry> _sos = LinkedHashMap();

  /// SOS anahtarı (etiket + SOS kimliği) → paket kimliği (yalnız en yeni sıra).
  final Map<String, String> _latestSos = {};
  final LinkedHashMap<String, Set<String>> _sentTo = LinkedHashMap();
  static const _peerMemory = 400;
  static const _maxPeers = 64;

  int get length => _items.length + _sos.length;
  int get sosLength => _sos.length;

  int _nowSec() => _now().millisecondsSinceEpoch ~/ 1000;

  Duration _ttl(int type) => switch (type) {
        FriendPacket.typeFix => fixTtl,
        FriendPacket.typeSos || FriendPacket.typeSosAck => sosTtl,
        FriendPacket.typeChatGroup || FriendPacket.typeChatDm => chatTtl,
        _ => msgTtl,
      };

  bool _expired(int type, int ts, int nowSec) =>
      ts < nowSec - _ttl(type).inSeconds || ts > nowSec + futureSkew.inSeconds;

  /// Paketi depoya ekler. Yeni ve geçerliyse paket kimliğini, değilse null döner.
  /// [own] kendi paketimiz: önceliklidir ve kapasite dolsa da atılmaz.
  String? add(Uint8List packet, {bool own = false}) {
    if (!FriendPacket.isWellFormed(packet)) return null;
    final type = FriendPacket.typeOf(packet);
    final ts = FriendPacket.timeOf(packet);
    final now = _nowSec();
    if (_expired(type, ts, now)) return null;
    final id = FriendPacket.idOf(packet);
    final sos = FriendPacket.isSosType(type);
    final box = sos ? _sos : _items;
    final existing = box[id];
    if (existing != null) {
      // Daha kısa yoldan geldiyse sayaç düzeltilir.
      if (FriendPacket.hopOf(packet) < FriendPacket.hopOf(existing.bytes)) {
        existing.bytes = FriendPacket.withHop(existing.bytes, FriendPacket.hopOf(packet));
      }
      return null;
    }
    if (!own && FriendPacket.hopOf(packet) >= (sos ? sosMaxHops : maxHops)) return null;

    if (type == FriendPacket.typeSos) {
      final key = '${_hex(FriendPacket.tagOf(packet))}/${FriendPacket.sosIdOf(packet)}';
      final prevId = _latestSos[key];
      final prev = prevId == null ? null : _sos[prevId];
      if (prev != null) {
        final pts = FriendPacket.timeOf(prev.bytes), pseq = FriendPacket.sosSeqOf(prev.bytes);
        final seq = FriendPacket.sosSeqOf(packet);
        // Doğrulanamayan aktarıcıda: kendi paketimizin yerine yabancı geçemez.
        if (prev.own && !own) return null;
        if (pts > ts || (pts == ts && pseq >= seq)) return null;
        _sos.remove(prevId);
      }
      _latestSos[key] = id;
    }
    final e = _Entry(Uint8List.fromList(packet), type, ts, own);
    box[id] = e;
    if (type == FriendPacket.typeFix) _trimTag(_hex(FriendPacket.tagOf(packet)));
    _evict(now);
    return box.containsKey(id) ? id : null;
  }

  /// Aynı etiketin en yeni [fixesPerTag] konumu kalır (kendi paketimiz hep kalır).
  void _trimTag(String tag) {
    final same = _items.entries
        .where((e) => e.value.type == FriendPacket.typeFix && _hex(FriendPacket.tagOf(e.value.bytes)) == tag)
        .toList()
      ..sort((a, b) => b.value.ts - a.value.ts);
    final own = same.where((e) => e.value.own).toList();
    if (own.isNotEmpty) {
      // Kendi konumumuzdan yalnız en yenisi.
      for (final e in own.skip(1)) {
        _items.remove(e.key);
      }
      return;
    }
    for (final e in same.skip(fixesPerTag)) {
      _items.remove(e.key);
    }
  }

  void _evict(int now) {
    _items.removeWhere((_, e) => _expired(e.type, e.ts, now));
    _sos.removeWhere((_, e) => !e.own && _expired(e.type, e.ts, now));
    _latestSos.removeWhere((_, id) => !_sos.containsKey(id));
    _shrink(_items, capacity);
    _shrink(_sos, sosCapacity);
  }

  static void _shrink(LinkedHashMap<String, _Entry> box, int cap) {
    while (box.length > cap) {
      // En eski, kendimize ait olmayan paket atılır.
      String? victim;
      var oldest = 1 << 62;
      for (final MapEntry(:key, :value) in box.entries) {
        if (!value.own && value.ts < oldest) {
          oldest = value.ts;
          victim = key;
        }
      }
      if (victim == null) break;
      box.remove(victim);
    }
  }

  bool contains(String id) => _items.containsKey(id) || _sos.containsKey(id);

  void remove(String id) {
    _items.remove(id);
    _sos.remove(id);
  }

  /// Kendi SOS paketlerimizi bırakır (SOS kapandı ve iptal yeterince yayıldı).
  void dropOwnSos(String sosIdHex) {
    _sos.removeWhere((_, e) => e.own && FriendPacket.sosIdOf(e.bytes) == sosIdHex);
  }

  /// Sunucuya bırakılacak acil paketler (kendi ve aktarılanlar).
  List<Uint8List> get sosPackets => _sos.values.map((e) => e.bytes).toList();

  /// Bir eşe gidecek paketler, öncelik sırasıyla: kendi SOS'umuz, aktarılan SOS ve
  /// alındılar, kendi diğer paketlerimiz, mesaj/istekler, sonra en yeni konumlar.
  /// Bu eşe zaten gönderilmiş olanlar atlanır. Sıçrama sayacı gönderimde bir artırılmış döner.
  List<Uint8List> selectFor(String peer, {required int maxBytes, int headerBytes = FriendBundle.headerBytes}) {
    _evict(_nowSec());
    final sent = _peer(peer);
    int rank(_Entry e) {
      if (FriendPacket.isSosType(e.type)) return e.own ? 0 : 1;
      if (e.own) return 2;
      return e.type == FriendPacket.typeFix ? 4 : 3;
    }

    final candidates = [..._sos.entries, ..._items.entries].where((e) => !sent.contains(e.key)).toList()
      ..sort((a, b) {
        final pa = rank(a.value), pb = rank(b.value);
        if (pa != pb) return pa - pb;
        return b.value.ts - a.value.ts;
      });
    final out = <Uint8List>[];
    var size = headerBytes;
    for (final e in candidates) {
      final p = e.value.bytes;
      // Uzunluk ön eki: sohbet paketi varsa demet sürüm 2 (2 bayt); güvenli tarafta 2 sayılır.
      if (size + 2 + p.length > maxBytes) continue;
      size += 2 + p.length;
      out.add(FriendPacket.withHop(p, FriendPacket.hopOf(p) + (e.value.own ? 0 : 1)));
      sent.add(e.key);
    }
    while (sent.length > _peerMemory) {
      sent.remove(sent.first);
    }
    return out;
  }

  Set<String> _peer(String peer) {
    final s = _sentTo.remove(peer) ?? <String>{};
    _sentTo[peer] = s; // en son kullanılan sona
    while (_sentTo.length > _maxPeers) {
      _sentTo.remove(_sentTo.keys.first);
    }
    return s;
  }

  /// Eşten gelen paketleri o eşe geri göndermemek için.
  void markSeenFrom(String peer, String id) => _peer(peer).add(id);

  /// Bu eşe gönderilmemiş paket var mı (gereksiz yayını önlemek için).
  bool hasNewFor(String peer) {
    final sent = _sentTo[peer];
    if (sent == null) return _items.isNotEmpty || _sos.isNotEmpty;
    return _items.keys.any((k) => !sent.contains(k)) || _sos.keys.any((k) => !sent.contains(k));
  }

  /// Bu eşe gönderilmemiş acil paket var mı (Bluetooth hemen bağlansın diye).
  bool hasSosFor(String peer) {
    final sent = _sentTo[peer];
    return _sos.keys.any((k) => sent == null || !sent.contains(k));
  }

  void forgetPeer(String peer) => _sentTo.remove(peer);

  void clear() {
    _items.clear();
    _sos.clear();
    _latestSos.clear();
    _sentTo.clear();
  }

  static String _hex(Uint8List b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
}

class _Entry {
  Uint8List bytes;
  final int type;
  final int ts;
  final bool own;
  _Entry(this.bytes, this.type, this.ts, this.own);
}

/// Tekrar gönderim (replay) koruması.
///
/// - Konum: her gönderen ve anahtar dönemi için son (zaman, sıra) tutulur; eşit ya da
///   eskisi reddedilir. Böylece yakalanıp sonradan tekrar yayılan eski konum, güncel
///   konumun yerine geçemez.
/// - Mesaj/istek: kimlik bazında bir kez işlenir ([seenTtl] boyunca hatırlanır). Paket
///   yaşı sınırlanmaz: sunucuda bekleyen anahtar zarfı günler sonra da teslim edilebilmeli
///   (kullanıcı bir gün kapsama dışında kalabilir). Eski zarfın tekrarı zararsızdır: anahtar
///   dönemi en yeni iki dönemle sınırlı, ayrılma/buluşma mesajı zaten kimlikle bir kez.
/// - Gelecek zamanlı paketler ([RelayStore.futureSkew] üstü) reddedilir.
class ReplayGuard {
  ReplayGuard({DateTime Function()? clock}) : _now = clock ?? DateTime.now;
  final DateTime Function() _now;

  static const seenTtl = Duration(days: 30);
  static const _seenMax = 2000;

  final Map<String, (int, int)> _lastFix = {};
  final Map<String, int> _seen = {};

  int _nowSec() => _now().millisecondsSinceEpoch ~/ 1000;

  bool _future(int ts) => ts > _nowSec() + RelayStore.futureSkew.inSeconds;

  /// Kabul edilirse kaydeder ve true döner.
  bool acceptFix(String sender, int epoch, int ts, int seq) {
    if (_future(ts)) return false;
    final k = '$sender#$epoch';
    final last = _lastFix[k];
    if (last != null && (ts < last.$1 || (ts == last.$1 && seq <= last.$2))) return false;
    _lastFix[k] = (ts, seq);
    return true;
  }

  bool acceptOnce(String packetId, int ts) {
    final now = _nowSec();
    if (_future(ts)) return false;
    if (_seen.containsKey(packetId)) return false;
    // Hatırlama süresi alınma anına göre (paket zamanına göre değil).
    _seen.removeWhere((_, t) => t < now - seenTtl.inSeconds);
    while (_seen.length >= _seenMax) {
      _seen.remove(_seen.keys.first);
    }
    _seen[packetId] = now;
    return true;
  }

  void clear() {
    _lastFix.clear();
    _seen.clear();
  }

  void forgetSender(String sender) => _lastFix.removeWhere((k, _) => k.startsWith('$sender#'));

  Map<String, Object> toJson() => {
        'fix': {for (final e in _lastFix.entries) e.key: [e.value.$1, e.value.$2]},
        'seen': _seen,
      };

  void loadJson(Map<String, dynamic> j) {
    final fix = j['fix'];
    if (fix is Map) {
      for (final e in fix.entries) {
        final v = e.value;
        if (v is List && v.length == 2 && v[0] is int && v[1] is int) _lastFix['${e.key}'] = (v[0] as int, v[1] as int);
      }
    }
    final seen = j['seen'];
    if (seen is Map) {
      for (final e in seen.entries) {
        if (e.value is int) _seen['${e.key}'] = e.value as int;
      }
    }
  }
}
