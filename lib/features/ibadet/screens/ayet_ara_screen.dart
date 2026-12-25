import 'dart:async';

import 'package:flutter/material.dart';

import '../../../common/constant/surahs_info.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../dualar/data/quran_text_repository.dart';
import '../../dualar/widgets/quran_reader.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/arapca_arama.dart';
import '../widgets/ayet_dinle_sheet.dart';

/// Kur'an'da Arapça metinle ayet arama (internetsiz; Tanzil metni uygulamanın içinde).
/// Hareke, elif çeşitleri ve Uthmani işaretleri aramada yok sayılır; sonuçta orijinal metin gösterilir.
class AyetAraScreen extends StatefulWidget {
  const AyetAraScreen({super.key});

  @override
  State<AyetAraScreen> createState() => _AyetAraScreenState();
}

class _AyetAraScreenState extends State<AyetAraScreen> {
  final _ara = TextEditingController();
  Timer? _gecikme;
  List<AyetSonucu> _sonuclar = const [];
  int _toplam = 0;
  bool _hazirlaniyor = true;
  bool _araniyor = false;

  @override
  void initState() {
    super.initState();
    AyetArama.instance.hazirla().whenComplete(() {
      if (mounted) setState(() => _hazirlaniyor = false);
    });
  }

  @override
  void dispose() {
    _gecikme?.cancel();
    _ara.dispose();
    super.dispose();
  }

  void _degisti(String q) {
    _gecikme?.cancel();
    _gecikme = Timer(const Duration(milliseconds: 300), () => _calistir(q));
    setState(() {});
  }

  Future<void> _calistir(String q) async {
    setState(() => _araniyor = true);
    final (liste, toplam) = await AyetArama.instance.ara(q);
    if (!mounted || q != _ara.text) return;
    setState(() {
      _sonuclar = liste;
      _toplam = toplam;
      _araniyor = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final q = _ara.text.trim();
    return Scaffold(
      appBar: AppBar(title: Text(t.ayetAraTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: TextField(
              controller: _ara,
              onChanged: _degisti,
              textDirection: TextDirection.rtl,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontFamily: 'Amiri', fontSize: 20),
              decoration: InputDecoration(
                hintText: t.ayetAraHint,
                hintTextDirection: TextDirection.ltr,
                hintStyle: const TextStyle(fontFamily: null, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: q.isEmpty
                    ? IconButton(
                        tooltip: t.dinleCardTitle,
                        icon: const Icon(Icons.mic_rounded, color: AppColors.primary),
                        onPressed: () => ayetDinleAc(context),
                      )
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _ara.clear();
                          _degisti('');
                        },
                      ),
              ),
            ),
          ),
          if (_hazirlaniyor || _araniyor) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (q.isEmpty) ...[
                  _DinleKarti(onTap: () => ayetDinleAc(context)),
                  const SizedBox(height: 12),
                  InfoNote(t.ayetAraIntro, icon: Icons.menu_book_rounded),
                  Text(t.ayetAraSource, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                ] else if (!_araniyor && _sonuclar.isEmpty && !_hazirlaniyor)
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: Text(
                      t.ayetAraEmpty,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  )
                else ...[
                  if (_sonuclar.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8, left: 2),
                      child: Text(
                        _toplam > _sonuclar.length
                            ? t.ayetAraCountLimited(_toplam, _sonuclar.length)
                            : t.ayetAraCount(_toplam),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.goldDark),
                      ),
                    ),
                  for (final s in _sonuclar) _sonuc(s),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sonuc(AyetSonucu s) {
    return InfoCardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => QuranReaderPage.open(context, surah: s.sure, ayah: s.ayet),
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
                      '${s.sure}:${s.ayet}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      surahName(s.sure),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
                    ),
                  ),
                  Text(
                    arabicDigits(s.ayet),
                    style: const TextStyle(fontFamily: 'AmiriQuran', color: AppColors.goldDark),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                s.metin,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 21, height: 2.0, color: AppColors.paperInk),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Shazam" girişi: imamı dinleyip ayeti bul.
class _DinleKarti extends StatelessWidget {
  const _DinleKarti({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: kInfoCardShadow),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.gold.withValues(alpha: 0.95)),
                  child: const Icon(Icons.mic_rounded, size: 34, color: AppColors.emerald900),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.dinleCardTitle,
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t.dinleCardSub,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, height: 1.35),
                      ),
                    ],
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
