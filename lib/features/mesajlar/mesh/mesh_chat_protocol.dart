import 'dart:convert';
import 'dart:typed_data';

/// İnternetsiz sohbet mesajının düz metni (şifrelemeden önce/sonra).
///
/// Biçim: tür(u8: 1 yazı, 2 konum) | sohbet türü(u8: 0 grup, 1 birebir, 2 arkadaş)
/// | gönderen uid (u8 uzunluk + utf8, ≤ 40) | gönderen adı (u8 + utf8, ≤ 32)
/// | metin (u16 + utf8, ≤ [maxTextBytes]) | konumda enlem(i32, 1e-7) boylam(i32)
///
/// Paket sınırı ([FriendPacket.maxChatPacketBytes]) için metin 140 harfle sınırlıdır
/// ([maxChars]); Arapça/Türkçe harfler 2 bayt olduğundan bayt sınırı 280.
class ChatPlain {
  const ChatPlain({
    required this.konum,
    required this.sohbetTuru,
    required this.uid,
    required this.ad,
    required this.metin,
    this.lat,
    this.lng,
  });

  static const int maxChars = 140;
  static const int maxTextBytes = 280;
  static const int maxUidBytes = 40;
  static const int maxNameBytes = 32;

  static const int turGrup = 0;
  static const int turDm = 1;
  static const int turArkadas = 2;

  final bool konum;
  final int sohbetTuru;
  final String uid;
  final String ad;
  final String metin;
  final double? lat;
  final double? lng;

  /// Metni harf ve bayt sınırına göre keser (çok baytlı harf ortadan bölünmez).
  static String kes(String s, {int maxChars = ChatPlain.maxChars, int maxBytes = maxTextBytes}) {
    final out = StringBuffer();
    var n = 0, c = 0;
    for (final r in s.runes) {
      final l = utf8.encode(String.fromCharCode(r)).length;
      if (c >= maxChars || n + l > maxBytes) break;
      out.writeCharCode(r);
      n += l;
      c++;
    }
    return out.toString();
  }

  Uint8List encode() {
    final b = BytesBuilder(copy: false);
    void str8(String s, int max) {
      final e = utf8.encode(kes(s, maxChars: 1 << 20, maxBytes: max));
      b.addByte(e.length);
      b.add(e);
    }

    b.addByte(konum ? 2 : 1);
    b.addByte(sohbetTuru);
    str8(uid, maxUidBytes);
    str8(ad, maxNameBytes);
    final t = utf8.encode(kes(metin));
    b.add([t.length >> 8, t.length & 255]);
    b.add(t);
    if (konum) {
      final d = ByteData(8)
        ..setInt32(0, ((lat ?? 0) * 1e7).round())
        ..setInt32(4, ((lng ?? 0) * 1e7).round());
      b.add(d.buffer.asUint8List());
    }
    return b.toBytes();
  }

  static ChatPlain? decode(List<int> raw) {
    try {
      final b = Uint8List.fromList(raw);
      var i = 0;
      int u8() => b[i++];
      String str(int n) {
        if (i + n > b.length) throw const FormatException('kısa');
        final s = utf8.decode(b.sublist(i, i + n));
        i += n;
        return s;
      }

      final tur = u8();
      if (tur != 1 && tur != 2) return null;
      final sohbetTuru = u8();
      if (sohbetTuru > turArkadas) return null;
      final uLen = u8();
      if (uLen == 0 || uLen > maxUidBytes) return null;
      final uid = str(uLen);
      final aLen = u8();
      if (aLen > maxNameBytes) return null;
      final ad = str(aLen);
      final tLen = (u8() << 8) | u8();
      if (tLen > maxTextBytes) return null;
      final metin = str(tLen);
      double? lat, lng;
      if (tur == 2) {
        if (i + 8 > b.length) return null;
        final d = ByteData.sublistView(b, i, i + 8);
        lat = d.getInt32(0) / 1e7;
        lng = d.getInt32(4) / 1e7;
        if (lat.abs() > 90 || lng.abs() > 180) return null;
      }
      if (metin.trim().isEmpty && tur == 1) return null;
      return ChatPlain(konum: tur == 2, sohbetTuru: sohbetTuru, uid: uid, ad: ad, metin: metin, lat: lat, lng: lng);
    } catch (_) {
      return null;
    }
  }
}
