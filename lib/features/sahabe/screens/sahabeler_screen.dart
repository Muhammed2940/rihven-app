import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../ilmihal/widgets/ilmihal_bloklari.dart';
import '../data/sahabe_veri.dart';
import '../widgets/sahabe_widgets.dart';
import 'sahabe_detay_screen.dart';

void _detayAc(BuildContext context, Sahabe s, String kaynak) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SahabeDetayScreen(sahabe: s, kaynakNotu: kaynak),
    ),
  );
}

/// Sahabeler: Cennetü'l-Bakî fotoğraflı başlık, arama ve dört bölüm kartı.
class SahabelerScreen extends StatefulWidget {
  const SahabelerScreen({super.key});

  @override
  State<SahabelerScreen> createState() => _SahabelerScreenState();
}

class _SahabelerScreenState extends State<SahabelerScreen> {
  final _arama = TextEditingController();
  late final Future<SahabeVeri> _veri = SahabeVeri.yukle();
  String _sorgu = '';

  @override
  void dispose() {
    _arama.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      body: FutureBuilder<SahabeVeri>(
        future: _veri,
        builder: (context, snap) {
          final v = snap.data;
          return CustomScrollView(
            slivers: [
              _ustBaslik(context),
              if (v == null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: snap.hasError
                        ? Text('${snap.error}')
                        : const CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  sliver: SliverList.list(
                    children: [
                      const IlmihalTurkceNotu(),
                      _AramaKutusu(
                        controller: _arama,
                        onChanged: (s) => setState(() => _sorgu = s),
                        onTemizle: () {
                          _arama.clear();
                          setState(() => _sorgu = '');
                        },
                      ),
                      const SizedBox(height: 16),
                      if (_sorgu.trim().isEmpty) ...[
                        Text(
                          l.sahabeIntro,
                          style: const TextStyle(fontSize: 15.5, height: 1.55, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 16),
                        for (final id in SahabeVeri.bolumIdleri) ...[
                          _BolumKarti(
                            bilgi: SahabeBolumBilgi.of(context, id),
                            sayi: v.bolum(id).length,
                            onTap: () => Navigator.of(
                              context,
                            ).push(MaterialPageRoute<void>(builder: (_) => SahabeBolumScreen(bolumId: id))),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 4),
                        IlmihalKaynakKutusu(metin: v.kaynak),
                      ] else
                        ..._sonuclar(context, v),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _sonuclar(BuildContext context, SahabeVeri v) {
    final bulunan = v.ara(_sorgu);
    if (bulunan.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Text(
            context.l10n.sahabeNoResult,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: AppColors.textMuted),
          ),
        ),
      ];
    }
    return [
      for (final s in bulunan) ...[
        SahabeSatiri(sahabe: s, onTap: () => _detayAc(context, s, v.kaynak)),
        const SizedBox(height: 10),
      ],
    ];
  }

  Widget _ustBaslik(BuildContext context) {
    final l = context.l10n;
    return SliverAppBar(
      pinned: true,
      expandedHeight: 250,
      backgroundColor: AppColors.petrol900,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Text(l.sahabeTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Cennetü'l-Bakî: binlerce sahabenin medfun olduğu Medine kabristanı.
            Image.asset(
              'assets/images/gezi/baki.webp',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.petrolGradient)),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.petrol900.withValues(alpha: 0.75),
                    AppColors.petrol900.withValues(alpha: 0.1),
                    AppColors.petrol900.withValues(alpha: 0.6),
                    AppColors.petrol900.withValues(alpha: 0.95),
                  ],
                  stops: const [0, 0.32, 0.65, 1],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      'رَضِيَ اللَّهُ عَنْهُمْ وَرَضُوا عَنْهُ',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 27,
                        color: AppColors.goldLight,
                        height: 1.35,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 10)],
                      ),
                    ),
                  ),
                  Text(
                    l.sahabeSubtitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      height: 1.4,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AramaKutusu extends StatelessWidget {
  const _AramaKutusu({required this.controller, required this.onChanged, required this.onTemizle});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onTemizle;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 17),
      decoration: InputDecoration(
        hintText: context.l10n.sahabeSearchHint,
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(icon: const Icon(Icons.close_rounded), onPressed: onTemizle),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
      ),
    );
  }
}

class _BolumKarti extends StatelessWidget {
  const _BolumKarti({required this.bilgi, required this.sayi, required this.onTap});

  final SahabeBolumBilgi bilgi;
  final int sayi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = bilgi.renk;
    return Material(
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [r, Color.lerp(r, Colors.black, 0.4)!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.6)),
                ),
                child: Icon(bilgi.ikon, color: AppColors.goldLight, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bilgi.baslik,
                      style: const TextStyle(color: Colors.white, fontSize: 18.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      bilgi.alt,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.l10n.sahabeCount(sayi),
                      style: const TextStyle(color: AppColors.goldLight, fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bir bölümün sahabe listesi.
class SahabeBolumScreen extends StatelessWidget {
  const SahabeBolumScreen({super.key, required this.bolumId});

  final String bolumId;

  @override
  Widget build(BuildContext context) {
    final bilgi = SahabeBolumBilgi.of(context, bolumId);
    return Scaffold(
      appBar: AppBar(title: Text(bilgi.baslik)),
      body: FutureBuilder<SahabeVeri>(
        future: SahabeVeri.yukle(),
        builder: (context, snap) {
          final v = snap.data;
          if (v == null) {
            return snap.hasError
                ? Center(child: Text('${snap.error}'))
                : const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          final liste = v.bolum(bolumId);
          final hadis = bolumId == 'hadis';
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              const IlmihalTurkceNotu(),
              Text(bilgi.alt, style: const TextStyle(fontSize: 15.5, height: 1.5, color: AppColors.textMuted)),
              const SizedBox(height: 14),
              for (final s in liste) ...[
                SahabeSatiri(sahabe: s, rivayetGoster: hadis, onTap: () => _detayAc(context, s, v.kaynak)),
                const SizedBox(height: 10),
              ],
              if (hadis) ...[const SizedBox(height: 6), IlmihalKaynakKutusu(metin: context.l10n.sahabeHadisNote)],
            ],
          );
        },
      ),
    );
  }
}
