import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;

/// Konum hangi yoldan geldi.
enum FixSource { internet, bluetooth, yerelAg }

/// Konumun tazeliği. Eski konum hiçbir zaman canlı gibi gösterilmez.
enum Freshness { live, recent, stale }

String b64u(List<int> b) => base64Url.encode(b).replaceAll('=', '');
Uint8List unb64u(String s) {
  final pad = (4 - s.length % 4) % 4;
  return Uint8List.fromList(base64Url.decode(s + '=' * pad));
}

/// Bir arkadaşın bilinen son konumu.
class FriendFix {
  final double lat;
  final double lon;
  final int accuracy;

  /// Konumun ölçüldüğü an (gönderen saatine göre).
  final DateTime fixTime;

  /// Bu cihaza ulaştığı an.
  final DateTime receivedAt;
  final FixSource source;

  /// Kaç telefon üzerinden aktarıldı (0: doğrudan).
  final int hops;
  final bool paused;
  final bool moving;

  const FriendFix({
    required this.lat,
    required this.lon,
    required this.accuracy,
    required this.fixTime,
    required this.receivedAt,
    required this.source,
    this.hops = 0,
    this.paused = false,
    this.moving = false,
  });

  static const liveFor = Duration(minutes: 2);
  static const recentFor = Duration(minutes: 15);

  Freshness freshness([DateTime? now]) {
    final age = (now ?? DateTime.now()).difference(fixTime);
    if (paused) return age <= recentFor ? Freshness.recent : Freshness.stale;
    if (age <= liveFor) return Freshness.live;
    if (age <= recentFor) return Freshness.recent;
    return Freshness.stale;
  }

  Map<String, Object> toJson() => {
        'lat': lat,
        'lon': lon,
        'acc': accuracy,
        'ft': fixTime.millisecondsSinceEpoch,
        'rt': receivedAt.millisecondsSinceEpoch,
        'src': source.name,
        'hop': hops,
        'p': paused,
        'm': moving,
      };

  static FriendFix? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return FriendFix(
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        accuracy: (j['acc'] as num?)?.toInt() ?? 0,
        fixTime: DateTime.fromMillisecondsSinceEpoch((j['ft'] as num).toInt()),
        receivedAt: DateTime.fromMillisecondsSinceEpoch((j['rt'] as num).toInt()),
        source: FixSource.values.firstWhere((s) => s.name == j['src'], orElse: () => FixSource.internet),
        hops: (j['hop'] as num?)?.toInt() ?? 0,
        paused: j['p'] == true,
        moving: j['m'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

enum FriendStatus {
  /// Karşı tarafın onayı bekleniyor (biz istek gönderdik).
  pending,
  active,
}

/// Arkadaş kaydı. Kimlik: X25519 açık anahtarı ([id] = base64url).
class Friend {
  final Uint8List pub;
  String uid;
  String name;
  FriendStatus status;

  /// Arkadaşın gönderen anahtarları (dönem → ham anahtar). En çok son iki dönem tutulur.
  final Map<int, Uint8List> senderKeys;
  final DateTime addedAt;
  FriendFix? lastFix;
  bool alertsEnabled;

  /// Arkadaşın Ed25519 imza açık anahtarı (ilk zarfta öğrenilir, sonra değişmez).
  Uint8List? signPub;

  Friend({
    required this.pub,
    required this.uid,
    required this.name,
    required this.status,
    Map<int, Uint8List>? senderKeys,
    DateTime? addedAt,
    this.lastFix,
    this.alertsEnabled = true,
    this.signPub,
  })  : senderKeys = senderKeys ?? {},
        addedAt = addedAt ?? DateTime.now();

  String get id => b64u(pub);

  void putSenderKey(int epoch, Uint8List key) {
    senderKeys[epoch] = key;
    if (senderKeys.length > 2) {
      final keep = (senderKeys.keys.toList()..sort()).reversed.take(2).toSet();
      senderKeys.removeWhere((e, _) => !keep.contains(e));
    }
  }

  Map<String, Object?> toJson() => {
        'pub': b64u(pub),
        'uid': uid,
        'name': name,
        'status': status.name,
        'keys': {for (final e in senderKeys.entries) '${e.key}': b64u(e.value)},
        'added': addedAt.millisecondsSinceEpoch,
        'fix': lastFix?.toJson(),
        'alerts': alertsEnabled,
        if (signPub != null) 'sign': b64u(signPub!),
      };

  static Friend? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      final keys = <int, Uint8List>{};
      final k = j['keys'];
      if (k is Map) {
        for (final e in k.entries) {
          keys[int.parse('${e.key}')] = unb64u('${e.value}');
        }
      }
      return Friend(
        pub: unb64u(j['pub'] as String),
        uid: (j['uid'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        status: FriendStatus.values.firstWhere((s) => s.name == j['status'], orElse: () => FriendStatus.pending),
        senderKeys: keys,
        addedAt: DateTime.fromMillisecondsSinceEpoch((j['added'] as num?)?.toInt() ?? 0),
        lastFix: FriendFix.fromJson(j['fix']),
        alertsEnabled: j['alerts'] != false,
        signPub: j['sign'] is String ? unb64u(j['sign'] as String) : null,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Bize gelen, onay bekleyen arkadaşlık isteği.
class IncomingRequest {
  final Uint8List pub;
  String uid;
  String name;
  final String inviteId;
  final DateTime receivedAt;

  /// İsteyenin gönderen anahtarı (çevrimdışı istekte pakette, çevrimiçinde friend_keys ile gelir).
  int? epoch;
  Uint8List? senderKey;
  Uint8List? signPub;

  /// İsteyen, iddia ettiği açık anahtarın sahibi olduğunu kanıtladı mı: çevrimdışı istek
  /// zaten o anahtarla şifreli gelir; çevrimiçi istekte kanıt friend_keys zarfıdır.
  bool get verified => senderKey != null;

  IncomingRequest({
    required this.pub,
    required this.uid,
    required this.name,
    required this.inviteId,
    required this.receivedAt,
    this.epoch,
    this.senderKey,
    this.signPub,
  });

  String get id => b64u(pub);

  Map<String, Object?> toJson() => {
        'pub': b64u(pub),
        'uid': uid,
        'name': name,
        'inv': inviteId,
        'at': receivedAt.millisecondsSinceEpoch,
        'ep': epoch,
        'sk': senderKey == null ? null : b64u(senderKey!),
        'sg': signPub == null ? null : b64u(signPub!),
      };

  static IncomingRequest? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return IncomingRequest(
        pub: unb64u(j['pub'] as String),
        uid: (j['uid'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        inviteId: (j['inv'] as String?) ?? '',
        receivedAt: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
        epoch: (j['ep'] as num?)?.toInt(),
        senderKey: j['sk'] == null ? null : unb64u(j['sk'] as String),
        signPub: j['sg'] == null ? null : unb64u(j['sg'] as String),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Bizim oluşturduğumuz davet (QR veya kod). Süreli ve tek kullanımlık.
class FriendInvite {
  final String id;
  final String secret;
  final DateTime expiresAt;

  /// Arkadaşlık kodu (8 karakter) varsa. Kod yalnız sunucuda aramaya yarar; davetin sırrı
  /// her zaman rastgele ve uzundur ([secret]).
  final String? code;
  bool used;

  FriendInvite({required this.id, required this.secret, required this.expiresAt, this.code, this.used = false});

  static const validFor = Duration(minutes: 10);

  bool isValid([DateTime? now]) => !used && (now ?? DateTime.now()).isBefore(expiresAt);

  Map<String, Object?> toJson() => {'id': id, 's': secret, 'e': expiresAt.millisecondsSinceEpoch, 'c': code, 'u': used};

  static FriendInvite? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return FriendInvite(
        id: j['id'] as String,
        secret: j['s'] as String,
        expiresAt: DateTime.fromMillisecondsSinceEpoch((j['e'] as num).toInt()),
        code: j['c'] as String?,
        used: j['u'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// QR içeriği: `rihven://arkadas?v=1&u=<uid>&n=<ad>&k=<açık anahtar>&i=<davet>&s=<sır>&e=<bitiş sn>`
class FriendQr {
  final String uid;
  final String name;
  final Uint8List pub;
  final String inviteId;
  final String secret;
  final DateTime expiresAt;

  const FriendQr({
    required this.uid,
    required this.name,
    required this.pub,
    required this.inviteId,
    required this.secret,
    required this.expiresAt,
  });

  static const scheme = 'rihven';
  static const host = 'arkadas';

  String encode() => Uri(scheme: scheme, host: host, queryParameters: {
        'v': '1',
        'u': uid,
        'n': name,
        'k': b64u(pub),
        'i': inviteId,
        's': secret,
        'e': '${expiresAt.millisecondsSinceEpoch ~/ 1000}',
      }).toString();

  static FriendQr? tryParse(String raw) {
    try {
      final u = Uri.parse(raw.trim());
      if (u.scheme != scheme || u.host != host) return null;
      final q = u.queryParameters;
      if (q['v'] != '1') return null;
      final pub = unb64u(q['k'] ?? '');
      final inv = q['i'] ?? '';
      final sec = q['s'] ?? '';
      final e = int.tryParse(q['e'] ?? '');
      if (pub.length != 32 || inv.length < 8 || inv.length > 16 || sec.length < 16 || sec.length > 32 || e == null) return null;
      final name = (q['n'] ?? '').trim();
      return FriendQr(
        uid: q['u'] ?? '',
        name: name.length > 60 ? name.substring(0, 60) : name,
        pub: pub,
        inviteId: inv,
        secret: sec,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(e * 1000),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Yerel arkadaş grubu (Aile, Arkadaşlar veya özel). Sunucuya gitmez.
class FriendGroup {
  final String id;
  String name;
  final Set<String> members;
  FriendGroup({required this.id, required this.name, Set<String>? members}) : members = members ?? {};

  Map<String, Object> toJson() => {'id': id, 'name': name, 'm': members.toList()};

  static FriendGroup? fromJson(Object? j) {
    if (j is! Map) return null;
    final m = j['m'];
    return FriendGroup(
      id: '${j['id']}',
      name: '${j['name']}',
      members: m is List ? m.map((e) => '$e').toSet() : {},
    );
  }
}

/// Buluşma noktası. [fromId] boşsa bizim belirlediğimiz nokta.
class MeetingPoint {
  final double lat;
  final double lon;
  final String label;
  final DateTime until;
  final String fromId;
  const MeetingPoint({required this.lat, required this.lon, required this.label, required this.until, this.fromId = ''});

  bool get mine => fromId.isEmpty;
  bool isActive([DateTime? now]) => (now ?? DateTime.now()).isBefore(until);

  Map<String, Object> toJson() =>
      {'lat': lat, 'lon': lon, 'l': label, 'u': until.millisecondsSinceEpoch, 'f': fromId};

  static MeetingPoint? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return MeetingPoint(
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        label: '${j['l'] ?? ''}',
        until: DateTime.fromMillisecondsSinceEpoch((j['u'] as num).toInt()),
        fromId: '${j['f'] ?? ''}',
      );
    } catch (_) {
      return null;
    }
  }
}

enum SharingMode { active, paused, off }

/// Paylaşım ayarı. [until] doluysa geçici paylaşım: o an gelince duraklar.
class SharingSettings {
  final SharingMode mode;
  final DateTime? until;
  const SharingSettings(this.mode, [this.until]);

  static const initial = SharingSettings(SharingMode.off);

  /// Geçici paylaşımın süresi dolduysa duraklatılmış sayılır.
  SharingMode effective([DateTime? now]) {
    if (mode == SharingMode.active && until != null && !(now ?? DateTime.now()).isBefore(until!)) {
      return SharingMode.paused;
    }
    return mode;
  }

  Map<String, Object?> toJson() => {'m': mode.name, 'u': until?.millisecondsSinceEpoch};

  static SharingSettings fromJson(Object? j) {
    if (j is! Map) return initial;
    final m = SharingMode.values.firstWhere((s) => s.name == j['m'], orElse: () => SharingMode.off);
    final u = j['u'];
    return SharingSettings(m, u is int ? DateTime.fromMillisecondsSinceEpoch(u) : null);
  }
}

/// Açık anahtarın kısa güvenlik kodu ("AB12 CD34 EF56"): iki telefon karşılaştırarak
/// doğru kişiyi eklediğini görebilir.
String fingerprintOf(Uint8List pub) {
  final h = hash.sha256.convert(pub).bytes;
  const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final sb = StringBuffer();
  for (var i = 0; i < 12; i++) {
    if (i > 0 && i % 4 == 0) sb.write(' ');
    sb.write(a[h[i] % a.length]);
  }
  return sb.toString();
}
