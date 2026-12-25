import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/providers/locale_provider.dart';
import '../../info_screen/widgets/gezi_sesli_rehber.dart';
import '../models/siyer_durak.dart';

/// Durak anlatımının sesi: önce stüdyo/yapay zekâ kaydı (`assets/siyer/ses/<id>.mp3`),
/// yoksa cihazın Türkçe sesiyle (flutter_tts) yavaş tempolu okuma.
abstract class SiyerSes extends ChangeNotifier {
  static Future<SiyerSes> olustur(SiyerDurak d) async {
    try {
      await rootBundle.load(d.sesAsset);
      final s = _KayitSes(d);
      await s._hazirla();
      return s;
    } catch (_) {
      final s = _CihazSes(d);
      await s._hazirla();
      return s;
    }
  }

  bool get kayit;
  bool get hazir;
  bool get caliyor;
  bool get bitti;

  /// 0..1
  double get ilerleme;

  /// Okunan paragraf (0: başlık, 1..n anlatım, n+1 ibret); okunmuyorsa -1.
  int get paragraf;

  Duration? get sure => null;

  Future<void> oynatDuraklat();
  Future<void> bastan();
  Future<void> durdur();
}

class _KayitSes extends SiyerSes {
  _KayitSes(this.d);

  final SiyerDurak d;
  final _p = AudioPlayer();
  final List<StreamSubscription<dynamic>> _abone = [];
  Duration _konum = Duration.zero;
  Duration? _sure;
  bool _hazir = false;

  /// Paragrafların süre içindeki payı (karakter sayısına göre tahmin).
  late final List<double> _paylar = () {
    final p = d.sesMetni.split('\n\n');
    final toplam = p.fold<int>(0, (a, s) => a + s.length);
    var t = 0.0;
    return [for (final s in p) (t += s.length / toplam)];
  }();

  Future<void> _hazirla() async {
    _sure = await _p.setAsset(d.sesAsset);
    _abone.add(
      _p.positionStream.listen((x) {
        _konum = x;
        notifyListeners();
      }),
    );
    _abone.add(_p.playerStateStream.listen((_) => notifyListeners()));
    _hazir = true;
  }

  @override
  bool get kayit => true;
  @override
  bool get hazir => _hazir;
  @override
  bool get caliyor => _p.playing && !bitti;
  @override
  bool get bitti => _p.processingState == ProcessingState.completed;
  @override
  Duration? get sure => _sure;
  @override
  double get ilerleme {
    final s = _sure?.inMilliseconds ?? 0;
    if (s == 0) return 0;
    return (_konum.inMilliseconds / s).clamp(0, 1);
  }

  @override
  int get paragraf {
    if (!caliyor && _konum == Duration.zero) return -1;
    final i = _paylar.indexWhere((p) => ilerleme <= p);
    return i < 0 ? _paylar.length - 1 : i;
  }

  @override
  Future<void> oynatDuraklat() async {
    if (bitti) {
      await _p.seek(Duration.zero);
      unawaited(_p.play());
      return;
    }
    _p.playing ? await _p.pause() : unawaited(_p.play());
  }

  @override
  Future<void> bastan() async {
    await _p.seek(Duration.zero);
    if (!_p.playing) unawaited(_p.play());
  }

  @override
  Future<void> durdur() => _p.stop();

  @override
  void dispose() {
    for (final a in _abone) {
      a.cancel();
    }
    _p.dispose();
    super.dispose();
  }
}

class _CihazSes extends SiyerSes {
  _CihazSes(SiyerDurak d) : _c = SesliRehberController(metin: d.sesMetni, dilKodu: ttsDilKodu(d.dil)) {
    _c.addListener(notifyListeners);
  }

  final SesliRehberController _c;

  Future<void> _hazirla() async {
    await _c.init();
    // Duygusal anlatım için biraz daha yavaş.
    await _c.hizAyarla(0.9);
  }

  @override
  bool get kayit => false;
  @override
  bool get hazir => _c.kullanilabilir;
  @override
  bool get caliyor => _c.caliyor;
  @override
  bool get bitti => _c.durum == SesliRehberDurum.bitti;
  @override
  double get ilerleme => _c.ilerleme;
  @override
  int get paragraf =>
      (_c.durum == SesliRehberDurum.caliyor || _c.durum == SesliRehberDurum.duraklatildi) ? _c.bolum : -1;

  @override
  Future<void> oynatDuraklat() async {
    if (_c.caliyor) {
      await _c.duraklat();
    } else {
      await _c.oynat();
    }
  }

  @override
  Future<void> bastan() => _c.bastan();

  @override
  Future<void> durdur() => _c.durdur();

  @override
  void dispose() {
    _c.removeListener(notifyListeners);
    _c.dispose();
    super.dispose();
  }
}

/// Altın-gece temalı oynatıcı: büyük oynat düğmesi, dalga ilerleme çubuğu.
class SiyerSesKarti extends StatelessWidget {
  const SiyerSesKarti({super.key, required this.ses});

  final SiyerSes? ses;

  static const _altin = Color(0xFFE2C27F);

  @override
  Widget build(BuildContext context) {
    final s = ses;
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF14102E), Color(0xFF231A47)]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _altin.withValues(alpha: 0.35)),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: s == null
          ? const SizedBox(
              height: 56,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: _altin)),
            )
          : ListenableBuilder(
              listenable: s,
              builder: (context, _) => Row(
                children: [
                  GestureDetector(
                    onTap: s.hazir ? s.oynatDuraklat : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: [Color(0xFFF1D592), Color(0xFFC6993B)]),
                        boxShadow: [
                          BoxShadow(
                            color: _altin.withValues(alpha: s.caliyor ? 0.55 : 0.2),
                            blurRadius: s.caliyor ? 22 : 10,
                          ),
                        ],
                      ),
                      child: Icon(
                        s.caliyor ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: const Color(0xFF14102E),
                        size: 34,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.caliyor ? l.siyerListening : l.siyerListen,
                          style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.hazir ? (s.kayit ? l.siyerVoiceRecorded : l.siyerVoiceDevice) : l.siyerVoiceUnavailable,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        _Dalga(ilerleme: s.ilerleme, aktif: s.caliyor),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l.siyerRestart,
                    onPressed: s.hazir ? s.bastan : null,
                    icon: Icon(Icons.replay_rounded, color: Colors.white.withValues(alpha: 0.75)),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Ses dalgası görünümlü ilerleme çubuğu (çalarken hafifçe dalgalanır).
class _Dalga extends StatefulWidget {
  const _Dalga({required this.ilerleme, required this.aktif});

  final double ilerleme;
  final bool aktif;

  @override
  State<_Dalga> createState() => _DalgaState();
}

class _DalgaState extends State<_Dalga> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (widget.aktif) _a.repeat();
  }

  @override
  void didUpdateWidget(_Dalga old) {
    super.didUpdateWidget(old);
    if (widget.aktif && !_a.isAnimating) _a.repeat();
    if (!widget.aktif && _a.isAnimating) _a.stop();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, _) => CustomPaint(
          size: const Size(double.infinity, 22),
          painter: _DalgaPainter(widget.ilerleme, _a.value, widget.aktif),
        ),
      ),
    );
  }
}

class _DalgaPainter extends CustomPainter {
  _DalgaPainter(this.ilerleme, this.faz, this.aktif);

  final double ilerleme;
  final double faz;
  final bool aktif;

  // Sabit "ses dalgası" yükseklikleri.
  static const _h = [
    .35, .6, .45, .8, .55, .95, .7, .4, .65, .85, .5, .3, .7, .9, .6, .45, .75, .55, .35, .6, //
    .8, .5, .4, .7, .95, .65, .45, .55, .8, .6, .35, .5, .75, .9, .55, .4, .65, .5, .3, .45,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final n = _h.length;
    final w = size.width / n;
    for (var i = 0; i < n; i++) {
      final gecti = i / n <= ilerleme;
      var hh = _h[i];
      if (aktif && gecti) {
        hh = (hh * (0.75 + 0.25 * (1 + math.sin((faz * 2 + i / 7) * 2 * math.pi)) / 2)).clamp(0.15, 1.0);
      }
      final bh = size.height * hh;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * w + w * 0.2, (size.height - bh) / 2, w * 0.6, bh),
        const Radius.circular(2),
      );
      canvas.drawRRect(r, Paint()..color = gecti ? const Color(0xFFE2C27F) : Colors.white.withValues(alpha: 0.18));
    }
  }

  @override
  bool shouldRepaint(_DalgaPainter o) => o.ilerleme != ilerleme || o.faz != faz || o.aktif != aktif;
}
