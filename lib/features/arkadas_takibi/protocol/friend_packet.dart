import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;

/// Arkadaş Konum Takibi paket biçimi (sürüm 1).
///
/// İnternet (RTDB blob), Bluetooth (GATT demeti) ve yerel ağ (UDP) AYNI baytları taşır.
/// Her paket AES-256-GCM ile şifrelidir. Başlık AEAD ek verisidir (AAD): değiştirilirse
/// çözme başarısız olur. Tek istisna [hopOffset] baytıdır: aktaran telefon her
/// aktarımda bir artırır, bu yüzden AAD'ye girmez (en kötü ihtimal sayaç bozulur,
/// konum bozulamaz).
///
/// Ortak başlık: 'R' 'F' | sürüm | tür | sıçrama
///  - [typeFix]   konum: etiket(8) dönem(u16) zaman(u32 sn) sıra(u16) nonce(12) | şifreli(12)+mac(16)
///  - [typeMsg]   ikili mesaj: alıcı etiketi(8) zaman(u32) nonce(12) | şifreli(alt tür+gövde)+mac
///  - [typeReq]   arkadaşlık isteği: alıcı etiketi(8) isteyen açık anahtarı(32) zaman(u32) nonce(12) | şifreli+mac
///  - [typeSos]   acil durum: kitle etiketi(8) SOS kimliği(8) zaman(u32) sıra(u16) bayrak(u8) nonce(12) | şifreli+mac | imza(64)
///  - [typeSosAck] SOS alındı/görüldü: kitle etiketi(8) SOS kimliği(8) zaman(u32) nonce(12) | şifreli+mac | imza(64)
///  - [typeChatGroup] internetsiz sohbet, acente grubu: kitle etiketi(8) mesaj kimliği(8) zaman(u32) nonce(12)
///    | şifreli+mac | imza(64)
///  - [typeChatDm] internetsiz sohbet, birebir/arkadaş: alıcı etiketi(8) mesaj kimliği(8) zaman(u32) nonce(12)
///    | şifreli+mac (ikili anahtarı yalnız iki kişi bilir; imza gerekmez)
///
/// Sohbet paketleri 255 baytı aşabilir ([maxChatPacketBytes]); bunlar demet sürüm 2 ile taşınır.
///
/// [typeFix], [typeSos] ve [typeSosAck] sonunda gönderenin Ed25519 imzası vardır
/// (AAD + şifreli metin + mac üzerinde). Gönderen anahtarını bilen bir arkadaş bile
/// başkası adına konum ya da SOS üretemez.
class FriendPacket {
  FriendPacket._();

  static const int magic0 = 0x52; // R
  static const int magic1 = 0x46; // F
  static const int version = 1;

  static const int typeFix = 1;
  static const int typeMsg = 2;
  static const int typeReq = 3;
  static const int typeSos = 4;
  static const int typeSosAck = 5;
  static const int typeChatGroup = 6;
  static const int typeChatDm = 7;

  /// SOS bayrakları.
  static const int sosFlagCancel = 1;
  static const int sosFlagAgency = 2;

  static const int hopOffset = 4;
  static const int commonHeader = 5;
  static const int tagBytes = 8;
  static const int nonceBytes = 12;
  static const int macBytes = 16;
  static const int pubBytes = 32;
  static const int sigBytes = 64;
  static const int sosIdBytes = 8;

  /// Konum düz metni: enlem(i32, 1e-7) boylam(i32) doğruluk(u16 m) bayraklar(u8) yedek(u8).
  static const int fixPlainBytes = 12;
  static const int fixHeaderBytes = commonHeader + tagBytes + 2 + 4 + 2 + nonceBytes; // 33
  static const int fixBytes = fixHeaderBytes + fixPlainBytes + macBytes + sigBytes; // 125

  static const int msgHeaderBytes = commonHeader + tagBytes + 4 + nonceBytes; // 29
  static const int reqHeaderBytes = commonHeader + tagBytes + pubBytes + 4 + nonceBytes; // 61
  static const int sosHeaderBytes = commonHeader + tagBytes + sosIdBytes + 4 + 2 + 1 + nonceBytes; // 40
  static const int ackHeaderBytes = commonHeader + tagBytes + sosIdBytes + 4 + nonceBytes; // 37
  static const int chatIdBytes = 8;
  static const int chatHeaderBytes = commonHeader + tagBytes + chatIdBytes + 4 + nonceBytes; // 37

  /// Tek paketin en büyük boyutu (demette uzunluk u8).
  static const int maxPacketBytes = 255;

  /// Sohbet paketinin en büyük boyutu (140 harf + ad + imza; demet sürüm 2, uzunluk u16).
  static const int maxChatPacketBytes = 480;

  static bool isChatType(int type) => type == typeChatGroup || type == typeChatDm;
  static int maxBytesFor(int type) => isChatType(type) ? maxChatPacketBytes : maxPacketBytes;

  static bool hasMagic(Uint8List b) =>
      b.length > commonHeader && b[0] == magic0 && b[1] == magic1 && b[2] == version;

  static int typeOf(Uint8List b) => b[3];
  static int hopOf(Uint8List b) => b[hopOffset];

  static int headerBytesFor(int type) => switch (type) {
        typeFix => fixHeaderBytes,
        typeMsg => msgHeaderBytes,
        typeReq => reqHeaderBytes,
        typeSos => sosHeaderBytes,
        typeSosAck => ackHeaderBytes,
        typeChatGroup || typeChatDm => chatHeaderBytes,
        _ => -1,
      };

  /// Şifreli gövdeden sonra gelen imza uzunluğu.
  static int trailerBytesFor(int type) => (type == typeFix || type == typeSos || type == typeSosAck || type == typeChatGroup) ? sigBytes : 0;

  static bool isSosType(int type) => type == typeSos || type == typeSosAck;

  /// Biçim olarak geçerli mi (şifre çözmeden). Aktarıcı yalnız bunu kontrol eder.
  static bool isWellFormed(Uint8List b) {
    if (!hasMagic(b) || b.length > maxBytesFor(typeOf(b))) return false;
    final h = headerBytesFor(typeOf(b));
    if (h < 0) return false;
    final type = typeOf(b);
    if (type == typeFix) return b.length == fixBytes;
    return b.length >= h + 1 + macBytes + trailerBytesFor(type);
  }

  static Uint8List tagOf(Uint8List b) => Uint8List.sublistView(b, commonHeader, commonHeader + tagBytes);

  /// Paket zamanı (Unix saniye). Tür başına konum farklıdır.
  static int timeOf(Uint8List b) {
    final d = ByteData.sublistView(b);
    return switch (typeOf(b)) {
      typeFix => d.getUint32(commonHeader + tagBytes + 2),
      typeMsg => d.getUint32(commonHeader + tagBytes),
      typeReq => d.getUint32(commonHeader + tagBytes + pubBytes),
      typeSos || typeSosAck => d.getUint32(commonHeader + tagBytes + sosIdBytes),
      typeChatGroup || typeChatDm => d.getUint32(commonHeader + tagBytes + chatIdBytes),
      _ => 0,
    };
  }

  /// SOS ve alındı paketlerinde acil durum kimliği (hex).
  static String sosIdOf(Uint8List b) {
    final sb = StringBuffer();
    for (var i = commonHeader + tagBytes; i < commonHeader + tagBytes + sosIdBytes; i++) {
      sb.write(b[i].toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Sohbet paketinde mesaj kimliği (hex, 16 hane). Sunucudaki belge kimliği bundan türer.
  static String chatIdOf(Uint8List b) => sosIdOf(b);

  static int sosSeqOf(Uint8List b) => ByteData.sublistView(b).getUint16(commonHeader + tagBytes + sosIdBytes + 4);
  static int sosFlagsOf(Uint8List b) => b[commonHeader + tagBytes + sosIdBytes + 6];

  /// AAD: sıçrama baytı hariç başlık.
  static Uint8List aadOf(Uint8List b) {
    final h = headerBytesFor(typeOf(b));
    final out = Uint8List(h - 1);
    out.setRange(0, hopOffset, b);
    out.setRange(hopOffset, h - 1, b, hopOffset + 1);
    return out;
  }

  /// Tekilleştirme kimliği: sıçrama baytı hariç tüm paketin SHA-256 özetinin ilk 12 baytı (hex).
  /// Aynı paket farklı yollardan (BLE + yerel ağ + aktarma) gelirse bir kez işlenir.
  static String idOf(Uint8List b) {
    final copy = Uint8List.fromList(b);
    copy[hopOffset] = 0;
    final d = hash.sha256.convert(copy).bytes;
    final sb = StringBuffer();
    for (var i = 0; i < 12; i++) {
      sb.write(d[i].toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Uint8List withHop(Uint8List b, int hop) {
    final c = Uint8List.fromList(b);
    c[hopOffset] = hop.clamp(0, 255);
    return c;
  }

  static Uint8List header(int type) {
    final b = Uint8List(commonHeader);
    b[0] = magic0;
    b[1] = magic1;
    b[2] = version;
    b[3] = type;
    b[4] = 0;
    return b;
  }
}

/// Bluetooth ve yerel ağda birden çok paketi tek değişimde taşıyan demet.
/// Biçim: 'R' 'B' | sürüm | düğüm kimliği (3) | adet (u8) | [uzunluk | paket]...
/// Sürüm 1'de uzunluk u8; 255 baytı aşan (sohbet) paket varsa sürüm 2, uzunluk u16.
/// Eski uygulama sürüm 2 demeti tanımaz ve yok sayar; sürüm 1 demetleri aynen gider.
class FriendBundle {
  FriendBundle._();

  static const int magic0 = 0x52; // R
  static const int magic1 = 0x42; // B
  static const int version = 1;
  static const int headerBytes = 7;

  /// BLE özellik değeri en çok 512 bayt (ATT sınırı).
  static const int bleMaxBytes = 512;

  /// UDP: parçalanmasın diye tek Ethernet çerçevesinin altında.
  static const int lanMaxBytes = 1400;

  static const int version2 = 2;

  static Uint8List encode(Uint8List nodeId, List<Uint8List> packets, {required int maxBytes}) {
    final ok = [
      for (final p in packets)
        if (p.length > FriendPacket.commonHeader && p.length <= FriendPacket.maxBytesFor(p[3])) p,
    ];
    // Uzun (sohbet) paket varsa sürüm 2: uzunluk 2 bayt.
    final wide = ok.any((p) => p.length > 255);
    final lenBytes = wide ? 2 : 1;
    final b = BytesBuilder(copy: false);
    final kept = <Uint8List>[];
    var size = headerBytes;
    for (final p in ok) {
      if (size + lenBytes + p.length > maxBytes) continue;
      if (kept.length >= 255) break;
      kept.add(p);
      size += lenBytes + p.length;
    }
    b.add([magic0, magic1, wide ? version2 : version, nodeId[0], nodeId[1], nodeId[2], kept.length]);
    for (final p in kept) {
      if (wide) b.addByte(p.length >> 8);
      b.addByte(p.length & 255);
      b.add(p);
    }
    return b.toBytes();
  }

  /// Bozuk demette null; içindeki tek tek bozuk paketler atlanmaz, demet bütün reddedilir.
  static ({Uint8List nodeId, List<Uint8List> packets})? decode(Uint8List b) {
    if (b.length < headerBytes || b[0] != magic0 || b[1] != magic1) return null;
    if (b[2] != version && b[2] != version2) return null;
    final wide = b[2] == version2;
    final node = Uint8List.fromList(b.sublist(3, 6));
    final count = b[6];
    final out = <Uint8List>[];
    var i = headerBytes;
    for (var n = 0; n < count; n++) {
      if (i + (wide ? 1 : 0) >= b.length) return null;
      final len = wide ? (b[i] << 8) | b[i + 1] : b[i];
      i += wide ? 2 : 1;
      if (len == 0 || len > FriendPacket.maxChatPacketBytes || i + len > b.length) return null;
      out.add(Uint8List.fromList(b.sublist(i, i + len)));
      i += len;
    }
    return (nodeId: node, packets: out);
  }
}
