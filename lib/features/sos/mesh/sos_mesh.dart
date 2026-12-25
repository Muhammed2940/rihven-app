import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../arkadas_takibi/crypto/friend_crypto.dart';
import '../../arkadas_takibi/data/friend_vault.dart';
import '../../arkadas_takibi/engine/friend_engine.dart';
import '../../arkadas_takibi/models/arkadas_models.dart';
import '../../arkadas_takibi/protocol/friend_packet.dart';
import '../sos_strings.dart';
import 'sos_protocol.dart';
import 'sos_relay_backend.dart';

/// Konum ölçümü (SOS paketine giren).
class SosFix {
  final double lat;
  final double lon;
  final int accuracy;
  final DateTime at;
  const SosFix({required this.lat, required this.lon, required this.accuracy, required this.at});
}

/// Yardım çağrısının ulaştığı aşamalar (ekranda ayrı ayrı gösterilir).
enum SosStage {
  /// Paket üretildi ve gönderim kuyruğunda (Bluetooth/yerel ağ/internet).
  sent,

  /// Yakındaki en az bir telefona (aracı) aktarıldı.
  nearby,

  /// Sunucuya ulaştı (kendi internetimizle ya da bir aracı üzerinden).
  server,

  /// Yetkili bir alıcı (arkadaş, rehber/acente) çağrıyı aldı ve doğruladı.
  delivered,

  /// Alıcı çağrıyı gördüğünü bildirdi.
  seen,
}

/// Kendi etkin SOS'umuz.
class OwnSos {
  OwnSos({
    required this.id,
    required this.kind,
    required this.startedAt,
    this.seq = 0,
    this.cancelled = false,
    this.fix,
    this.battery,
    this.charging = false,
  });

  final String id;
  SosKind kind;
  final DateTime startedAt;
  int seq;
  bool cancelled;
  DateTime? cancelledAt;
  SosFix? fix;
  int? battery;
  bool charging;

  /// Hiçbir kitle yok: arkadaş yok ve acente anahtarı yok (yalnız arama/SMS kalır).
  bool noAudience = false;
  final Map<SosStage, DateTime> stages = {};

  /// Çağrıyı alan/gören kişiler: imza anahtarı → (ad, rol, en yüksek aşama).
  final Map<String, (String, int, int)> helpers = {};

  /// Kendi paketlerimizin kimlikleri (sunucuda başkası bırakmış mı diye bakmak için).
  final Set<String> packetIds = {};

  Map<String, Object?> toJson() => {
        'id': id,
        'k': kind.code,
        'st': startedAt.millisecondsSinceEpoch,
        'seq': seq,
        'c': cancelled,
        'ca': cancelledAt?.millisecondsSinceEpoch,
        if (fix != null) 'f': [fix!.lat, fix!.lon, fix!.accuracy, fix!.at.millisecondsSinceEpoch],
        'b': battery,
        'ch': charging,
        'na': noAudience,
        'sg': {for (final e in stages.entries) e.key.name: e.value.millisecondsSinceEpoch},
        'h': {for (final e in helpers.entries) e.key: [e.value.$1, e.value.$2, e.value.$3]},
        'p': packetIds.toList(),
      };

  static OwnSos? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      final f = j['f'];
      final o = OwnSos(
        id: j['id'] as String,
        kind: SosKind.fromCode(j['k'] as String?),
        startedAt: DateTime.fromMillisecondsSinceEpoch((j['st'] as num).toInt()),
        seq: (j['seq'] as num?)?.toInt() ?? 0,
        cancelled: j['c'] == true,
        fix: f is List && f.length == 4
            ? SosFix(
                lat: (f[0] as num).toDouble(),
                lon: (f[1] as num).toDouble(),
                accuracy: (f[2] as num).toInt(),
                at: DateTime.fromMillisecondsSinceEpoch((f[3] as num).toInt()))
            : null,
        battery: (j['b'] as num?)?.toInt(),
        charging: j['ch'] == true,
      );
      o.cancelledAt = j['ca'] == null ? null : DateTime.fromMillisecondsSinceEpoch((j['ca'] as num).toInt());
      o.noAudience = j['na'] == true;
      final sg = j['sg'];
      if (sg is Map) {
        for (final e in sg.entries) {
          final st = SosStage.values.where((s) => s.name == e.key);
          if (st.isNotEmpty) o.stages[st.first] = DateTime.fromMillisecondsSinceEpoch((e.value as num).toInt());
        }
      }
      final h = j['h'];
      if (h is Map) {
        for (final e in h.entries) {
          final v = e.value;
          if (v is List && v.length == 3) o.helpers['${e.key}'] = ('${v[0]}', (v[1] as num).toInt(), (v[2] as num).toInt());
        }
      }
      for (final p in (j['p'] as List? ?? const [])) {
        o.packetIds.add('$p');
      }
      return o;
    } catch (_) {
      return null;
    }
  }
}

/// Bluetooth, yerel ağ ya da kutudan (sunucu) gelen, bize yönelik SOS.
class MeshSosAlert {
  MeshSosAlert({
    required this.id,
    required this.plain,
    required this.viaAgency,
    required this.friendId,
    required this.epoch,
    required this.lastTs,
    required this.lastSeq,
    required this.source,
    required this.hops,
    required this.receivedAt,
    this.cancelled = false,
  });

  final String id;
  SosPlain plain;
  final bool viaAgency;

  /// Arkadaş kitlesinden geldiyse arkadaşın kimliği ve gönderen anahtarı dönemi.
  final String? friendId;
  final int epoch;
  int lastTs;
  int lastSeq;
  FixSource source;
  int hops;
  DateTime receivedAt;
  bool cancelled;

  /// İmza anahtarı bu kişiye ait mi: arkadaşta zarfla öğrenilen anahtar, acentede sunucudaki
  /// `sos_pubs` kaydı. null: henüz doğrulanamadı (internet yok).
  bool? identityVerified;
  bool seenByMe = false;
  bool deliveredAckSent = false;
  bool relayedToServer = false;

  /// Başka yardımcılar (alındılar): imza anahtarı → (ad, aşama).
  final Map<String, (String, int)> helpers = {};

  String get name => plain.name;
  DateTime get updatedAt => DateTime.fromMillisecondsSinceEpoch(lastTs * 1000);

  Map<String, Object?> toJson() => {
        'id': id,
        'pl': base64.encode(plain.encode()),
        'ag': viaAgency,
        'fr': friendId,
        'ep': epoch,
        'ts': lastTs,
        'sq': lastSeq,
        'src': source.name,
        'hp': hops,
        'rc': receivedAt.millisecondsSinceEpoch,
        'c': cancelled,
        'iv': identityVerified,
        'sm': seenByMe,
        'da': deliveredAckSent,
        'rs': relayedToServer,
        'h': {for (final e in helpers.entries) e.key: [e.value.$1, e.value.$2]},
      };

  static MeshSosAlert? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      final plain = SosPlain.decode(base64.decode(j['pl'] as String));
      if (plain == null) return null;
      final a = MeshSosAlert(
        id: j['id'] as String,
        plain: plain,
        viaAgency: j['ag'] == true,
        friendId: j['fr'] as String?,
        epoch: (j['ep'] as num?)?.toInt() ?? 0,
        lastTs: (j['ts'] as num).toInt(),
        lastSeq: (j['sq'] as num).toInt(),
        source: FixSource.values.firstWhere((s) => s.name == j['src'], orElse: () => FixSource.internet),
        hops: (j['hp'] as num?)?.toInt() ?? 0,
        receivedAt: DateTime.fromMillisecondsSinceEpoch((j['rc'] as num).toInt()),
        cancelled: j['c'] == true,
      );
      a.identityVerified = j['iv'] as bool?;
      a.seenByMe = j['sm'] == true;
      a.deliveredAckSent = j['da'] == true;
      a.relayedToServer = j['rs'] == true;
      final h = j['h'];
      if (h is Map) {
        for (final e in h.entries) {
          final v = e.value;
          if (v is List && v.length == 2) a.helpers['${e.key}'] = ('${v[0]}', (v[1] as num).toInt());
        }
      }
      return a;
    } catch (_) {
      return null;
    }
  }
}

sealed class SosMeshEvent {
  const SosMeshEvent();
}

class SosAlertReceived extends SosMeshEvent {
  final MeshSosAlert alert;
  const SosAlertReceived(this.alert);
}

class SosAlertCancelled extends SosMeshEvent {
  final MeshSosAlert alert;
  const SosAlertCancelled(this.alert);
}

/// Acente kitlesinden gelen çağrının imza anahtarı sunucudakiyle uyuşmadı (sahte): bildirimi kaldır.
class SosAlertRejected extends SosMeshEvent {
  final MeshSosAlert alert;
  const SosAlertRejected(this.alert);
}

class SosOwnStage extends SosMeshEvent {
  final SosStage stage;
  final String? by;
  const SosOwnStage(this.stage, {this.by});
}

/// SOS'u arkadaş takibinin bağlantı katmanına (Bluetooth, kafile aktarma, yerel ağ,
/// sunucu kutusu) bağlayan katman. Mevcut Firestore `sos_alerts` akışı ([SosController])
/// aynen sürer; bu katman ona internetsiz yollar ve aracı cihaz ekler.
///
/// Güvenlik:
///  - Paket AES-256-GCM ile kitle anahtarına şifreli ve Ed25519 ile imzalı; aktarıcılar
///    içeriği okuyamaz, değiştiremez.
///  - Aynı SOS'un yalnız daha yeni (zaman, sıra) paketi kabul edilir: yakalanıp yeniden
///    yayılan eski paket ya da iptal sonrası eski "etkin" paket durumu geri alamaz.
///  - Arkadaş kitlesinde imza anahtarı zarfla öğrenilen anahtarla aynı olmalı; acente
///    kitlesinde sunucudaki `sos_pubs/{uid}` ile karşılaştırılır. Uyuşmazsa paket atılır.
class SosMesh extends ChangeNotifier {
  SosMesh({required this.engine, FriendVaultStorage? storage, DateTime Function()? clock})
      : _storage = storage ?? const SecureFriendVaultStorage(key: 'sos_mesh_v1'),
        _now = clock ?? DateTime.now;

  final FriendEngine engine;
  final FriendVaultStorage _storage;
  final DateTime Function() _now;

  SosRelayBackend backend = const NoSosRelayBackend();

  /// Personel aracı: acente kitlesinden gelen doğrulanmış SOS'u `sos_alerts`'e taşır.
  Future<bool> Function(MeshSosAlert alert, {required bool cancelled})? staffRelay;

  /// Yeni kendi paketimiz var: taşımalar hemen yaysın.
  void Function()? onOwnPacket;

  String uid = '';
  String name = '';
  String agencyId = '';
  bool isStaff = false;
  SenderKeyMaterial? _agency;
  bool get hasAgencyKey => _agency != null;

  OwnSos? own;
  final Map<String, MeshSosAlert> alerts = {};
  final Map<String, (int, int)> _last = {};
  final Set<String> _uploaded = {};

  final _events = StreamController<SosMeshEvent>.broadcast();
  Stream<SosMeshEvent> get events => _events.stream;

  bool _loaded = false;
  Timer? _saveTimer;

  int get _nowSec => _now().millisecondsSinceEpoch ~/ 1000;

  static const alertTtl = Duration(hours: 12);
  static const _ownCancelLinger = Duration(minutes: 30);

  bool get ownActive => own != null && !own!.cancelled;

  /// Ekranda: etkin (iptal edilmemiş) gelen çağrılar, yeniden eskiye.
  List<MeshSosAlert> get activeAlerts =>
      alerts.values.where((a) => !a.cancelled).toList()..sort((a, b) => b.lastTs - a.lastTs);

  // ---------------------------------------------------------------- kalıcılık

  Future<void> load() async {
    if (_loaded) return;
    try {
      final raw = await _storage.read();
      if (raw != null && raw.isNotEmpty) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        own = OwnSos.fromJson(j['own']);
        for (final a in (j['alerts'] as List? ?? const [])) {
          final v = MeshSosAlert.fromJson(a);
          if (v != null) alerts[v.id] = v;
        }
        final l = j['last'];
        if (l is Map) {
          for (final e in l.entries) {
            final v = e.value;
            if (v is List && v.length == 2) _last['${e.key}'] = ((v[0] as num).toInt(), (v[1] as num).toInt());
          }
        }
        for (final u in (j['up'] as List? ?? const [])) {
          _uploaded.add('$u');
        }
      }
    } catch (e) {
      debugPrint('SOS ağ durumu okunamadı: $e');
    }
    _loaded = true;
    engine.sosHandler = ingest;
    _cleanup();
  }

  void _save() {
    _saveTimer ??= Timer(const Duration(seconds: 1), flush);
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    while (_uploaded.length > 500) {
      _uploaded.remove(_uploaded.first);
    }
    try {
      await _storage.write(jsonEncode({
        'own': own?.toJson(),
        'alerts': alerts.values.map((a) => a.toJson()).toList(),
        'last': {for (final e in _last.entries) e.key: [e.value.$1, e.value.$2]},
        'up': _uploaded.toList(),
      }));
    } catch (e) {
      debugPrint('SOS ağ durumu yazılamadı: $e');
    }
  }

  /// Başka hesap açıldı: önceki hesabın SOS durumu silinir.
  Future<void> reset() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    own = null;
    alerts.clear();
    _last.clear();
    _uploaded.clear();
    _agency = null;
    _agencyTags.clear();
    agencyId = '';
    try {
      await _storage.wipe();
    } catch (_) {}
    notifyListeners();
  }

  bool _disposed = false;

  void _changed() {
    if (_disposed) return;
    _save();
    notifyListeners();
  }

  /// true: bir şey silindi.
  bool _cleanup() {
    final now = _now();
    final before = alerts.length + _last.length + (own == null ? 0 : 1);
    alerts.removeWhere((_, a) => now.difference(a.receivedAt) > alertTtl);
    // Tekrar koruması kaydı (iptal/kaldırılmış çağrı dahil) paket kabul süresi boyunca tutulur:
    // eski paket kaldırılmış çağrıyı yeniden açamasın.
    final nowSec = now.millisecondsSinceEpoch ~/ 1000;
    _last.removeWhere((k, v) => own?.id != k && !alerts.containsKey(k) && nowSec - v.$1 > alertTtl.inSeconds + 600);
    final o = own;
    if (o != null && o.cancelled && o.cancelledAt != null && now.difference(o.cancelledAt!) > _ownCancelLinger) {
      engine.relay.dropOwnSos(o.id);
      own = null;
    }
    return alerts.length + _last.length + (own == null ? 0 : 1) != before;
  }

  // ---------------------------------------------------------------- kimlik ve kitleler

  /// Oturum bilgisi. Acentesi olan kullanıcıda acente SOS anahtarı yüklenir.
  Future<void> configure({
    required String uid,
    required String name,
    required String agencyId,
    required bool isStaff,
  }) async {
    this.uid = uid;
    this.name = name;
    this.isStaff = isStaff;
    if (agencyId != this.agencyId) {
      this.agencyId = agencyId;
      _agency = null;
    }
    if (agencyId.isNotEmpty && _agency == null && backend.available) {
      try {
        final raw = await backend.agencyKey(agencyId);
        if (raw != null && raw.length == 32) {
          _agency = await FriendCrypto.audienceKey(raw, SosCrypto.agencyLabel);
          _agencyTags.clear();
        }
      } catch (e) {
        debugPrint('SOS acente anahtarı: $e');
      }
    }
    notifyListeners();
  }

  /// Test ve elle kurulum için.
  Future<void> setAgencyKeyRaw(Uint8List? raw) async {
    _agency = raw == null ? null : await FriendCrypto.audienceKey(raw, SosCrypto.agencyLabel);
    _agencyTags.clear();
  }

  final Map<int, String> _agencyTags = {};

  Future<String?> _agencyTag(int period) async {
    final k = _agency;
    if (k == null) return null;
    final c = _agencyTags[period];
    if (c != null) return c;
    while (_agencyTags.length > 8) {
      _agencyTags.remove(_agencyTags.keys.first);
    }
    return _agencyTags[period] = _hex(await FriendCrypto.sosTag(k, period, agency: true));
  }

  bool get _hasFriends => engine.friends.values.any((f) => f.status == FriendStatus.active);

  // ---------------------------------------------------------------- kendi SOS'umuz

  /// Yeni SOS başlatır (etkin olan varsa onu günceller).
  Future<OwnSos> start(SosKind kind, {SosFix? fix, int? battery, bool charging = false}) async {
    final cur = own;
    if (cur != null && !cur.cancelled) {
      await update(kind: kind, fix: fix, battery: battery, charging: charging);
      return cur;
    }
    if (cur != null) engine.relay.dropOwnSos(cur.id);
    final o = OwnSos(
      id: _hex(FriendCrypto.randomBytes(FriendPacket.sosIdBytes)),
      kind: kind,
      startedAt: _now(),
      fix: fix,
      battery: battery,
      charging: charging,
    );
    own = o;
    await _emitOwn();
    return o;
  }

  /// Konum/pil/tür değişti ya da düzenli yenileme.
  Future<void> update({SosKind? kind, SosFix? fix, int? battery, bool? charging}) async {
    final o = own;
    if (o == null || o.cancelled) return;
    if (kind != null) o.kind = kind;
    if (fix != null) o.fix = fix;
    if (battery != null) o.battery = battery;
    if (charging != null) o.charging = charging;
    await _emitOwn();
  }

  /// İptal bilgisi de aynı yollardan yayılır (alıcılarda çağrı "iptal edildi" olur).
  Future<void> cancel() async {
    final o = own;
    if (o == null || o.cancelled) return;
    o.cancelled = true;
    o.cancelledAt = _now();
    await _emitOwn();
  }

  int _lastOwnTs = 0;

  Future<void> _emitOwn() async {
    final o = own!;
    o.seq = (o.seq + 1) & 0xffff;
    var ts = _nowSec;
    if (ts < _lastOwnTs) ts = _lastOwnTs;
    _lastOwnTs = ts;
    final plain = SosPlain(
      kind: o.kind,
      battery: o.battery,
      charging: o.charging,
      lat: o.fix?.lat,
      lon: o.fix?.lon,
      accuracy: o.fix?.accuracy ?? 0,
      fixAt: o.fix?.at,
      startedAt: o.startedAt,
      uid: uid,
      name: name.isEmpty ? '-' : name,
      signPub: engine.signing.pub,
    );
    final packets = <Uint8List>[];
    if (_hasFriends) {
      packets.add(await SosCrypto.sealSos(
        key: engine.mySenderKey,
        agency: false,
        sosId: o.id,
        ts: ts,
        seq: o.seq,
        cancelled: o.cancelled,
        plain: plain,
        signer: engine.signing,
      ));
    }
    final ak = _agency;
    if (ak != null) {
      packets.add(await SosCrypto.sealSos(
        key: ak,
        agency: true,
        sosId: o.id,
        ts: ts,
        seq: o.seq,
        cancelled: o.cancelled,
        plain: plain,
        signer: engine.signing,
      ));
    }
    o.noAudience = packets.isEmpty;
    for (final p in packets) {
      final id = engine.relay.add(p, own: true);
      if (id != null) o.packetIds.add(id);
    }
    while (o.packetIds.length > 200) {
      o.packetIds.remove(o.packetIds.first);
    }
    if (packets.isNotEmpty) o.stages.putIfAbsent(SosStage.sent, _now);
    onOwnPacket?.call();
    _changed();
    if (_online) {
      for (final p in packets) {
        unawaited(_upload(p, own: true));
      }
    }
  }

  void _ownStage(SosStage s, {String? by}) {
    final o = own;
    if (o == null) return;
    if (o.stages.containsKey(s)) return;
    o.stages[s] = _now();
    if (!_disposed) _events.add(SosOwnStage(s, by: by));
    _changed();
  }

  /// Taşıma, kendi SOS paketimizi gerçek bir eşe (Bluetooth bağlantısı ya da yerel ağda
  /// görülen telefon) verdiğinde çağrılır.
  void markNearby() {
    if (own != null) _ownStage(SosStage.nearby);
  }

  /// Sunucuya kendi yolumuzla (Firestore `sos_alerts`) ulaştı.
  void markServer() => _ownStage(SosStage.server);

  /// Firestore'da rehber "gördüm" dedi.
  void markSeenByStaff(String name) {
    final o = own;
    if (o == null) return;
    o.helpers['fs:$name'] = (name, SosAckRole.staff, SosAckStage.seen);
    _ownStage(SosStage.delivered, by: name);
    _ownStage(SosStage.seen, by: name);
  }

  /// Bu SOS'un paketi kendi kitlelerimizden birine mi ait (kendi yankımız).
  bool _isOwnPacket(String sosId) => own?.id == sosId;

  // ---------------------------------------------------------------- gelen paket

  /// [FriendEngine.ingest] SOS ve alındı paketlerini buraya verir (aktarma deposuna zaten
  /// eklenmiştir). Bize yönelik değilse yalnız aracı görevi: internet varsa kutuya bırak.
  Future<void> ingest(Uint8List p, FixSource source) async {
    if (!_loaded) return;
    final type = FriendPacket.typeOf(p);
    final sosId = FriendPacket.sosIdOf(p);
    if (type == FriendPacket.typeSos) {
      if (!_isOwnPacket(sosId)) await _onSos(p, source);
    } else {
      await _onAck(p, sosId);
    }
    // Aracı: okunamayan (ya da bize ait olmayan) paket de sunucuya taşınır.
    if (_online && source != FixSource.internet) unawaited(_upload(p));
  }

  Future<bool> _onSos(Uint8List p, FixSource source) async {
    final ts = FriendPacket.timeOf(p);
    final period = FriendCrypto.periodOf(ts);
    final tag = _hex(FriendPacket.tagOf(p));
    final agency = FriendPacket.sosFlagsOf(p) & FriendPacket.sosFlagAgency != 0;
    SenderKeyMaterial? key;
    String? friendId;
    var epoch = 0;
    if (agency) {
      if (tag == await _agencyTag(period)) key = _agency;
    } else {
      final hit = (await engine.sosTable(period, (k, per) => FriendCrypto.sosTag(k, per, agency: false)))[tag];
      if (hit != null) {
        friendId = hit.$1;
        epoch = hit.$2;
        key = await engine.senderOf(hit.$1, hit.$2);
      }
    }
    if (key == null) return false;
    // Kabul penceresi: çağrı ömründen eski ya da ileri tarihli paket işlenmez.
    final nowSec = _nowSec;
    if (ts < nowSec - alertTtl.inSeconds || ts > nowSec + 600) return true;
    final o = await SosCrypto.openSos(p, key);
    if (o == null) return false; // sahte ya da bozuk
    if (o.agency != agency) return false;
    final pub = b64u(o.plain.signPub);
    if (pub == b64u(engine.signing.pub)) return false; // kendi paketimizin yankısı

    bool? verified;
    if (friendId != null) {
      final known = engine.friends[friendId]?.signPub;
      if (known != null) {
        if (b64u(known) != pub) return false; // başka bir arkadaş bu kişi adına SOS üretemez
        verified = true;
      }
    }

    // Personel ya da arkadaş değilsek (acente kitlesindeki diğer misafir): yalnız aktarırız;
    // başkasının çağrısı (konumu) bu telefonda saklanmaz.
    final forMe = friendId != null || isStaff;
    if (!forMe) return true;

    final existing = alerts[o.sosId];
    // Aynı SOS'u farklı bir imza anahtarı "güncelleyemez" (tekrar kaydını da ilerletemez).
    if (existing != null && b64u(existing.plain.signPub) != pub) return true;

    // Tekrar koruması: yalnız daha yeni (zaman, sıra).
    final last = _last[o.sosId];
    if (last != null && (o.ts < last.$1 || (o.ts == last.$1 && o.seq <= last.$2))) return true;
    if (existing == null && last != null) return true; // kaldırılmış çağrı yeniden açılmaz
    _last[o.sosId] = (o.ts, o.seq);

    final fresh = existing == null;
    final a = existing ??
        MeshSosAlert(
          id: o.sosId,
          plain: o.plain,
          viaAgency: agency,
          friendId: friendId,
          epoch: epoch,
          lastTs: o.ts,
          lastSeq: o.seq,
          source: source,
          hops: o.hops,
          receivedAt: _now(),
        );
    if (!fresh) {
      a.plain = o.plain;
      a.lastTs = o.ts;
      a.lastSeq = o.seq;
      a.source = source;
      a.hops = o.hops;
      a.receivedAt = _now();
    }
    a.identityVerified ??= verified;
    final wasCancelled = a.cancelled;
    a.cancelled = o.cancelled;
    alerts[a.id] = a;

    if (fresh && !a.cancelled && _allowNotify(a)) _events.add(SosAlertReceived(a));
    if (a.cancelled && !wasCancelled && !fresh) _events.add(SosAlertCancelled(a));
    if (!a.cancelled && !a.deliveredAckSent) {
      a.deliveredAckSent = true;
      await _sendAck(a, SosAckStage.delivered);
    }
    if (agency && a.identityVerified == null && _online) unawaited(_verifyAgencyIdentity(a));
    await _maybeRelayToServer(a);
    _changed();
    return true;
  }

  final List<DateTime> _unverifiedNotifs = [];

  /// Doğrulanamamış (acente kitlesi, internetsiz) çağrı bildirimi: 10 dakikada en çok 3
  /// (kafileden biri sahte çağrı yağdırırsa rehberin telefonu susmadan çalmasın).
  bool _allowNotify(MeshSosAlert a) {
    if (!a.viaAgency || a.identityVerified == true) return true;
    final now = _now();
    _unverifiedNotifs.removeWhere((t) => now.difference(t) > const Duration(minutes: 10));
    if (_unverifiedNotifs.length >= 3) return false;
    _unverifiedNotifs.add(now);
    return true;
  }

  Future<void> _verifyAgencyIdentity(MeshSosAlert a) async {
    try {
      final pub = await backend.signPubOf(a.plain.uid);
      if (pub == null) return;
      a.identityVerified = pub == b64u(a.plain.signPub);
      if (a.identityVerified == false) {
        // Kafileden biri başka bir hacı adına SOS üretmeye çalıştı: gösterilmez, taşınmaz.
        // Tekrar kaydı da silinir ki gerçek sahibin paketleri engellenmesin.
        alerts.remove(a.id);
        _last.remove(a.id);
        if (!_disposed) _events.add(SosAlertRejected(a));
      } else {
        await _maybeRelayToServer(a);
      }
      _changed();
    } catch (_) {}
  }

  Future<void> _maybeRelayToServer(MeshSosAlert a) async {
    final relay = staffRelay;
    if (relay == null || !isStaff || !a.viaAgency || !_online) return;
    if (a.identityVerified != true) return;
    try {
      final ok = await relay(a, cancelled: a.cancelled);
      if (ok && !a.relayedToServer) {
        a.relayedToServer = true;
        await _sendAck(a, SosAckStage.server);
      }
    } catch (e) {
      debugPrint('SOS sunucuya aktarılamadı: $e');
    }
  }

  Future<SenderKeyMaterial?> _keyFor(MeshSosAlert a) async {
    if (a.viaAgency) return _agency;
    final f = a.friendId;
    if (f == null) return null;
    try {
      return await engine.senderOf(f, a.epoch);
    } catch (_) {
      return null;
    }
  }

  Future<void> _sendAck(MeshSosAlert a, int stage) async {
    final key = await _keyFor(a);
    if (key == null) return;
    final p = await SosCrypto.sealAck(
      key: key,
      agency: a.viaAgency,
      sosId: a.id,
      ts: _nowSec,
      plain: SosAckPlain(
        stage: stage,
        role: a.viaAgency ? SosAckRole.staff : SosAckRole.friend,
        name: name.isEmpty ? '-' : name,
        signPub: engine.signing.pub,
      ),
      signer: engine.signing,
    );
    engine.relay.add(p, own: true);
    onOwnPacket?.call();
    if (_online) unawaited(_upload(p, own: true));
  }

  /// "Gördüm": alıcı, yardım isteyene ve diğer yardımcılara bildirir.
  Future<void> acknowledge(String alertId) async {
    final a = alerts[alertId];
    if (a == null || a.seenByMe) return;
    a.seenByMe = true;
    await _sendAck(a, SosAckStage.seen);
    _changed();
  }

  /// Ekrandan kaldır (iptal edilmiş ya da çözülmüş çağrı). Tekrar kaydı kalır.
  void dismiss(String alertId) {
    alerts.remove(alertId);
    _changed();
  }

  Future<bool> _onAck(Uint8List p, String sosId) async {
    final o = own;
    if (o != null && o.id == sosId) {
      for (final (key, agency) in [
        if (_hasFriends || engine.friends.isNotEmpty) (engine.mySenderKey, false),
        if (_agency != null) (_agency!, true),
      ]) {
        final ack = await SosCrypto.openAck(p, key);
        if (ack == null) continue;
        final pub = b64u(ack.signPub);
        if (pub == b64u(engine.signing.pub)) return true;
        var who = ack.name;
        if (!agency) {
          // Arkadaş kitlesi: alındıyı gönderen gerçekten bir arkadaşımız mı (imza anahtarı).
          final f = engine.friends.values.where((f) => f.signPub != null && b64u(f.signPub!) == pub);
          if (f.isEmpty) continue;
          who = f.first.name;
        } else {
          // Acente anahtarı kafilede ortak: alındıyı gönderenin personel olduğu internetsiz
          // doğrulanamaz. Ad gösterilir ama "doğrulanmadı" diye işaretlenir.
          who = SosStrings.unverifiedName(ack.name);
        }
        final prev = o.helpers[pub];
        if (prev == null || prev.$3 < ack.stage) o.helpers[pub] = (who, ack.role, ack.stage);
        // "Sunucuya ulaştı" alındıyla işaretlenmez: yalnız kendi yüklememiz, kutuda başkasının
        // bıraktığı kopya ya da Firestore belgesi (taklit edilemeyen kanıtlar).
        if (ack.stage >= SosAckStage.delivered) _ownStage(SosStage.delivered, by: who);
        if (ack.stage >= SosAckStage.seen) _ownStage(SosStage.seen, by: who);
        _changed();
        return true;
      }
      return false;
    }
    final a = alerts[sosId];
    if (a == null) return false;
    final key = await _keyFor(a);
    if (key == null) return false;
    final ack = await SosCrypto.openAck(p, key);
    if (ack == null) return false;
    final pub = b64u(ack.signPub);
    if (pub == b64u(engine.signing.pub)) return true;
    final prev = a.helpers[pub];
    if (prev == null || prev.$2 < ack.stage) a.helpers[pub] = (ack.name, ack.stage);
    _changed();
    return true;
  }

  // ---------------------------------------------------------------- sunucu kutusu

  bool _online = false;
  bool get online => _online;
  StreamSubscription<bool>? _connSub;
  final Map<String, StreamSubscription<List<SosRelayEntry>>> _watch = {};
  bool _signPublished = false;

  /// Arkadaş takibi açık olmasa da (oturum varsa) çevrimiçi kutu dinlenir: yardım
  /// çağrısı internetle de ulaşsın.
  void goOnline(Stream<bool> connected) {
    _connSub?.cancel();
    if (!backend.available) return;
    _connSub = connected.listen((c) {
      final was = _online;
      _online = c;
      if (c && !was) unawaited(syncOnline());
      if (!c) _online = false;
      if (!_disposed) notifyListeners();
    });
  }

  Future<void> goOffline() async {
    await _connSub?.cancel();
    _connSub = null;
    for (final s in _watch.values) {
      await s.cancel();
    }
    _watch.clear();
    _online = false;
    _signPublished = false;
  }

  /// İnternet geri geldi: bekleyen SOS/alındı paketleri kutuya, imza anahtarı sunucuya,
  /// kitle kutuları dinlenir. Etkin SOS varsa son durumu da tekrar gönderilir.
  Future<void> syncOnline() async {
    if (!_online) return;
    if (!_signPublished && uid.isNotEmpty) {
      try {
        await backend.publishSignPub(b64u(engine.signing.pub));
        _signPublished = true;
      } catch (e) {
        debugPrint('SOS imza anahtarı yayınlanamadı: $e');
      }
    }
    if (_agency == null && agencyId.isNotEmpty) {
      await configure(uid: uid, name: name, agencyId: agencyId, isStaff: isStaff);
      if (ownActive) await _emitOwn(); // acente kitlesi artık var
    }
    for (final p in engine.relay.sosPackets) {
      final mine = own?.packetIds.contains(FriendPacket.idOf(p)) ?? false;
      await _upload(p, own: mine);
    }
    for (final a in alerts.values.toList()) {
      if (a.viaAgency && a.identityVerified == null) await _verifyAgencyIdentity(a);
      await _maybeRelayToServer(a);
    }
    await resubscribe();
  }

  Future<void> _upload(Uint8List p, {bool own = false}) async {
    if (!backend.available) return;
    final pid = FriendPacket.idOf(p);
    if (_uploaded.contains(pid)) {
      if (own) _ownStage(SosStage.server);
      return;
    }
    try {
      await backend.upload(_hex(FriendPacket.tagOf(p)), pid, base64.encode(p));
      _uploaded.add(pid);
      if (own && FriendPacket.typeOf(p) == FriendPacket.typeSos) _ownStage(SosStage.server);
      _save();
    } catch (e) {
      debugPrint('SOS kutuya bırakılamadı: $e');
    }
  }

  /// Dinlenecek etiketler: kendi SOS'umuzun kitleleri (alındılar ve aracıların bıraktığı
  /// kopyalar), arkadaşlarımızın SOS etiketleri ve (personel/misafir) acente etiketi.
  /// Etiketler saatlik döner; bu yüzden düzenli çağrılır.
  Future<void> resubscribe() async {
    if (!_online) return;
    final now = _nowSec;
    final periods = {FriendCrypto.periodOf(now), FriendCrypto.periodOf(now - FriendCrypto.tagPeriod)};
    final want = <String>{};
    for (final per in periods) {
      if (ownActive || own != null) {
        if (_hasFriends) want.add(_hex(await FriendCrypto.sosTag(engine.mySenderKey, per, agency: false)));
      }
      for (final f in engine.friends.values.toList()) {
        if (f.status != FriendStatus.active) continue;
        for (final ep in f.senderKeys.keys.toList()) {
          want.add(_hex(await FriendCrypto.sosTag(await engine.senderOf(f.id, ep), per, agency: false)));
        }
      }
      final at = await _agencyTag(per);
      if (at != null && (isStaff || own != null || alerts.values.any((a) => a.viaAgency))) want.add(at);
    }
    for (final t in _watch.keys.where((t) => !want.contains(t)).toList()) {
      await _watch.remove(t)?.cancel();
    }
    for (final t in want) {
      _watch.putIfAbsent(
        t,
        () => backend.watch(t).listen(
              _onBox,
              onError: (Object e) => debugPrint('SOS kutu dinleme: $e'),
            ),
      );
    }
  }

  void _onBox(List<SosRelayEntry> entries) {
    for (final e in entries) {
      final o = own;
      if (o != null && o.packetIds.contains(e.pid) && e.by != uid && e.by.isNotEmpty) {
        // Bizim SOS'umuzu bir aracı sunucuya taşımış.
        _ownStage(SosStage.server);
      }
      _uploaded.add(e.pid);
      try {
        unawaited(engine
            .ingest(Uint8List.fromList(base64.decode(e.packet)), FixSource.internet)
            .catchError((Object err) => debugPrint('SOS kutu paketi: $err')));
      } catch (_) {}
    }
  }

  /// Düzenli bakım (sağlayıcının 60 sn'lik zamanlayıcısı).
  Future<void> tick() async {
    if (_disposed) return;
    final changed = _cleanup();
    await resubscribe();
    if (changed) _changed();
  }

  static String _hex(List<int> b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    _connSub?.cancel();
    for (final s in _watch.values) {
      s.cancel();
    }
    _events.close();
    if (engine.sosHandler == ingest) engine.sosHandler = null;
    super.dispose();
  }
}
