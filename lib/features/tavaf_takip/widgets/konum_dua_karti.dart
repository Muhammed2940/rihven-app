import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../dualar/data/dua_models.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/takip_dualari.dart';
import '../data/takip_metinleri.dart';

/// Konuma bağlı dua kartı. Yer değişince alttan kayarak yenisi gelir.
class KonumDuaKarti extends StatelessWidget {
  const KonumDuaKarti({super.key, required this.dua});

  final KonumDuasi? dua;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => SlideTransition(
        position: Tween(begin: const Offset(0, 0.18), end: Offset.zero).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: dua == null ? _bos() : _kart(dua!),
    );
  }

  Widget _bos() {
    return Container(
      key: const ValueKey('bos'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: kInfoCardShadow,
      ),
      child: const Row(
        children: [
          InfoIconBadge(Icons.place_rounded, size: 38),
          SizedBox(width: 12),
          Expanded(
            child: Text(TakipMetin.konumDuasiYok, style: TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _kart(KonumDuasi d) {
    return Container(
      key: ValueKey(d.id),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.7), width: 1.4),
        boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 5))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(d.ikon, color: AppColors.goldLight, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(d.yer,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                const InfoChip(TakipMetin.konumaGore, icon: Icons.my_location_rounded, strong: true),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (d.aciklama != null) InfoNote(d.aciklama!, warning: d.hervele),
                for (final (i, m) in d.dualar.indexed) ...[
                  if (i > 0) const Divider(height: 22),
                  TakipDuaMetni(dua: m, arapcaBoyut: 21),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// O anki şavtın duası (dualar sayfasındaki metinlerden). Birden çok dua varsa oklarla gezilir.
class SavtDuaKarti extends StatefulWidget {
  const SavtDuaKarti({super.key, required this.bolum});

  final DuaBolumu bolum;

  @override
  State<SavtDuaKarti> createState() => _SavtDuaKartiState();
}

class _SavtDuaKartiState extends State<SavtDuaKarti> {
  int _i = 0;

  @override
  void didUpdateWidget(covariant SavtDuaKarti old) {
    super.didUpdateWidget(old);
    if (old.bolum.title != widget.bolum.title) _i = 0;
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bolum;
    final n = b.dualar.length;
    final i = n == 0 ? 0 : _i.clamp(0, n - 1);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: InfoCardBox(
        key: ValueKey('${b.title}-$i'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const InfoIconBadge(Icons.menu_book_rounded, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(TakipMetin.savtDuasi,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.goldDark)),
                      Text(b.title,
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                    ],
                  ),
                ),
                if (n > 1) ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: i > 0 ? () => setState(() => _i = i - 1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Text('${i + 1}/$n', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: i < n - 1 ? () => setState(() => _i = i + 1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ],
            ),
            if (b.aciklama != null && i == 0) ...[
              const SizedBox(height: 6),
              Text(b.aciklama!, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.4)),
            ],
            if (n > 0) ...[
              const SizedBox(height: 10),
              TakipDuaMetni(dua: b.dualar[i], arapcaBoyut: 20),
            ],
          ],
        ),
      ),
    );
  }
}

/// Arapça (Amiri), Türkçe okunuş, anlam ve kaynakla tek dua.
/// Ekran Türkçe olduğundan uygulama dilinden bağımsız Türkçe alanlar gösterilir.
class TakipDuaMetni extends StatelessWidget {
  const TakipDuaMetni({super.key, required this.dua, this.arapcaBoyut = 22});

  final DuaMetni dua;
  final double arapcaBoyut;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dua.baslik != null) ...[
          Text(dua.baslik!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 6),
        ],
        if (dua.arapca != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(14)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                dua.arapca!,
                textAlign: TextAlign.center,
                style: AppTextStyles.arabic.copyWith(fontSize: arapcaBoyut),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(dua.okunus,
            style: const TextStyle(color: AppColors.text, fontSize: 14, fontStyle: FontStyle.italic, height: 1.4)),
        const SizedBox(height: 4),
        Text(dua.anlam, style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4)),
        if (dua.kaynak != null) ...[
          const SizedBox(height: 4),
          Text(dua.kaynak!, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
        ],
      ],
    );
  }
}
