import 'dart:async';
import 'dart:collection';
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

/// Hotspot modunda hoparlör: gelen çerçeveleri küçük bir tamponla çalar.
/// 60 ms birikince başlar; 500 ms'yi aşan birikimde eskileri atar (gecikme büyümesin).
class LocalPlayer {
  static const int _startFrames = 3;
  static const int _maxFrames = 25;
  static const int _keepFrames = 5;

  final Queue<Uint8List> _q = Queue();
  bool _ready = false;
  bool _playing = false;

  /// true iken gelen ses atılır (misafir bas-konuş sırasında, yankı olmasın).
  bool muted = false;

  /// 0..2, 1 = normal.
  double gain = 1.0;

  Future<void> init() async {
    if (_ready) return;
    await FlutterPcmSound.setLogLevel(LogLevel.none);
    await FlutterPcmSound.setup(
      sampleRate: LocalProtocol.sampleRate,
      channelCount: 1,
      iosAudioCategory: IosAudioCategory.playAndRecord,
      iosAllowBackgroundAudio: true,
    );
    await FlutterPcmSound.setFeedThreshold(LocalProtocol.samplesPerFrame * 3);
    FlutterPcmSound.setFeedCallback(_onFeed);
    _ready = true;
  }

  void push(Uint8List pcm) {
    if (!_ready || muted) return;
    _q.add(gain == 1.0 ? pcm : _scale(pcm, gain));
    if (_q.length > _maxFrames) {
      while (_q.length > _keepFrames) {
        _q.removeFirst();
      }
    }
    if (!_playing && _q.length >= _startFrames) {
      _playing = true;
      if (!FlutterPcmSound.start()) _onFeed(0);
    }
  }

  void clear() => _q.clear();

  void _onFeed(int remaining) {
    if (_q.isEmpty) {
      if (remaining == 0) _playing = false;
      return;
    }
    final n = _q.length.clamp(1, 3);
    final b = BytesBuilder(copy: false);
    for (var i = 0; i < n; i++) {
      b.add(_q.removeFirst());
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
    _q.clear();
    _playing = false;
    if (!_ready) return;
    _ready = false;
    FlutterPcmSound.setFeedCallback(null);
    try {
      await FlutterPcmSound.release();
    } catch (_) {}
  }
}
