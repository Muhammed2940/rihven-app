import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart' show kInfoCardShadow;

/// Dualar sekmesindeki ayet / hadis kartlarının ortak başlık satırı.
class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.icon, required this.title, required this.color, this.trailing});

  final IconData icon;
  final String title;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.3),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Altın ince çizgi (kart içinde başlık ile metin arasında).
class _GoldRule extends StatelessWidget {
  const _GoldRule();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1.2,
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          AppColors.gold.withValues(alpha: 0.55),
          AppColors.goldLight.withValues(alpha: 0.0),
        ]),
      ),
    );
  }
}

/// En üstteki ayet kartı: krem / altın yumuşak zemin, ince altın kenar.
class DualarAyetCard extends StatelessWidget {
  const DualarAyetCard({super.key, required this.title, required this.text, required this.source});

  final String title;
  final String text;
  final String source;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.goldSoft, Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
        boxShadow: kInfoCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(icon: Icons.format_quote_rounded, title: title, color: AppColors.goldDark),
          const _GoldRule(),
          Text(
            text,
            style: AppTextStyles.body.copyWith(fontSize: 15, height: 1.5, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              source,
              style: const TextStyle(fontSize: 12.5, color: AppColors.primary, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ayetin altındaki hadis kartı: beyazdan nane yeşiline geçiş, adaçayı kenar.
class DualarHadisCard extends StatelessWidget {
  const DualarHadisCard({
    super.key,
    required this.title,
    required this.text,
    required this.source,
    this.arabic = false,
    this.onNext,
    this.nextTooltip,
  });

  final String title;
  final String text;
  final String source;

  /// Metin Arapça ise Amiri yazı tipiyle çizilir.
  final bool arabic;
  final VoidCallback? onNext;
  final String? nextTooltip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, AppColors.mint.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.45)),
        boxShadow: kInfoCardShadow,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardHeader(
              icon: Icons.auto_stories_rounded,
              title: title,
              color: AppColors.primary,
              trailing: onNext == null
                  ? null
                  : IconButton(
                      onPressed: onNext,
                      tooltip: nextTooltip,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.refresh_rounded, color: AppColors.gold, size: 22),
                    ),
            ),
            const _GoldRule(),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Column(
                key: ValueKey(text),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    style: arabic
                        ? AppTextStyles.arabic.copyWith(fontSize: 19, height: 1.9)
                        : AppTextStyles.body.copyWith(fontSize: 14.5, height: 1.55),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.goldSoft,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        source,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.goldDark),
                      ),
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

/// Satır ikonunun renk tonu.
enum DualarTone { emerald, gold }

/// Dualar listesindeki tek satır (profildeki QuickActionCard ile aynı dil):
/// beyaz kart, renkli ince kenar, geçişli ikon kutusu, başlık + açıklama, ok.
class DualarMenuRow extends StatelessWidget {
  const DualarMenuRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.tone = DualarTone.emerald,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final DualarTone tone;

  @override
  Widget build(BuildContext context) {
    final gold = tone == DualarTone.gold;
    final gradient = gold ? const [AppColors.gold, AppColors.goldLight] : const [AppColors.emerald600, AppColors.sage];
    final edge = gold ? AppColors.gold : AppColors.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Ink(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: edge.withValues(alpha: 0.18)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: Colors.white, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.chevron_right_rounded, color: gold ? AppColors.goldDark : AppColors.primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
