import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../ilmihal/widgets/ilmihal_bloklari.dart';
import '../data/sahabe_veri.dart';
import '../widgets/sahabe_widgets.dart';

/// Bir sahabenin ayrıntısı: başlık kartı, hayatı, ahlakı, hatıraları, hadisleri ve kaynakları.
class SahabeDetayScreen extends StatelessWidget {
  const SahabeDetayScreen({super.key, required this.sahabe, this.kaynakNotu = ''});

  final Sahabe sahabe;

  /// Bölümün genel kaynak notu (hadis numaralandırması vb.).
  final String kaynakNotu;

  static const _govde = TextStyle(fontSize: 17, height: 1.6, color: AppColors.text);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = sahabe;
    final kaynak = [
      '${l.sahabeSources}:',
      for (final k in s.kaynaklar) '• $k',
      if (kaynakNotu.isNotEmpty) '\n$kaynakNotu',
    ].join('\n');
    return Scaffold(
      appBar: AppBar(title: Text(s.tamAd)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const IlmihalTurkceNotu(),
          _BaslikKarti(sahabe: s),
          if (s.hayat.isNotEmpty) ...[
            _Baslik(ikon: Icons.auto_stories_rounded, metin: l.sahabeLife),
            for (final b in s.hayat) IlmihalBlokWidget(blok: b),
          ],
          if (s.dikkat.isNotEmpty) ...[
            _Baslik(ikon: Icons.favorite_rounded, metin: l.sahabeTraits),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.sage.withValues(alpha: 0.6)),
              ),
              child: Column(
                children: [
                  for (final d in s.dikkat)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 3),
                            child: Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 22),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(d, style: _govde)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (s.anilar.isNotEmpty) ...[
            _Baslik(ikon: Icons.handshake_rounded, metin: l.sahabeMemories),
            for (final a in s.anilar) _AniKarti(ani: a),
          ],
          if (s.hadisler.isNotEmpty) ...[
            _Baslik(ikon: Icons.format_quote_rounded, metin: l.sahabeHadiths),
            for (final h in s.hadisler) _HadisKarti(hadis: h),
          ],
          const SizedBox(height: 18),
          IlmihalKaynakKutusu(metin: kaynak),
        ],
      ),
    );
  }
}

class _BaslikKarti extends StatelessWidget {
  const _BaslikKarti({required this.sahabe});

  final Sahabe sahabe;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = sahabe;
    Widget satir(IconData ikon, String etiket, String deger) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 18, color: AppColors.goldLight),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$etiket: ',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.goldLight),
                  ),
                  TextSpan(text: deger),
                ],
              ),
              style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4),
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.petrolGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SahabeHarfi(sahabe: s, boyut: 62),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.tamAd,
                      style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      s.dua,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13.5,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    if (s.ar.isNotEmpty)
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          s.ar,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 21,
                            color: AppColors.goldLight,
                            height: 1.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (s.unvan.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.6)),
              ),
              child: Text(
                s.unvan,
                style: const TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(s.kisa, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5)),
          const Divider(height: 22, color: Colors.white24),
          if (s.dogum.isNotEmpty) satir(Icons.wb_sunny_outlined, l.sahabeBorn, s.dogum),
          if (s.vefat.isNotEmpty) satir(Icons.nightlight_round, l.sahabeDied, s.vefat),
          if (s.kabir.isNotEmpty) satir(Icons.place_rounded, l.sahabeGrave, s.kabir),
          if (s.rivayet != null) satir(Icons.menu_book_rounded, l.sahabeHadiths, l.sahabeNarrations(s.rivayet!)),
        ],
      ),
    );
  }
}

class _Baslik extends StatelessWidget {
  const _Baslik({required this.ikon, required this.metin});

  final IconData ikon;
  final String metin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(ikon, color: AppColors.goldDark, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              metin,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
            ),
          ),
        ],
      ),
    );
  }
}

/// Peygamberimizle hatıra kartı: altın kenarlı, kaynak italik.
class _AniKarti extends StatelessWidget {
  const _AniKarti({required this.ani});

  final SahabeAni ani;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.paperGold, width: 1.4),
        boxShadow: [
          BoxShadow(color: AppColors.gold.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: AppColors.goldDark, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ani.baslik,
                  style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: AppColors.paperInk),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(ani.metin, style: const TextStyle(fontSize: 17, height: 1.6, color: AppColors.paperInk)),
          if (ani.kaynak.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              ani.kaynak,
              style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, color: AppColors.goldDark),
            ),
          ],
        ],
      ),
    );
  }
}

class _HadisKarti extends StatelessWidget {
  const _HadisKarti({required this.hadis});

  final SahabeHadis hadis;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: const Border(left: BorderSide(color: AppColors.primary, width: 4)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(hadis.metin, style: const TextStyle(fontSize: 17, height: 1.6, color: AppColors.text)),
          if (hadis.kaynak.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              hadis.kaynak,
              style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}
