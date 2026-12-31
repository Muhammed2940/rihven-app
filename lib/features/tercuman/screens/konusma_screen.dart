import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../services/ceviri_motoru.dart';

/// Sesli konuşma (şartname §4 /translate/conversation): iki ayrı bas-konuş düğmesi.
/// Üst yarı karşıdaki kişiye dönüktür (ters çevrilmiş, Arapça); alt yarı kullanıcının (Türkçe).
/// Söylenen yazıya çevrilir → çevrilir → karşı tarafta yazılır ve o dilde sesli okunur.
class KonusmaScreen extends StatefulWidget {
  const KonusmaScreen({super.key});

  @override
  State<KonusmaScreen> createState() => _KonusmaScreenState();
}

class _Taraf {
  _Taraf(this.dil, this.konusma, this.tts);

  final String dil;
  final String konusma; // konuşma tanıma kodu
  final String tts;
  String duyulan = '';
  String ceviri = ''; // karşı taraftan gelen çeviri (bu tarafta gösterilir)
}

class _KonusmaScreenState extends State<KonusmaScreen> {
  final _stt = SpeechToText();
  final _tts = FlutterTts();
  final _ust = _Taraf('ar', 'ar-SA', 'ar-SA');
  final _alt = _Taraf('tr', 'tr-TR', 'tr-TR');
  _Taraf? _dinleyen;
  bool _cevriliyor = false;
  bool _cihazda = false; // son çeviri ML Kit'ten mi (Google atfı)
  bool _hazir = false;

  @override
  void initState() {
    super.initState();
    _stt
        .initialize(
          onStatus: (s) {
            if ((s == 'done' || s == 'notListening') && _dinleyen != null) _bitir();
          },
          onError: (e) {
            final d = _dinleyen;
            if (mounted) setState(() => _dinleyen = null);
            if (e.errorMsg.contains('language')) GlobalSnackbar.showInfo(l10n.tercumanNoSpeech);
            if (d != null && d.duyulan.isNotEmpty) _cevirVeOku(d);
          },
        )
        .then((ok) {
      if (!mounted) return;
      setState(() => _hazir = ok);
      if (!ok) GlobalSnackbar.showError(l10n.dinleNoPermission);
    });
  }

  @override
  void dispose() {
    _stt.cancel();
    _tts.stop();
    super.dispose();
  }

  Future<void> _bas(_Taraf t) async {
    if (!_hazir) return;
    if (_dinleyen == t) {
      await _stt.stop();
      return;
    }
    await _tts.stop();
    if (_stt.isListening) await _stt.stop();
    setState(() {
      _dinleyen = t;
      t.duyulan = '';
    });
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) {
        setState(() => t.duyulan = r.recognizedWords);
        if (r.finalResult) _bitir();
      },
      listenOptions: SpeechListenOptions(
        localeId: t.konusma,
        partialResults: true,
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  void _bitir() {
    final t = _dinleyen;
    if (t == null) return;
    setState(() => _dinleyen = null);
    if (t.duyulan.trim().isNotEmpty) _cevirVeOku(t);
  }

  Future<void> _cevirVeOku(_Taraf kaynak) async {
    final hedef = identical(kaynak, _ust) ? _alt : _ust;
    setState(() => _cevriliyor = true);
    try {
      final sonuc = await CeviriMotoru.instance.cevirAyrintili(kaynak.duyulan, kaynak.dil, hedef.dil);
      final s = sonuc.metin;
      if (!mounted) return;
      setState(() {
        hedef.ceviri = s;
        _cihazda = sonuc.kaynak == CeviriKaynagi.cihaz;
      });
      final r = await _tts.isLanguageAvailable(hedef.tts);
      if (r == true || r == 1) {
        await _tts.setLanguage(hedef.tts);
        await _tts.setSpeechRate(0.45);
        await _tts.speak(s);
      }
    } on CeviriPaketiYok {
      GlobalSnackbar.showInfo(l10n.tercumanNoInternet);
    } catch (_) {
      GlobalSnackbar.showError(l10n.tercumanFailed);
    } finally {
      if (mounted) setState(() => _cevriliyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(t.konusmaTitle)),
      body: Column(
        children: [
          Expanded(child: RotatedBox(quarterTurns: 2, child: _yari(_ust, ust: true))),
          Container(
            height: 34,
            color: AppColors.background,
            alignment: Alignment.center,
            child: _cevriliyor
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : _cihazda
                    ? Text(t.tercumanGoogleCredit, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted))
                    : const Icon(Icons.swap_vert_rounded, color: AppColors.textMuted),
          ),
          Expanded(child: _yari(_alt, ust: false)),
        ],
      ),
    );
  }

  Widget _yari(_Taraf taraf, {required bool ust}) {
    final t = context.l10n;
    final arapca = taraf.dil == 'ar';
    final dinliyor = _dinleyen == taraf;
    final etiket = arapca ? 'العربية' : t.tercumanLangTr;
    final ipucu = arapca ? 'اضغط وتكلّم' : t.konusmaTapToSpeak;
    final metin = taraf.ceviri.isNotEmpty ? taraf.ceviri : '';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: ust ? null : AppColors.primaryGradient,
        color: ust ? Colors.white : null,
        borderRadius: BorderRadius.circular(22),
        border: ust ? Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: 1.4) : null,
      ),
      child: Column(
        children: [
          Text(etiket,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: ust ? AppColors.goldDark : AppColors.goldLight)),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  dinliyor ? taraf.duyulan : metin,
                  textAlign: TextAlign.center,
                  textDirection: arapca ? TextDirection.rtl : TextDirection.ltr,
                  style: TextStyle(
                    fontSize: arapca ? 30 : 24,
                    fontFamily: arapca ? 'Amiri' : null,
                    height: 1.4,
                    color: dinliyor
                        ? (ust ? AppColors.textMuted : Colors.white70)
                        : (ust ? AppColors.emerald900 : Colors.white),
                  ),
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: () => _bas(taraf),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: dinliyor ? 92 : 80,
              height: dinliyor ? 92 : 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dinliyor ? AppColors.bordo : AppColors.gold,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Icon(dinliyor ? Icons.stop_rounded : Icons.mic_rounded, size: 40, color: Colors.white),
            ),
          ),
          const SizedBox(height: 6),
          Text(dinliyor ? (arapca ? 'جارٍ الاستماع…' : t.konusmaListening) : ipucu,
              textDirection: arapca ? TextDirection.rtl : TextDirection.ltr,
              style: TextStyle(fontSize: 12.5, color: ust ? AppColors.textMuted : Colors.white70)),
        ],
      ),
    );
  }
}
