import 'dart:convert';
import 'dart:typed_data';

/// Telsiz hotspot modu protokolü (sürüm 1).
///
/// Rehber telefonu MERKEZDİR; misafirler yalnız merkeze bağlanır:
///  - Denetim: WebSocket `ws://<rehber>:[controlPort]/telsiz`, JSON mesajlar.
///  - Ses: UDP [audioPort]. 20 ms'lik PCM16 (16 kHz, mono) çerçeveler.
///    Merkez kendi mikrofonunu ve söz verilen misafirin sesini bağlı herkese dağıtır.
///    Söz verilmemiş birinden gelen ses paketi DAĞITILMAZ (yetki merkezde).
///
/// Denetim mesajları (`t` alanı):
///  misafir → merkez: hello{uid,name,udp,v}, req, cancel, release, ping
///  merkez → misafir: welcome{guide,session,rate,frame,udp}, state{speaker_uid,speaker_name,
///                    talking,requested,listeners}, kick, end, pong
///  merkez içi istek listesi yalnız rehber ekranında (ağa gitmez).
class LocalProtocol {
  LocalProtocol._();

  static const int version = 1;
  static const int controlPort = 47800;
  static const int audioPort = 47801;
  static const String path = '/telsiz';

  static const int sampleRate = 16000;
  static const int frameMs = 20;
  static const int samplesPerFrame = sampleRate * frameMs ~/ 1000; // 320
  static const int frameBytes = samplesPerFrame * 2; // 640

  /// Ses paketi başlığı: 'U','R', sürüm, tür, gönderen yuvası (u16), sıra (u16).
  static const int headerBytes = 8;
  static const int kindGuide = 0;
  static const int kindGuest = 1;

  static String encode(Map<String, Object?> m) => jsonEncode(m);

  static Map<String, dynamic>? decode(Object? raw) {
    if (raw is! String) return null;
    try {
      final v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  static Uint8List packet({required int kind, required int slot, required int seq, required Uint8List pcm}) {
    final b = Uint8List(headerBytes + pcm.length);
    final d = ByteData.sublistView(b);
    b[0] = 0x55; // U
    b[1] = 0x52; // R
    b[2] = version;
    b[3] = kind;
    d.setUint16(4, slot & 0xffff);
    d.setUint16(6, seq & 0xffff);
    b.setRange(headerBytes, b.length, pcm);
    return b;
  }

  /// Geçerli bir ses paketi mi (başlık + çift sayıda bayt).
  static bool isPacket(Uint8List b) =>
      b.length > headerBytes && b[0] == 0x55 && b[1] == 0x52 && b[2] == version && (b.length - headerBytes).isEven;

  static int kindOf(Uint8List b) => b[3];
  static int slotOf(Uint8List b) => ByteData.sublistView(b).getUint16(4);
  static int seqOf(Uint8List b) => ByteData.sublistView(b).getUint16(6);
  static Uint8List pcmOf(Uint8List b) => Uint8List.sublistView(b, headerBytes);

  /// Gönderen yuvasını değiştirerek paketi yeniden kullanır (merkez aktarırken).
  static Uint8List withSlot(Uint8List b, int kind, int slot) {
    final c = Uint8List.fromList(b);
    c[3] = kind;
    ByteData.sublistView(c).setUint16(4, slot & 0xffff);
    return c;
  }

  /// PCM16 çerçevenin ses düzeyi (0..1, RMS).
  static double level(Uint8List pcm) {
    final d = ByteData.sublistView(pcm);
    final n = pcm.length ~/ 2;
    if (n == 0) return 0;
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      final s = d.getInt16(i * 2, Endian.little) / 32768.0;
      sum += s * s;
    }
    final rms = sum / n;
    // Konuşma ~0.01–0.1 RMS²; göstergeyi okunur yap.
    final v = rms <= 0 ? 0.0 : (rms * 40).clamp(0.0, 1.0);
    return v;
  }
}

/// Mikrofondan gelen düzensiz parçaları sabit [LocalProtocol.frameBytes]'lık çerçevelere böler.
class PcmFramer {
  final _buf = BytesBuilder(copy: false);

  List<Uint8List> add(Uint8List chunk) {
    _buf.add(chunk);
    final all = _buf.takeBytes();
    final out = <Uint8List>[];
    var i = 0;
    while (all.length - i >= LocalProtocol.frameBytes) {
      out.add(Uint8List.sublistView(all, i, i + LocalProtocol.frameBytes));
      i += LocalProtocol.frameBytes;
    }
    if (i < all.length) _buf.add(Uint8List.sublistView(all, i));
    return out;
  }

  void clear() => _buf.clear();
}
