import 'dart:convert';
import 'dart:typed_data';

/// İkili mesaj ve arkadaşlık isteği düz metinleri (şifrelemeden önce/sonra).
class _W {
  final _b = BytesBuilder(copy: false);
  void u8(int v) => _b.addByte(v & 255);
  void u16(int v) => _b.add([(v >> 8) & 255, v & 255]);
  void u32(int v) => _b.add([(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]);
  void i32(int v) => u32(v & 0xffffffff);
  void bytes(List<int> v) => _b.add(v);
  void str(String s, int maxBytes) {
    var e = utf8.encode(s);
    if (e.length > maxBytes) e = utf8.encode(_truncate(s, maxBytes));
    u8(e.length);
    _b.add(e);
  }

  static String _truncate(String s, int maxBytes) {
    final out = StringBuffer();
    var n = 0;
    for (final r in s.runes) {
      final l = utf8.encode(String.fromCharCode(r)).length;
      if (n + l > maxBytes) break;
      out.writeCharCode(r);
      n += l;
    }
    return out.toString();
  }

  Uint8List done() => _b.toBytes();
}

class _R {
  final Uint8List b;
  int i = 0;
  _R(this.b);
  void _need(int n) {
    if (i + n > b.length) throw const FormatException('kısa');
  }

  int u8() {
    _need(1);
    return b[i++];
  }

  int u16() {
    _need(2);
    final v = (b[i] << 8) | b[i + 1];
    i += 2;
    return v;
  }

  int u32() {
    _need(4);
    final v = ByteData.sublistView(b, i, i + 4).getUint32(0);
    i += 4;
    return v;
  }

  int i32() {
    _need(4);
    final v = ByteData.sublistView(b, i, i + 4).getInt32(0);
    i += 4;
    return v;
  }

  Uint8List bytes(int n) {
    _need(n);
    final v = Uint8List.fromList(b.sublist(i, i + n));
    i += n;
    return v;
  }

  int get remaining => b.length - i;

  String str() {
    final n = u8();
    _need(n);
    final s = utf8.decode(b.sublist(i, i + n), allowMalformed: true);
    i += n;
    return s;
  }
}

enum FriendMsgKind { senderKey, meeting, unfriend }

/// İkili mesaj (yalnız iki arkadaşın ortak anahtarıyla açılır).
sealed class FriendMsg {
  const FriendMsg();
  Uint8List encode();

  static FriendMsg? decode(Uint8List b) {
    try {
      final r = _R(b);
      switch (r.u8()) {
        case 1:
          final epoch = r.u16();
          final key = r.bytes(32);
          final uid = r.str();
          final name = r.str();
          // İmza açık anahtarı sonradan eklendi; eski zarfta yoktur.
          final sign = r.remaining >= 32 ? r.bytes(32) : null;
          return SenderKeyMsg(epoch: epoch, key: key, uid: uid, name: name, signPub: sign);
        case 2:
          final lat = r.i32() / 1e7, lon = r.i32() / 1e7;
          final until = r.u32();
          final label = r.str();
          if (lat.abs() > 90 || lon.abs() > 180) return null;
          return MeetingMsg(lat: lat, lon: lon, untilSec: until, label: label);
        case 3:
          return const UnfriendMsg();
      }
    } catch (_) {}
    return null;
  }
}

/// Gönderen anahtarı (ilk paylaşım, onay ve anahtar yenileme). [uid] çevrimiçi kimlik (boş olabilir).
class SenderKeyMsg extends FriendMsg {
  final int epoch;
  final Uint8List key;
  final String uid;
  final String name;

  /// Gönderenin Ed25519 imza açık anahtarı (konum ve SOS paketlerini doğrulamak için).
  final Uint8List? signPub;
  const SenderKeyMsg({required this.epoch, required this.key, required this.uid, required this.name, this.signPub});

  @override
  Uint8List encode() {
    final w = _W()
      ..u8(1)
      ..u16(epoch)
      ..bytes(key)
      ..str(uid, 64)
      ..str(name, 60);
    if (signPub != null && signPub!.length == 32) w.bytes(signPub!);
    return w.done();
  }
}

/// Buluşma noktası. [untilSec] 0 ise nokta kaldırılır.
class MeetingMsg extends FriendMsg {
  final double lat;
  final double lon;
  final int untilSec;
  final String label;
  const MeetingMsg({required this.lat, required this.lon, required this.untilSec, required this.label});

  @override
  Uint8List encode() {
    final w = _W()
      ..u8(2)
      ..i32((lat * 1e7).round())
      ..i32((lon * 1e7).round())
      ..u32(untilSec)
      ..str(label, 60);
    return w.done();
  }
}

/// Arkadaşlık sonlandırıldı (karşı taraf kaydı ve anahtarları siler).
class UnfriendMsg extends FriendMsg {
  const UnfriendMsg();
  @override
  Uint8List encode() => Uint8List.fromList(const [3]);
}

/// Arkadaşlık isteği içeriği: davet kanıtı + isteyenin kimliği ve gönderen anahtarı.
class FriendRequestPlain {
  final String inviteId;
  final String secret;
  final String uid;
  final String name;
  final int epoch;
  final Uint8List senderKey;
  const FriendRequestPlain({
    required this.inviteId,
    required this.secret,
    required this.uid,
    required this.name,
    required this.epoch,
    required this.senderKey,
  });

  Uint8List encode() {
    // Sınırlar: paket tek baytlık uzunlukla demete sığsın (en çok 255 bayt, burada 251).
    final w = _W()
      ..str(inviteId, 16)
      ..str(secret, 32)
      ..str(uid, 40)
      ..str(name, 48)
      ..u16(epoch)
      ..bytes(senderKey);
    return w.done();
  }

  static FriendRequestPlain? decode(Uint8List b) {
    try {
      final r = _R(b);
      final v = FriendRequestPlain(
        inviteId: r.str(),
        secret: r.str(),
        uid: r.str(),
        name: r.str(),
        epoch: r.u16(),
        senderKey: r.bytes(32),
      );
      return v.inviteId.isEmpty || v.secret.isEmpty ? null : v;
    } catch (_) {
      return null;
    }
  }
}
