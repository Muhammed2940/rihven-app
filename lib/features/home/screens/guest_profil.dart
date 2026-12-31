import 'package:flutter/material.dart';

import '../../../core/config/magaza_config.dart';
import '../../../common/widgets/yasal_metinler_tile.dart';
import '../../../common/widgets/language_picker.dart';
import '../../../common/widgets/login_required.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../widgets/doviz_bolumu.dart';

/// Girişsiz kullanımda Profil sekmesi: giriş düğmesi, kimin nasıl gireceği, dil, destek.
/// Görünüm bilgi ekranlarının kartlarıyla ([InfoCardBox], [InfoIconBadge]) aynı.
class GuestProfileScreen extends StatelessWidget {
  const GuestProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget row(IconData icon, String title, String body) => InfoCardBox(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoIconBadge(icon),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                const SizedBox(height: 4),
                Text(body, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l.homeProfileTitle),
        actions: const [Padding(padding: EdgeInsetsDirectional.only(end: 8), child: LanguageButton())],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
              child: const Icon(Icons.person_outline_rounded, size: 48, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l.guestProfileTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: AppColors.text),
          ),
          const SizedBox(height: 6),
          Text(
            kPaketSatisi ? l.guestProfileBody : l.guestProfileBodyNotr,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textMuted),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: () => LoginRequiredScreen.goToLogin(context),
              icon: const Icon(Icons.login_rounded),
              label: Text(l.guestLoginButton),
              style: ElevatedButton.styleFrom(
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
          ),
          const SizedBox(height: 20),
          row(Icons.groups_rounded, l.guestAgencyTitle, l.guestAgencyBody),
          const SizedBox(height: 12),
          row(Icons.person_rounded, l.guestIndividualTitle, kPaketSatisi ? l.guestIndividualBody : l.guestIndividualBodyNotr),
          const SizedBox(height: 12),
          InfoCardBox(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const InfoIconBadge(Icons.support_agent_rounded),
              title: Text(l.guestSupport, style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).pushNamed('/technical-support'),
            ),
          ),
          const SizedBox(height: 12),
          const YasalMetinlerTile(),
          const DovizBolumu(),
        ],
      ),
    );
  }
}
