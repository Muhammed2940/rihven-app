import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../providers/personal_plan_provider.dart';

/// Full Umre Paketi talebinden sonra, yönetici onaylayıp tarihleri belirleyene kadar
/// "Kutsal Yolculuk Vakti" bölümünde gösterilen kart. İletişim: Teknik Destek ekranı.
/// "Vazgeç": onay beklerken talep geri çekilir (onaylanınca kural reddeder).
class OnayBekliyorCard extends StatefulWidget {
  const OnayBekliyorCard({super.key});

  @override
  State<OnayBekliyorCard> createState() => _OnayBekliyorCardState();
}

class _OnayBekliyorCardState extends State<OnayBekliyorCard> {
  bool _busy = false;

  Future<void> _vazgec() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.paketlerCancelFullTitle),
        content: Text(l.paketlerCancelFullBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.paketlerCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.paketlerGiveUp),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await personalPlan.cancelFullRequest();
      GlobalSnackbar.showInfo(l.paketlerFullRequestCancelled);
    } catch (e) {
      debugPrint('Full talebi geri çekilemedi: $e');
      GlobalSnackbar.showError(l.sepetErrGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const InfoIconBadge(Icons.hourglass_top_rounded),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.paketlerPendingTitle,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l.paketlerPendingBody,
                      style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pushNamed('/technical-support'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 46)),
            icon: const Icon(Icons.support_agent_rounded),
            label: Text(l.paketlerContactUs),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: _busy ? null : _vazgec,
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            icon: _busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.close_rounded),
            label: Text(l.paketlerGiveUp),
          ),
        ],
      ),
    );
  }
}
