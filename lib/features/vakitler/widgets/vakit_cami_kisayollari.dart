import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../ayet_duvar/data/vakit_ayetleri.dart';
import '../../ayet_duvar/models/vakit_ayeti.dart';
import '../../ayet_duvar/services/ayet_duvar_service.dart';

/// Ana sayfadaki kısayollar: "Namaz Vakitleri" ve "En Yakın Cami". [VakitAyetiAfisi] Keşfet sekmesinde.
class VakitCamiKisayollari extends StatelessWidget {
  const VakitCamiKisayollari({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _Kisayol(
                icon: Icons.schedule_rounded,
                title: l.vakitTitle,
                subtitle: l.vakitShortcutSub,
                color: AppColors.emerald600,
                onTap: () => Navigator.of(context).pushNamed('/namaz-vakitleri'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Kisayol(
                icon: FlutterIslamicIcons.solidMosque,
                title: l.camiNearestTitle,
                subtitle: l.camiShortcutSub,
                color: AppColors.emerald800,
                onTap: () => Navigator.of(context).pushNamed('/yakin-camiler'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Kisayol(
          icon: Icons.campaign_rounded,
          title: l.ezanAlarmTitle,
          subtitle: l.ezanAlarmCardSub,
          color: AppColors.goldDark,
          onTap: () => Navigator.of(context).pushNamed('/ezan-alarmi'),
        ),
      ],
    );
  }
}

class _Kisayol extends StatelessWidget {
  const _Kisayol({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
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
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withValues(alpha: 0.18)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.75)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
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

/// Vakit Ayetleri afişi: gece göğü, hilal, sıradaki vaktin ayetinden kısa bir önizleme ve açık/kapalı rozeti.
class VakitAyetiAfisi extends StatelessWidget {
  const VakitAyetiAfisi({super.key});

  @override
  Widget build(BuildContext context) {
    // Duvar kâğıdı değiştirilemeyen platformda (iOS) giriş gösterilmez.
    if (!AyetDuvarService.destekli) return const SizedBox.shrink();
    final l = context.l10n;
    final dil = Localizations.localeOf(context).languageCode;
    final svc = AyetDuvarService.instance;
    return ValueListenableBuilder<AyetDuvarAyar>(
      valueListenable: svc.ayar,
      builder: (context, ayar, _) => ValueListenableBuilder<List<DuvarSlotu>>(
        valueListenable: svc.plan,
        builder: (context, plan, _) {
          final simdi = DateTime.now();
          final slot = plan.where((x) => x.zaman.isAfter(simdi)).firstOrNull ?? plan.lastOrNull;
          // Plan yoksa (kapalı ya da konum yok) günün ayetinden biri.
          final ayet =
              slot?.ayet ?? kVakitAyetleri[AyetVakti.yatsi]![simdi.day % kVakitAyetleri[AyetVakti.yatsi]!.length];
          final meal = ayet.meal(dil) ?? ayet.ar;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => Navigator.of(context).pushNamed('/vakit-ayetleri'),
              child: Ink(
                padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0B1B2E), Color(0xFF16324A), Color(0xFF235347)],
                  ),
                  boxShadow: const [BoxShadow(color: Color(0x2216324A), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.auto_awesome_rounded, size: 16, color: AppColors.goldLight),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  l.ayetDuvarTitle,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: ayar.acik ? AppColors.goldLight : Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  ayar.acik ? l.ayetDuvarBadgeOn : l.ayetDuvarBadgeOff,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: ayar.acik ? const Color(0xFF0B1B2E) : Colors.white70,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '“${meal.replaceAll(RegExp(r'^[“"]+|[”"]+$'), '')}”',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 13.5,
                              height: 1.45,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ayet.kaynak(dil),
                            style: const TextStyle(
                              color: AppColors.goldLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    // Küçük telefon silüeti: duvar kâğıdı fikrini anlatır.
                    Container(
                      width: 52,
                      height: 86,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.7), width: 1.5),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF0E1A38), Color(0xFF2B1F4A), Color(0xFFB8485A)],
                        ),
                      ),
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          const Text(
                            '12:30',
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            height: 18,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.6), width: 0.6),
                            ),
                          ),
                          const Spacer(),
                          const Icon(FlutterIslamicIcons.solidMosque, size: 20, color: Color(0xFF101418)),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
