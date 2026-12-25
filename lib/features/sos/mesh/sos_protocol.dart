import 'dart:convert';
import 'dart:typed_data';

import '../../arkadas_takibi/crypto/friend_crypto.dart';
import '../../arkadas_takibi/protocol/friend_packet.dart';

/// Acil durum türü. [code] Firestore `sos_type` alanı ile aynıdır.
enum SosKind {
  lost('lost'),
  health('health'),
  separated('separated'),
  unsafe('unsafe'),
  other('other');

  const SosKind(this.code);
  final String code;

  static SosKind fromCode(String? c) => SosKind.values.firstWhere((k) => k.code == c, orElse: () => SosKind.lost);
}

/// SOS düz metni (şifrelenmeden önce). Paket en çok 255 bayt olsun diye alanlar kısıtlı.
///
/// Biçim: sürüm(1) tür(1) pil(1; 255 = bilinmiyor) bayrak(1: konum var, şarjda)
///        enlem(i32 ×1e7) boylam(i32) doğruluk(u16 m) konum zamanı(u32 sn) başlangıç(u32 sn)
///        uid(≤40) ad(≤32) imza açık anahtarı(32)
class SosPlain {
  final SosKind kind;
  final int? battery;
  final bool charging;
  final double? lat;
  final double? lon;
  final int accuracy;

  /// Son konum ölçümünün zamanı (konum alınamıyorsa son bilinen konumun zamanı).
  final DateTime? fixAt;
  final DateTime startedAt;
  final String uid;
  final String name;
  final Uint8List signPub;

  const SosPlain({
    required this.kind,
    this.battery,
    this.charging = false,
    this.lat,
    this.lon,
    this.accuracy = 0,
    this.fixAt,
    required this.startedAt,
    required this.uid,
    required this.name,
    required this.signPub,
  });

  bool get hasLocation => lat != null && lon != null;

  static const _version = 1;
  static const maxUidBytes = 40;
  static const maxNameBytes = 32;

  Uint8List encode() {
    final b = BytesBuilder(copy: false);
    final head = Uint8List(4 + 4 + 4 + 2 + 4 + 4);
    final d = ByteData.sublistView(head);
    head[0] = _version;
    head[1] = kind.index;
    head[2] = battery == null ? 255 : battery!.clamp(0, 100);
    head[3] = (hasLocation ? 1 : 0) | (charging ? 2 : 0);
    d.setInt32(4, hasLocation ? (lat! * 1e7).round() : 0);
    d.setInt32(8, hasLocation ? (lon! * 1e7).round() : 0);
    d.setUint16(12, accuracy.clamp(0, 65535));
    d.setUint32(14, fixAt == null ? 0 : fixAt!.millisecondsSinceEpoch ~/ 1000);
    d.setUint32(18, startedAt.millisecondsSinceEpoch ~/ 1000);
    b.add(head);
    _str(b, uid, maxUidBytes);
    _str(b, name, maxNameBytes);
    b.add(signPub);
    return b.toBytes();
  }

  static SosPlain? decode(List<int> raw) {
    try {
      final b = Uint8List.fromList(raw);
      final d = ByteData.sublistView(b);
      if (b.length < 22 + 2 + 32 || b[0] != _version || b[1] >= SosKind.values.length) return null;
      final hasLoc = b[3] & 1 != 0;
      final lat = d.getInt32(4) / 1e7, lon = d.getInt32(8) / 1e7;
      if (hasLoc && (lat.abs() > 90 || lon.abs() > 180)) return null;
      final fixSec = d.getUint32(14);
      var i = 22;
      final (uid, i2) = _readStr(b, i);
      final (name, i3) = _readStr(b, i2);
      i = i3;
      if (b.length != i + 32) return null;
      return SosPlain(
        kind: SosKind.values[b[1]],
        battery: b[2] == 255 ? null : b[2].clamp(0, 100),
        charging: b[3] & 2 != 0,
        lat: hasLoc ? lat : null,
        lon: hasLoc ? lon : null,
        accuracy: d.getUint16(12),
        fixAt: fixSec == 0 ? null : DateTime.fromMillisecondsSinceEpoch(fixSec * 1000),
        startedAt: DateTime.fromMillisecondsSinceEpoch(d.getUint32(18) * 1000),
        uid: uid,
        name: name,
        signPub: Uint8List.fromList(b.sublist(i)),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Alındı aşamaları. Sayı küçükten büyüğe ilerler.
class SosAckStage {
  SosAckStage._();

  /// Bir aracı, paketi doğrulayıp sunucuya taşıdı (rehber cihazı → sos_alerts).
  static const server = 2;

  /// Yetkili alıcı (arkadaş ya da kafile personeli) paketi çözdü.
  static const delivered = 3;

  /// Alıcı çağrıyı gördüğünü bildirdi ("Gördüm").
  static const seen = 4;
}

/// Alıcı rolü.
class SosAckRole {
  SosAckRole._();
  static const friend = 1;
  static const staff = 2;
}

/// Alındı düz metni: aşama(1) rol(1) ad(≤32) imza açık anahtarı(32).
class SosAckPlain {
  final int stage;
  final int role;
  final String name;
  final Uint8List signPub;
  const SosAckPlain({required this.stage, required this.role, required this.name, required this.signPub});

  Uint8List encode() {
    final b = BytesBuilder(copy: false)..add([stage, role]);
    _str(b, name, SosPlain.maxNameBytes);
    b.add(signPub);
    return b.toBytes();
  }

  static SosAckPlain? decode(List<int> raw) {
    try {
      final b = Uint8List.fromList(raw);
      if (b.length < 3 + 32) return null;
      final (name, i) = _readStr(b, 2);
      if (b.length != i + 32) return null;
      if (b[0] < SosAckStage.server || b[0] > SosAckStage.seen) return null;
      return SosAckPlain(stage: b[0], role: b[1], name: name, signPub: Uint8List.fromList(b.sublist(i)));
    } catch (_) {
      return null;
    }
  }
}

void _str(BytesBuilder b, String s, int maxBytes) {
  var e = utf8.encode(s);
  if (e.length > maxBytes) {
    final out = StringBuffer();
    var n = 0;
    for (final r in s.runes) {
      final l = utf8.encode(String.fromCharCode(r)).length;
      if (n + l > maxBytes) break;
      out.writeCharCode(r);
      n += l;
    }
    e = utf8.encode(out.toString());
  }
  b.addByte(e.length);
  b.add(e);
}

(String, int) _readStr(Uint8List b, int i) {
  final n = b[i];
  if (i + 1 + n > b.length) throw const FormatException('kısa');
  return (utf8.decode(b.sublist(i + 1, i + 1 + n), allowMalformed: true), i + 1 + n);
}

/// Açılmış SOS paketi.
class OpenedSos {
  final SosPlain plain;
  final String sosId;
  final int ts;
  final int seq;
  final bool cancelled;
  final bool agency;
  final int hops;
  const OpenedSos(this.plain, this.sosId, this.ts, this.seq, this.cancelled, this.agency, this.hops);
}

/// SOS ve alındı paketlerini üretir/açar. Şifre: AES-256-GCM (kitle anahtarı), imza: Ed25519.
///
/// Kitleler:
///  - **Arkadaşlar**: gönderenin kendi gönderen anahtarı; etiketini yalnız arkadaşları tanır.
///  - **Acente**: acentenin SOS anahtarı (Firestore `agency_secrets`); rehber ve acente
///    yöneticisi çözer. Aynı kafiledeki misafirler de bu anahtarı taşır (çağrıyı şifreleyip
///    aktarabilmek için) ama arayüz çağrıyı yalnız personele ve arkadaşlara gösterir.
class SosCrypto {
  SosCrypto._();

  static const agencyLabel = 'sos-agency';

  static Uint8List idFromHex(String hex) =>
      Uint8List.fromList([for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)]);

  static Future<Uint8List> sealSos({
    required SenderKeyMaterial key,
    required bool agency,
    required String sosId,
    required int ts,
    required int seq,
    required bool cancelled,
    required SosPlain plain,
    required SigningKeys signer,
  }) async {
    final h = BytesBuilder(copy: false)
      ..add(FriendPacket.header(FriendPacket.typeSos))
      ..add(await FriendCrypto.sosTag(key, FriendCrypto.periodOf(ts), agency: agency))
      ..add(idFromHex(sosId))
      ..add(_u32(ts))
      ..add([(seq >> 8) & 255, seq & 255])
      ..addByte((cancelled ? FriendPacket.sosFlagCancel : 0) | (agency ? FriendPacket.sosFlagAgency : 0))
      ..add(FriendCrypto.randomBytes(FriendPacket.nonceBytes));
    final p = await FriendCrypto.seal(h.toBytes(), plain.encode(), key.enc, signer: signer);
    assert(p.length <= FriendPacket.maxPacketBytes, 'SOS paketi ${p.length} bayt');
    return p;
  }

  /// Çözer ve imzayı düz metindeki açık anahtarla doğrular. Sahte ya da bozuksa null.
  static Future<OpenedSos?> openSos(Uint8List p, SenderKeyMaterial key) async {
    if (FriendPacket.typeOf(p) != FriendPacket.typeSos) return null;
    final raw = await FriendCrypto.open(p, key.enc);
    if (raw == null) return null;
    final plain = SosPlain.decode(raw);
    if (plain == null || !await FriendCrypto.verifySignature(p, plain.signPub)) return null;
    final flags = FriendPacket.sosFlagsOf(p);
    return OpenedSos(
      plain,
      FriendPacket.sosIdOf(p),
      FriendPacket.timeOf(p),
      FriendPacket.sosSeqOf(p),
      flags & FriendPacket.sosFlagCancel != 0,
      flags & FriendPacket.sosFlagAgency != 0,
      FriendPacket.hopOf(p),
    );
  }

  /// Alındı paketi; SOS'un kitle etiketi ve anahtarıyla (yalnız o kitle ve SOS sahibi okur).
  static Future<Uint8List> sealAck({
    required SenderKeyMaterial key,
    required bool agency,
    required String sosId,
    required int ts,
    required SosAckPlain plain,
    required SigningKeys signer,
  }) async {
    final h = BytesBuilder(copy: false)
      ..add(FriendPacket.header(FriendPacket.typeSosAck))
      ..add(await FriendCrypto.sosTag(key, FriendCrypto.periodOf(ts), agency: agency))
      ..add(idFromHex(sosId))
      ..add(_u32(ts))
      ..add(FriendCrypto.randomBytes(FriendPacket.nonceBytes));
    return FriendCrypto.seal(h.toBytes(), plain.encode(), key.enc, signer: signer);
  }

  static Future<SosAckPlain?> openAck(Uint8List p, SenderKeyMaterial key) async {
    if (FriendPacket.typeOf(p) != FriendPacket.typeSosAck) return null;
    final raw = await FriendCrypto.open(p, key.enc);
    if (raw == null) return null;
    final plain = SosAckPlain.decode(raw);
    if (plain == null || !await FriendCrypto.verifySignature(p, plain.signPub)) return null;
    return plain;
  }

  static List<int> _u32(int v) => [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];
}
