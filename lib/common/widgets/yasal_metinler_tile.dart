import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/site_config.dart';
import '../../core/providers/locale_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/global_snackbar.dart';

/// Profil › "Gizlilik ve yasal metinler": sitedeki KVKK aydınlatma, gizlilik politikası, açık rıza ve
/// kullanım koşulları (Play kullanıcı verisi politikası: gizlilik politikası uygulama içinden de açılabilmeli).
class YasalMetinlerTile extends StatelessWidget {
  const YasalMetinlerTile({super.key});

  static Future<void> ac(BuildContext context, YasalBelge belge) async {
    final dil = context.read<LocaleProvider>().current.code;
    final hata = context.l10n.yasalOpenError;
    final ok = await launchUrl(Uri.parse(yasalUrl(belge, dil)), mode: LaunchMode.externalApplication)
        .catchError((Object _) => false);
    if (!ok) GlobalSnackbar.showError(hata);
  }

  static Future<void> sec(BuildContext context) {
    final l = context.l10n;
    final belgeler = [
      (YasalBelge.kvkk, l.yasalKvkk, Icons.verified_user_rounded),
      (YasalBelge.gizlilik, l.yasalGizlilik, Icons.privacy_tip_rounded),
      (YasalBelge.acikRiza, l.yasalAcikRiza, Icons.fact_check_rounded),
      (YasalBelge.kosullar, l.yasalKosullar, Icons.gavel_rounded),
    ];
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (belge, baslik, ikon) in belgeler)
              ListTile(
                leading: Icon(ikon, color: AppColors.primary),
                title: Text(baslik, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.open_in_new_rounded, color: AppColors.textMuted, size: 20),
                onTap: () {
                  Navigator.pop(ctx);
                  ac(context, belge);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onTap: () => sec(context),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.privacy_tip_rounded, color: AppColors.primary),
        ),
        title: Text(l.yasalTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(l.yasalSubtitle),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
      ),
    );
  }
}
