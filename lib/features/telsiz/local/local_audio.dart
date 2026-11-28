import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:record/record.dart' hide IosAudioCategory;

import 'local_protocol.dart';

/// Hotspot modunda mikrofon: PCM16 16 kHz mono, 20 ms çerçeveler.
/// Yankı giderme / gürültü bastırma açık (Android: voiceCommunication kaynağı).
class LocalMic {
  AudioRecorder? _rec;
  StreamSubscription<Uint8List>? _sub;
  final _framer = PcmFramer();

  bool get isRunning => _sub != null;

  Future<void> start(void Function(Uint8List frame) onFrame) async {
    if (_sub != null) return;
    final rec = _rec ??= AudioRecorder();
    final stream = await rec.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: LocalProtocol.sampleRate,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
      autoGain: true,
      // Ses odağı başka yere geçince (bildirim sesi, oynatıcı) kayıt DURMASIN. Varsayılan
      // 'pause' mikrofonu duraklatıp bir daha açmıyordu: "rehberde ses gitmiyor".
      audioInterruption: AudioInterruptionMode.none,
      // 20 ms'lik parçalar: varsayılan (en küçük tamponun 2 katı) bazı telefonlarda 200 ms'yi
      // aşıyor, ses karşıya yığın yığın gidip tamponu taşırıyordu ("kesik kesik").
      streamBufferSize: LocalProtocol.frameBytes,
      androidConfig: AndroidRecordConfig(
        audioSource: AndroidAudioSource.voiceCommunication,
        speakerphone: true,
        audioManagerMode: AudioManagerMode.modeInCommunication,
      ),
    ));
    _framer.clear();
    _sub = stream.listen((chunk) {
      for (final f in _framer.add(chunk)) {
        onFrame(f);
      }
    }, onError: (Object e) => debugPrint('TELSIZ yerel mikrofon: $e'));
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _rec?.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    await _rec?.dispose();
    _rec = null;
  }
}

/// Hotspot modunda hoparlör. Ses cihazı HİÇ durdurulmaz: [PcmJitterBuffer] veri yokken
/// sessizlik verir, boşalmadan sonra yeniden yastık biriktirir ve geçişleri yumuşatır.
/// (Eski oynatıcı tampon boşalınca durup yeniden başlıyordu: "tak tak" sesi ve kayıp heceler.)
class LocalPlayer {
  /// Ses cihazında bekleyen ses hedefi: ~100 ms (5 çerçeve). Altına inince besleme istenir.
  static const int _deviceTargetFrames = 5;
  static const int _deviceLowFrames = 3;

  final PcmJitterBuffer _jb = PcmJitterBuffer();
  bool _ready = false;

  /// true iken gelen ses atılır (misafir bas-konuş sırasında, yankı olmasın).
  bool _muted = false;
  bool get muted => _muted;
  set muted(bool v) {
    _muted = v;
    if (v) _jb.clear();
  }

  /// 0..2, 1 = normal.
  double gain = 1.0;

  /// Teşhis: boşalma ve atılan çerçeve sayısı.
  int get underruns => _jb.underruns;
  int get dropped => _jb.dropped;

  Future<void> init() async {
    if (_ready) return;
    await FlutterPcmSound.setLogLevel(LogLevel.none);
    await FlutterPcmSound.setup(
      sampleRate: LocalProtocol.sampleRate,
      channelCount: 1,
      iosAudioCategory: IosAudioCategory.playAndRecord,
      iosAllowBackgroundAudio: true,
    );
    await FlutterPcmSound.setFeedThreshold(LocalProtocol.samplesPerFrame * _deviceLowFrames);
    FlutterPcmSound.setFeedCallback(_onFeed);
    _ready = true;
    // Sürekli besleme başlar (ilk çerçeveler sessizlik; veri gelince ses).
    if (!FlutterPcmSound.start()) _onFeed(0);
  }

  void push(Uint8List pcm) {
    if (!_ready || _muted) return;
    _jb.push(gain == 1.0 ? pcm : _scale(pcm, gain));
  }

  void clear() => _jb.clear();

  void _onFeed(int remaining) {
    if (!_ready) return;
    final spf = LocalProtocol.samplesPerFrame;
    var n = ((_deviceTargetFrames * spf - remaining) / spf).ceil();
    if (n < 1) n = 1;
    final b = BytesBuilder(copy: false);
    for (var i = 0; i < n; i++) {
      b.add(_jb.next());
    }
    FlutterPcmSound.feed(PcmArrayInt16(bytes: ByteData.sublistView(b.takeBytes())));
  }

  static Uint8List _scale(Uint8List pcm, double g) {
    final out = Uint8List(pcm.length);
    final src = ByteData.sublistView(pcm);
    final dst = ByteData.sublistView(out);
    for (var i = 0; i < pcm.length; i += 2) {
      final v = (src.getInt16(i, Endian.little) * g).round().clamp(-32768, 32767);
      dst.setInt16(i, v, Endian.little);
    }
    return out;
  }

  Future<void> dispose() async {
    _jb.clear();
    if (!_ready) return;
    debugPrint('TELSIZ yerel oynatıcı: boşalma ${_jb.underruns}, atılan ${_jb.dropped}');
    _ready = false;
    FlutterPcmSound.setFeedCallback(null);
    try {
      await FlutterPcmSound.release();
    } catch (_) {}
  }
}
