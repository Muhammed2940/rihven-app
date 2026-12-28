import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/widgets/quick_action_card.dart';
import '../data/hac_takvimi.dart';

/// Ana sayfada hac yaklaşırken (Arefe'ye 180 gün kala, 13 Zilhicce'ye kadar) görünen kart.
class HacAnaSayfaKarti extends StatelessWidget {
  const HacAnaSayfaKarti({super.key});

  @override
  Widget build(BuildContext context) {
    final t = HacTakvimi.hesapla();
    if (!t.anaSayfadaGoster) return const SizedBox.shrink();
    final l = context.l10n;
    final kalan = t.arefeyeKalan;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: QuickActionCard(
        icon: FlutterIslamicIcons.solidHadji,
        title: kalan > 0 ? '${l.hacTitle} · ${l.hacDaysLeft(kalan)}' : l.hacTitle,
        subtitle: t.mevsimde ? l.hacSeasonCardSub : l.hacCardSub,
        color: AppColors.emerald800,
        onTap: () => Navigator.pushNamed(context, '/hac-rehberi'),
      ),
    );
  }
}
