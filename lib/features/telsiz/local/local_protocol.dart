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

  /// Rehberin "ben buradayım" işareti (UDP yayın, saniyede bir). Misafir adresi tahmin etmez,
  /// işareti gönderenin adresine bağlanır. İçerik: `UR-TELSIZ|<sürüm>|<denetim portu>`.
  static const int beaconPort = 47802;
  static const String beaconPrefix = 'UR-TELSIZ|';
  static String beacon() => '$beaconPrefix$version|$controlPort';
  static bool isBeacon(List<int> data) {
    try {
      return utf8.decode(data, allowMalformed: false).startsWith(beaconPrefix);
    } catch (_) {
      return false;
    }
  }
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

/// Hotspot modunda oynatıcı tamponu (ağ titremesine dayanıklı, ses cihazından bağımsız; test edilir).
///
/// Wi-Fi'da paketler düzensiz ve yığınlar halinde gelir (güç tasarrufu). Eski oynatıcı tampon
/// boşalınca DURUP yeniden başlıyordu: her durup başlama "tak" sesi ve kayıp hece demekti.
/// Bu tampon:
/// - Hiç durmaz: veri yokken sessizlik verir; ses cihazı sürekli beslenir.
/// - Başlangıçta [startFrames], her boşalmadan sonra [resumeFrames] birikene kadar sessizlik
///   verir (yastık); yeniden başlama kısa tutulur ki boşalmalar uzun boşluk olmasın.
/// - Sesten sessizliğe ve sessizlikten sese geçişte kısa bir yumuşatma uygular (ani sıçrama = tık).
/// - Birikim [maxFrames]'i aşarsa her çekişte EN FAZLA bir eski çerçeve atılır (20 ms; fark
///   edilmez). Eskiden bir seferde yüzlerce ms atılıyordu: "sesin yarısı duyulmuyor".
///   [hardCap] yalnız bellek sınırıdır.
class PcmJitterBuffer {
  PcmJitterBuffer({this.startFrames = 6, this.resumeFrames = 4, this.maxFrames = 15, this.hardCap = 50});

  final int startFrames;
  final int resumeFrames;
  final int maxFrames;
  final int hardCap;
  bool _everStarted = false;

  /// Yumuşatma uzunluğu (örnek): 16 kHz'de 4 ms.
  static const int rampSamples = 64;

  final _q = <Uint8List>[];
  bool _buffering = true;
  int _last = 0; // son verilen örnek (sessizliğe yumuşak iniş için)
  bool _lastWasSilence = true;

  /// Boşalma (sessizlik araya girdi) sayısı ve atılan çerçeve sayısı; teşhis/test için.
  int underruns = 0;
  int dropped = 0;

  int get queued => _q.length;
  bool get buffering => _buffering;

  void push(Uint8List frame) {
    if (frame.length != LocalProtocol.frameBytes) return;
    _q.add(frame);
    if (_q.length > hardCap) {
      final n = _q.length - hardCap;
      _q.removeRange(0, n);
      dropped += n;
    }
  }

  void clear() {
    _q.clear();
    _buffering = true;
    _everStarted = false;
  }

  /// Ses cihazına verilecek bir çerçeve (her zaman [LocalProtocol.frameBytes] bayt).
  Uint8List next() {
    if (_buffering && _q.length >= (_everStarted ? resumeFrames : startFrames)) {
      _buffering = false;
      _everStarted = true;
    }
    // Gecikme birikti: bu çekişte bir eski çerçeve atlanır (yavaş yavaş yetişir).
    if (!_buffering && _q.length > maxFrames) {
      _q.removeAt(0);
      dropped++;
    }
    if (_buffering || _q.isEmpty) {
      if (!_buffering) {
        _buffering = true; // boşaldı: yeniden yastık biriksin
        underruns++;
      }
      return _silence();
    }
    final f = _q.removeAt(0);
    final out = _lastWasSilence ? _fadeIn(f) : f;
    final d = ByteData.sublistView(out);
    _last = d.getInt16(out.length - 2, Endian.little);
    _lastWasSilence = false;
    return out;
  }

  Uint8List _silence() {
    final out = Uint8List(LocalProtocol.frameBytes);
    if (!_lastWasSilence && _last != 0) {
      final d = ByteData.sublistView(out);
      for (var i = 0; i < rampSamples; i++) {
        d.setInt16(i * 2, (_last * (rampSamples - 1 - i) / rampSamples).round(), Endian.little);
      }
    }
    _last = 0;
    _lastWasSilence = true;
    return out;
  }

  static Uint8List _fadeIn(Uint8List f) {
    final out = Uint8List.fromList(f);
    final d = ByteData.sublistView(out);
    for (var i = 0; i < rampSamples; i++) {
      d.setInt16(i * 2, (d.getInt16(i * 2, Endian.little) * i / rampSamples).round(), Endian.little);
    }
    return out;
  }
}
