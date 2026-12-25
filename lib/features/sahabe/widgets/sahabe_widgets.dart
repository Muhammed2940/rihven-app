import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/sahabe_veri.dart';

/// Bölüm kartının başlığı, alt yazısı, ikonu ve rengi.
class SahabeBolumBilgi {
  const SahabeBolumBilgi({required this.baslik, required this.alt, required this.ikon, required this.renk});

  final String baslik;
  final String alt;
  final IconData ikon;
  final Color renk;

  static SahabeBolumBilgi of(BuildContext context, String id) {
    final l = context.l10n;
    return switch (id) {
      'hulefa' => SahabeBolumBilgi(
        baslik: l.sahabeSectionHulefa,
        alt: l.sahabeSectionHulefaSub,
        ikon: FlutterIslamicIcons.solidMosque,
        renk: AppColors.emerald600,
      ),
      'erkek' => SahabeBolumBilgi(
        baslik: l.sahabeSectionErkek,
        alt: l.sahabeSectionErkekSub,
        ikon: Icons.shield_rounded,
        renk: AppColors.petrol500,
      ),
      'kadin' => SahabeBolumBilgi(
        baslik: l.sahabeSectionKadin,
        alt: l.sahabeSectionKadinSub,
        ikon: Icons.local_florist_rounded,
        renk: AppColors.bordo,
      ),
      _ => SahabeBolumBilgi(
        baslik: l.sahabeSectionHadis,
        alt: l.sahabeSectionHadisSub,
        ikon: FlutterIslamicIcons.solidQuran2,
        renk: AppColors.goldDark,
      ),
    };
  }

  /// Sahabenin ilk bölümünün rengi (liste yuvarlağı ve başlık kartı için).
  static Color renkFor(Sahabe s) => switch (s.bolumler.isEmpty ? '' : s.bolumler.first) {
    'hulefa' => AppColors.emerald600,
    'erkek' => AppColors.petrol500,
    'kadin' => AppColors.bordo,
    _ => AppColors.goldDark,
  };
}

/// Baş harfli renkli yuvarlak.
class SahabeHarfi extends StatelessWidget {
  const SahabeHarfi({super.key, required this.sahabe, this.boyut = 54, this.renk});

  final Sahabe sahabe;
  final double boyut;
  final Color? renk;

  @override
  Widget build(BuildContext context) {
    final r = renk ?? SahabeBolumBilgi.renkFor(sahabe);
    return Container(
      width: boyut,
      height: boyut,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [r, Color.lerp(r, Colors.black, 0.35)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.8), width: 2),
      ),
      child: Text(
        sahabe.basHarf,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: boyut * 0.42),
      ),
    );
  }
}

/// Listede bir sahabe satırı.
class SahabeSatiri extends StatelessWidget {
  const SahabeSatiri({super.key, required this.sahabe, required this.onTap, this.rivayetGoster = false});

  final Sahabe sahabe;
  final VoidCallback onTap;
  final bool rivayetGoster;

  @override
  Widget build(BuildContext context) {
    final s = sahabe;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SahabeHarfi(sahabe: s),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.tamAd,
                      style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    if (s.ar.isNotEmpty)
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          s.ar,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 17,
                            color: AppColors.goldDark,
                            height: 1.5,
                          ),
                        ),
                      ),
                    if (s.unvan.isNotEmpty)
                      Text(
                        s.unvan,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary),
                      ),
                    const SizedBox(height: 4),
                    Text(s.kisa, style: const TextStyle(fontSize: 15, height: 1.45, color: AppColors.textMuted)),
                    if (rivayetGoster && s.rivayet != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.goldSoft,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
                        ),
                        child: Text(
                          context.l10n.sahabeNarrations(s.rivayet!),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.goldDark),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
