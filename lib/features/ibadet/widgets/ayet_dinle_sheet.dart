import 'dart:async';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../common/constant/surahs_info.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../dualar/widgets/quran_reader.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../data/arapca_arama.dart';

/// "Shazam" mantığı: imamın okuyuşunu dinler, Arapça yazıya çevirir ve en çok benzeyen
/// ayetleri canlı olarak listeler. Sonuçlar "olası ayet"tir; kesin tanıma iddiası yoktur.
///
/// Konuşma tanıma cihazın servisiyle yapılır (Android: Google konuşma tanıma). Arapça
/// çevrimdışı paket yüklü değilse ses tanıma için internet gerekebilir.
Future<void> ayetDinleAc(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.background,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => const _AyetDinleSayfasi(),
);

class _AyetDinleSayfasi extends StatefulWidget {
  const _AyetDinleSayfasi();

  @override
  State<_AyetDinleSayfasi> createState() => _AyetDinleSayfasiState();
}

enum _Durum { hazirlaniyor, dinliyor, durdu, izinYok, dilYok }

class _AyetDinleSayfasiState extends State<_AyetDinleSayfasi> with SingleTickerProviderStateMixin {
  final _stt = SpeechToText();
  late final AnimationController _nabiz = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat();

  _Durum _durum = _Durum.hazirlaniyor;
  String? _dilId;
  bool _aktif = false;

  /// Önceki dinleme turlarından biriken metin + şu anki turun metni.
  String _birikmis = '';
  String _anlik = '';
  double _ses = 0;
  List<OlasiAyet> _adaylar = const [];
  Timer? _eslestirGecikme;

  String get _duyulan => '$_birikmis $_anlik'.trim();

  @override
  void initState() {
    super.initState();
    AyetArama.instance.hazirla();
    _baslat();
  }

  @override
  void dispose() {
    _aktif = false;
    _eslestirGecikme?.cancel();
    _stt.cancel();
    _nabiz.dispose();
    super.dispose();
  }

  Future<void> _baslat() async {
    bool ok;
    try {
      ok = await _stt.initialize(onStatus: _durumDegisti, onError: _hata);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      setState(() => _durum = _Durum.izinYok);
      return;
    }
    // Servisin dil listesi çoğu cihazda yalnız ÇEVRİMDIŞI indirilmiş dilleri içerir; Arapça orada
    // olmasa da servis internetle tanıyabilir. Bu yüzden listede yoksa da ar-SA ile denenir.
    try {
      final ar = (await _stt.locales()).where((l) => l.localeId.toLowerCase().startsWith('ar')).toList();
      _dilId = ar.isEmpty
          ? 'ar-SA'
          : (ar.where((l) => l.localeId.toLowerCase().replaceAll('-', '_') == 'ar_sa').firstOrNull ?? ar.first)
                .localeId;
    } catch (_) {
      _dilId = 'ar-SA';
    }
    _aktif = true;
    await _dinle();
  }

  Future<void> _dinle() async {
    if (!_aktif || !mounted) return;
    setState(() => _durum = _Durum.dinliyor);
    try {
      await _stt.listen(
        onResult: _sonuc,
        onSoundLevelChange: (l) {
          if (mounted) setState(() => _ses = ((l + 2) / 12).clamp(0.0, 1.0));
        },
        listenOptions: SpeechListenOptions(
          localeId: _dilId,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 8),
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: false,
        ),
      );
    } catch (_) {
      _yenidenDinle();
    }
  }

  void _sonuc(SpeechRecognitionResult r) {
    _anlik = r.recognizedWords;
    if (r.finalResult) {
      _birikmis = _kirp('$_birikmis $_anlik');
      _anlik = '';
    }
    setState(() {});
    _eslestirGecikme?.cancel();
    _eslestirGecikme = Timer(const Duration(milliseconds: 350), _eslestir);
  }

  /// Son ~40 kelime yeter (okuyuş ilerledikçe eski kısım düşer).
  String _kirp(String s) {
    final w = s.trim().split(RegExp(r'\s+'));
    return w.length <= 40 ? w.join(' ') : w.sublist(w.length - 40).join(' ');
  }

  Future<void> _eslestir() async {
    final l = await AyetArama.instance.dinlemeEslestir(_duyulan);
    if (!mounted) return;
    if (l.isNotEmpty || _duyulan.isEmpty) setState(() => _adaylar = l);
  }

  /// Dil desteklenmiyor / izin yok gibi kalıcı hatalarda dur; diğerlerinde (sessizlik vb.) yeniden dinle.
  void _hata(SpeechRecognitionError e) {
    final m = e.errorMsg;
    if (m.contains('language')) {
      _aktif = false;
      if (mounted) setState(() => _durum = _Durum.dilYok);
    } else if (m.contains('permission') || m.contains('insufficient')) {
      _aktif = false;
      if (mounted) setState(() => _durum = _Durum.izinYok);
    } else {
      _yenidenDinle();
    }
  }

  void _durumDegisti(String s) {
    if ((s == 'done' || s == 'notListening') && _aktif) _yenidenDinle();
  }

  void _yenidenDinle() {
    if (!_aktif) return;
    Future.delayed(const Duration(milliseconds: 250), () {
      if (_aktif && mounted && !_stt.isListening) _dinle();
    });
  }

  Future<void> _durdur() async {
    _aktif = false;
    await _stt.stop();
    if (mounted) setState(() => _durum = _Durum.durdu);
  }

  Future<void> _tekrar() async {
    setState(() {
      _birikmis = '';
      _anlik = '';
      _adaylar = const [];
    });
    _aktif = true;
    await _dinle();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final yukseklik = MediaQuery.sizeOf(context).height * 0.86;
    return SizedBox(
      height: yukseklik,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 18),
            _daire(),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _durumMetni(t),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text),
              ),
            ),
            if (_duyulan.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: Text(
                  _duyulan,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Amiri', fontSize: 16, color: AppColors.textMuted),
                ),
              ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                children: [
                  if (_adaylar.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8, left: 2),
                      child: Text(
                        t.dinleCandidates,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.goldDark),
                      ),
                    ),
                  for (var i = 0; i < _adaylar.length; i++) _aday(_adaylar[i], i == 0),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _durum == _Durum.dinliyor
                  ? OutlinedButton.icon(
                      onPressed: _durdur,
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                      icon: const Icon(Icons.stop_rounded),
                      label: Text(t.dinleStop),
                    )
                  : (_durum == _Durum.durdu
                        ? ElevatedButton.icon(
                            onPressed: _tekrar,
                            style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                            icon: const Icon(Icons.mic_rounded),
                            label: Text(t.dinleAgain),
                          )
                        : const SizedBox.shrink()),
            ),
          ],
        ),
      ),
    );
  }

  String _durumMetni(AppLocalizations t) => switch (_durum) {
    _Durum.hazirlaniyor => t.dinlePreparing,
    _Durum.dinliyor => _adaylar.isEmpty ? t.dinleListening : t.dinleKeepListening,
    _Durum.durdu => _adaylar.isEmpty ? t.dinleNothing : t.dinleStopped,
    _Durum.izinYok => t.dinleNoPermission,
    _Durum.dilYok => t.dinleNoArabic,
  };

  Widget _daire() {
    final dinliyor = _durum == _Durum.dinliyor;
    return SizedBox(
      width: 170,
      height: 170,
      child: AnimatedBuilder(
        animation: _nabiz,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            if (dinliyor)
              for (final gecikme in [0.0, 0.5])
                Builder(
                  builder: (_) {
                    final v = (_nabiz.value + gecikme) % 1.0;
                    return Container(
                      width: 100 + 70 * v,
                      height: 100 + 70 * v,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.gold.withValues(alpha: 0.28 * (1 - v)),
                      ),
                    );
                  },
                ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 100 + (dinliyor ? 14 * _ses : 0),
              height: 100 + (dinliyor ? 14 * _ses : 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: dinliyor
                    ? AppColors.primaryGradient
                    : const LinearGradient(colors: [AppColors.textMuted, AppColors.emerald700]),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.emerald900.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(dinliyor ? Icons.graphic_eq_rounded : Icons.mic_none_rounded, size: 46, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aday(OlasiAyet a, bool enIyi) {
    final t = context.l10n;
    final s = a.sonuc;
    final guclu = a.kapsama >= 0.8;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: enIyi ? Border.all(color: AppColors.gold, width: 1.5) : null,
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.of(context).pop();
            QuranReaderPage.open(context, surah: s.sure, ayah: s.ayet);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        '${s.sure}:${s.ayet}${a.sonrakiyleBirlikte ? '–${s.ayet + 1}' : ''}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        surahName(s.sure),
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: guclu ? AppColors.goldSoft : AppColors.background,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        guclu ? t.dinleStrong : t.dinlePossible,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: guclu ? AppColors.goldDark : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  s.metin,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 19,
                    height: 1.9,
                    color: AppColors.paperInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
