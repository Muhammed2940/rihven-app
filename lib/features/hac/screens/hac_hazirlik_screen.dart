import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../ilmihal/widgets/ilmihal_bloklari.dart';
import '../../info_screen/widgets/info_widgets.dart' show InfoSectionLabel;
import '../data/hac_hazirlik.dart';

/// Hacca gitmeden önce işaretlenebilir hazırlık listesi (cihazda saklanır).
class HacHazirlikScreen extends StatefulWidget {
  const HacHazirlikScreen({super.key});

  @override
  State<HacHazirlikScreen> createState() => _HacHazirlikScreenState();
}

class _HacHazirlikScreenState extends State<HacHazirlikScreen> {
  final _depo = HacHazirlikDeposu.instance;

  @override
  void initState() {
    super.initState();
    _depo.yukle();
  }

  static IconData _ikon(String ad) => switch (ad) {
    'evrak' => Icons.badge_rounded,
    'saglik' => Icons.medical_services_rounded,
    'bavul' => Icons.luggage_rounded,
    _ => FlutterIslamicIcons.solidPrayer,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.hacChecklist),
        actions: [
          IconButton(
            tooltip: l.hacChecklistReset,
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: _depo.sifirla,
          ),
        ],
      ),
      body: ValueListenableBuilder<Set<String>>(
        valueListenable: _depo.isaretli,
        builder: (context, s, _) {
          final toplam = _depo.toplam;
          final yapilan = s.length.clamp(0, toplam);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              const IlmihalTurkceNotu(),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.hacChecklistProgress(yapilan, toplam),
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: toplam == 0 ? 0 : yapilan / toplam),
                        duration: const Duration(milliseconds: 400),
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 9,
                          backgroundColor: Colors.white24,
                          color: AppColors.goldLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (final g in kHacHazirlik) ...[
                InfoSectionLabel(g.baslik, icon: _ikon(g.ikon)),
                for (final m in g.maddeler)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: CheckboxListTile(
                        value: s.contains(m.id),
                        onChanged: (_) => _depo.degistir(m.id),
                        activeColor: AppColors.primary,
                        controlAffinity: ListTileControlAffinity.leading,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.divider),
                        ),
                        title: Text(
                          m.metin,
                          style: TextStyle(
                            fontSize: 15.5,
                            color: s.contains(m.id) ? AppColors.textMuted : AppColors.text,
                            decoration: s.contains(m.id) ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
