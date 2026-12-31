import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../hac/data/hac_takvimi.dart';
import '../../ibadet/screens/hicri_takvim_screen.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../konaklama/providers/konaklama_provider.dart';
import '../../paketler/providers/personal_plan_provider.dart';
import '../widgets/quick_action_card.dart';
import 'takvim_screen.dart';

/// Takvim sekmesi ve '/takvim': acenteli kullanıcıda acentenin program takvimi; bireysel
/// ve girişsiz kullanıcıda hicri takvim, hac tarihi ve (varsa) kendi yolculuk tarihleri.
class TakvimSekmesi extends StatelessWidget {
  const TakvimSekmesi({super.key, this.showBack = true});

  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final kisisel = context.select<AppStateProvider, bool>(
      (a) => a.currentUser == null || a.currentUser!.isBireysel,
    );
    if (!kisisel) return const TakvimScreen();

    final l = context.l10n;
    final dil = Localizations.localeOf(context).toLanguageTag();
    String gun(DateTime d) => DateFormat('d MMMM y, EEEE', dil).format(d);

    final uid = context.select<AppStateProvider, String?>((a) => a.currentUser?.id);
    final tarihler = <(IconData, String, DateTime)>[];
    if (uid != null) {
      final konaklama = context.watch<KonaklamaProvider>()..loadFor(uid);
      final plan = context.watch<PersonalPlanProvider>()..loadFor(uid);
      final b = konaklama.bilgi;
      void ekle(IconData ikon, String ad, DateTime? d) {
        if (d != null) tarihler.add((ikon, ad, d));
      }

      ekle(Icons.flight_takeoff_rounded, l.magazaTripDeparture, b.gidis);
      // Onaylı Full pakette otel tarihlerini yönetici girer.
      for (final (sehir, kendi, yonetici) in [
        (l.commonMecca, b.mekke, plan.mekke),
        (l.commonMedina, b.medine, plan.medine),
      ]) {
        ekle(Icons.login_rounded, l.magazaHotelCheckIn(sehir), plan.isApprovedFull ? yonetici.start : kendi.giris);
        ekle(Icons.logout_rounded, l.magazaHotelCheckOut(sehir), plan.isApprovedFull ? yonetici.end : kendi.cikis);
      }
      ekle(Icons.flight_land_rounded, l.magazaTripReturn, b.donus);
      tarihler.sort((a, b) => a.$3.compareTo(b.$3));
    }

    final hac = HacTakvimi.hesapla();
    final bugun = DateUtils.dateOnly(DateTime.now());

    return HicriTakvimScreen(
      baslik: l.homeProgramCalendar,
      showBack: showBack,
      ustBolum: [
        if (uid != null) ...[
          InfoSectionLabel(l.magazaMyTripDates, icon: Icons.luggage_rounded),
          if (tarihler.isEmpty)
            QuickActionCard(
              icon: Icons.edit_calendar_rounded,
              title: l.magazaAddTripDates,
              subtitle: l.konaklamaTitle,
              onTap: () => Navigator.of(context).pushNamed('/konaklama-bilgilerim'),
            ),
          for (final (ikon, ad, tarih) in tarihler)
            InfoCardBox(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                children: [
                  InfoIconBadge(ikon),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ad, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
                        Text(gun(tarih), style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  if (!tarih.isBefore(bugun))
                    Text(
                      DateUtils.isSameDay(tarih, bugun)
                          ? l.hicriTodayShort
                          : l.hicriDaysLeft(DateUtils.dateOnly(tarih).difference(bugun).inDays),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
        QuickActionCard(
          icon: FlutterIslamicIcons.solidHadji,
          title: l.hacTitle,
          subtitle: hac.arefeyeKalan > 0
              ? '${l.hacArafahDate(gun(hac.arefe))} · ${l.hicriDaysLeft(hac.arefeyeKalan)}'
              : l.hacArafahDate(gun(hac.arefe)),
          color: AppColors.emerald800,
          onTap: () => Navigator.of(context).pushNamed('/hac-rehberi'),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}
