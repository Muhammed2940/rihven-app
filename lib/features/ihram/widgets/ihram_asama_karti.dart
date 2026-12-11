import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../info_screen/data/l10n_text.dart';
import '../../info_screen/screens/ihram_restrictions_screen.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../simulasyon/widgets/simulasyon_widgets.dart';
import '../data/ihram_asamalari.dart';
import 'telbiye_sayaci.dart';

/// Veri dosyasındaki metin ya [L10nText] ya da düz [String]dir.
String ihramMetin(BuildContext context, Object m) => m is L10nText ? m.of(context) : m.toString();

/// Dikey zaman çizelgesinde tek aşama: solda numaralı çizgi, sağda açılır kart.
class IhramAsamaKarti extends StatelessWidget {
  const IhramAsamaKarti({
    super.key,
    required this.asama,
    required this.sira,
    required this.tamamlandi,
    required this.oneCikan,
    required this.acik,
    required this.sonMu,
    required this.onAcKapa,
    required this.onTamamla,
    this.oncekiTamam = false,
  });

  final IhramAsamasi asama;

  /// 1'den başlayan sıra.
  final int sira;
  final bool tamamlandi;
  final bool oneCikan;
  final bool acik;
  final bool sonMu;

  /// Bir önceki aşama tamamlandı mı (üstteki çizginin rengi için).
  final bool oncekiTamam;
  final VoidCallback onAcKapa;
  final VoidCallback onTamamla;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Ray(sira: sira, tamamlandi: tamamlandi, oneCikan: oneCikan, ilkMi: sira == 1, sonMu: sonMu, oncekiTamam: oncekiTamam),
          const SizedBox(width: 10),
          Expanded(child: _kart(context)),
        ],
      ),
    );
  }

  Widget _kart(BuildContext context) {
    final kenar = oneCikan
        ? Border.all(color: AppColors.gold, width: 1.6)
        : Border.all(color: tamamlandi ? AppColors.sage.withValues(alpha: 0.6) : Colors.transparent);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        gradient: oneCikan
            ? const LinearGradient(
                colors: [AppColors.goldSoft, AppColors.surface],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: [0, 0.55],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: kenar,
        boxShadow: kInfoCardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onAcKapa,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: [
                  InfoIconBadge(asama.ikon, size: 40, color: oneCikan ? AppColors.goldDark : AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (oneCikan || tamamlandi)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Wrap(spacing: 6, children: [
                              if (oneCikan) const InfoChip('Şimdi', icon: Icons.near_me_rounded, strong: true),
                              if (tamamlandi) const InfoChip('Tamamlandı', icon: Icons.check_rounded),
                            ]),
                          ),
                        Text(asama.baslik,
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                        const SizedBox(height: 2),
                        Text(asama.ozet, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.3)),
                      ],
                    ),
                  ),
                  Icon(acik ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      color: acik ? AppColors.primary : AppColors.textMuted),
                ],
              ),
            ),
          ),
          if (acik) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: _icerik(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _icerik(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in asama.gruplar) ...[
          if (g.baslik != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Row(children: [
                if (g.ikon != null) ...[Icon(g.ikon, size: 18, color: AppColors.primary), const SizedBox(width: 6)],
                Text(g.baslik!,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.primary)),
              ]),
            ),
          for (final m in g.maddeler) BulletText(ihramMetin(context, m)),
        ],
        if (asama.dua != null) ...[
          const SizedBox(height: 6),
          DuaMetniGorunumu(dua: asama.dua!),
          const SizedBox(height: 10),
        ],
        for (final a in asama.araclar) ...[_arac(context, a), const SizedBox(height: 10)],
        for (final n in asama.notlar) InfoNote(ihramMetin(context, n)),
        for (final u in asama.uyarilar) InfoNote(ihramMetin(context, u), warning: true),
        const SizedBox(height: 6),
        tamamlandi
            ? OutlinedButton.icon(
                onPressed: onTamamla,
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: const Text('İşareti kaldır'),
              )
            : ElevatedButton.icon(
                onPressed: onTamamla,
                icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
                label: const Text('Tamamlandım'),
              ),
      ],
    );
  }

  Widget _arac(BuildContext context, IhramAsamaAraci a) {
    switch (a) {
      case IhramAsamaAraci.telbiyeSayaci:
        return const TelbiyeSayaci();
      case IhramAsamaAraci.yasaklarEkrani:
        return OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const IhramRestrictionsScreen()),
          ),
          icon: const Icon(Icons.list_alt_rounded, size: 18),
          label: const Text('Tüm ihram yasaklarını gör'),
        );
      case IhramAsamaAraci.tavafSimulasyonu:
        return OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pushNamed('/tavaf-simulasyonu'),
          icon: const Icon(Icons.threesixty_rounded, size: 18),
          label: const Text('Tavaf simülasyonunu aç'),
        );
    }
  }
}

/// Soldaki zaman çizelgesi rayı: üst çizgi, numaralı daire, alt çizgi.
class _Ray extends StatelessWidget {
  const _Ray({
    required this.sira,
    required this.tamamlandi,
    required this.oneCikan,
    required this.ilkMi,
    required this.sonMu,
    required this.oncekiTamam,
  });

  final int sira;
  final bool tamamlandi;
  final bool oneCikan;
  final bool ilkMi;
  final bool sonMu;
  final bool oncekiTamam;

  @override
  Widget build(BuildContext context) {
    final Color dolgu;
    final Color kenar;
    final Widget ic;
    if (tamamlandi) {
      dolgu = AppColors.primary;
      kenar = AppColors.primary;
      ic = const Icon(Icons.check_rounded, color: Colors.white, size: 18);
    } else if (oneCikan) {
      dolgu = AppColors.gold;
      kenar = AppColors.goldLight;
      ic = Text('$sira', style: const TextStyle(color: AppColors.onAccent, fontWeight: FontWeight.w800));
    } else {
      dolgu = AppColors.surface;
      kenar = AppColors.sage;
      ic = Text('$sira', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700));
    }
    Color cizgi(bool dolu) => dolu ? AppColors.primary : AppColors.sage.withValues(alpha: 0.5);
    return SizedBox(
      width: 34,
      child: Column(
        children: [
          Container(width: 2.5, height: 18, color: ilkMi ? Colors.transparent : cizgi(oncekiTamam)),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dolgu,
              shape: BoxShape.circle,
              border: Border.all(color: kenar, width: 2),
              boxShadow: oneCikan
                  ? [BoxShadow(color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 10)]
                  : null,
            ),
            child: ic,
          ),
          Expanded(
            child: Container(width: 2.5, color: sonMu ? Colors.transparent : cizgi(tamamlandi)),
          ),
        ],
      ),
    );
  }
}
