import 'package:flutter/material.dart';

import '../../../common/constant/surahs_info.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../dualar/screens/zikirmatik.dart';
import '../data/esma_data.dart';
import '../data/esma_detay.dart';

/// Bir ismin ayrıntısı: anlam, mana, hikmet, Kur'an'da geçtiği ayet, hikâye (menkıbeler etiketli)
/// ve geleneksel zikir sayısı (ebced). İsimler arasında yatay kaydırarak geçilir.
class EsmaDetayScreen extends StatefulWidget {
  const EsmaDetayScreen({
    super.key,
    required this.baslangic,
    required this.favMi,
    required this.onFav,
    required this.onDinle,
  });

  final int baslangic;
  final bool Function(int no) favMi;
  final Future<void> Function(int no) onFav;
  final void Function(EsmaIsmi e) onDinle;

  @override
  State<EsmaDetayScreen> createState() => _EsmaDetayScreenState();
}

class _EsmaDetayScreenState extends State<EsmaDetayScreen> {
  late final PageController _pc = PageController(initialPage: widget.baslangic);
  late int _sira = widget.baslangic;
  Map<int, EsmaDetay> _detay = const {};

  @override
  void initState() {
    super.initState();
    EsmaDetayVeri.yukle().then((d) {
      if (mounted) setState(() => _detay = d);
    });
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final e = kEsmaulHusna[_sira];
    final fav = widget.favMi(e.no);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('${e.no} / 99'),
        actions: [
          IconButton(
            tooltip: l.esmaListen,
            icon: const Icon(Icons.volume_up_rounded),
            onPressed: () => widget.onDinle(e),
          ),
          IconButton(
            tooltip: l.esmaFavorite,
            icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: fav ? AppColors.goldLight : null),
            onPressed: () async {
              await widget.onFav(e.no);
              setState(() {});
            },
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pc,
        itemCount: kEsmaulHusna.length,
        onPageChanged: (i) => setState(() => _sira = i),
        itemBuilder: (_, i) => _Sayfa(isim: kEsmaulHusna[i], detay: _detay[kEsmaulHusna[i].no]),
      ),
    );
  }
}

class _Sayfa extends StatelessWidget {
  const _Sayfa({required this.isim, required this.detay});

  final EsmaIsmi isim;
  final EsmaDetay? detay;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final d = detay;
    final sayi = ebced(isim.ar);
    final turkce = Localizations.localeOf(context).languageCode == 'tr';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Başlık kartı
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          decoration: BoxDecoration(gradient: AppColors.petrolGradient, borderRadius: BorderRadius.circular(26)),
          child: Column(
            children: [
              Text(
                isim.ar,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Amiri', fontSize: 58, color: AppColors.goldLight, height: 1.5),
              ),
              Text(
                isim.okunus,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 10),
              Container(height: 2, width: 60, color: AppColors.gold),
              const SizedBox(height: 10),
              Text(
                isim.anlam.of(context),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, height: 1.45, color: Color(0xE6FFFFFF)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Zikir
        _Kutu(
          ikon: Icons.touch_app_rounded,
          baslik: l.esmaZikir,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.esmaZikirLine(isim.okunus.replaceFirst(RegExp(r'^[a-zçşğ]{1,3}-'), ''), sayi),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l.esmaZikirNote,
                      style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.petrol700,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ZikirCek(hedef: sayi))),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('$sayi', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              ),
            ],
          ),
        ),
        if (d == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              l.esmaDetailMissing,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
          )
        else ...[
          if (!turkce) _TurkceNotu(metin: l.ilmihalTurkishOnly),
          _Kutu(ikon: Icons.lightbulb_outline_rounded, baslik: l.esmaMana, child: _Metin(d.mana)),
          _Kutu(ikon: Icons.spa_outlined, baslik: l.esmaHikmet, child: _Metin(d.hikmet)),
          if (d.ayet != null)
            _Kutu(
              ikon: Icons.menu_book_rounded,
              baslik: l.esmaInQuran,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Metin('“${d.ayet!.meal}”'),
                  const SizedBox(height: 6),
                  Text(
                    '${surahName(d.ayet!.sure, 'tr')}, ${d.ayet!.ayet}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.goldDark),
                  ),
                ],
              ),
            ),
          if (d.hikaye != null) _HikayeKarti(h: d.hikaye!),
          if (d.not != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      d.not!,
                      style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          l.esmaSourceNote,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.4),
        ),
      ],
    );
  }
}

class _Kutu extends StatelessWidget {
  const _Kutu({required this.ikon, required this.baslik, required this.child});

  final IconData ikon;
  final String baslik;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 20, color: AppColors.petrol500),
              const SizedBox(width: 8),
              Text(
                baslik,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.petrol700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _Metin extends StatelessWidget {
  const _Metin(this.metin);

  final String metin;

  @override
  Widget build(BuildContext context) =>
      Text(metin, style: const TextStyle(fontSize: 17, height: 1.55, color: AppColors.text));
}

class _HikayeKarti extends StatelessWidget {
  const _HikayeKarti({required this.h});

  final EsmaHikaye h;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final etiket = switch (h.tur) {
      'hadis' => l.esmaStoryHadis,
      'kissa' => l.esmaStoryKissa,
      'siyer' => l.esmaStorySiyer,
      _ => l.esmaStoryMenkibe,
    };
    final menkibe = h.tur == 'menkibe';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_stories_rounded, size: 20, color: AppColors.goldDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  h.baslik,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: menkibe ? AppColors.gold.withValues(alpha: 0.18) : AppColors.mint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  etiket,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: menkibe ? AppColors.goldDark : AppColors.emerald800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Metin(h.metin),
          const SizedBox(height: 8),
          Text(
            '— ${h.kaynak}',
            style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, color: AppColors.goldDark),
          ),
          if (menkibe) ...[
            const SizedBox(height: 6),
            Text(l.esmaMenkibeNote, style: const TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.35)),
          ],
        ],
      ),
    );
  }
}

class _TurkceNotu extends StatelessWidget {
  const _TurkceNotu({required this.metin});

  final String metin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(metin, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
  );
}
