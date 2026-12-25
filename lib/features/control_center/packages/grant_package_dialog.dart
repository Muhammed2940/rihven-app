import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../auth/models/user_model.dart';
import '../../paketler/providers/personal_plan_provider.dart';
import '../../paketler/widgets/paket_sec_card.dart';
import '../shared/cc_widgets.dart';
import 'package_service.dart';

/// Süper admin: bireysel kullanıcıya ödemesiz paket atar (Kullanıcılar › ayrıntı kartı).
/// Başarılıysa true döner.
Future<bool> showGrantPackageDialog(
  BuildContext context, {
  required UserModel actor,
  required String uid,
  required String name,
}) async {
  final l = context.l10n;
  final res = await showDialog<(PaketId, int)>(context: context, builder: (_) => _GrantDialog(name: name));
  if (res == null) return false;
  try {
    await PackageService.instance.grant(actor: actor, uid: uid, name: name, paket: res.$1, days: res.$2);
    GlobalSnackbar.showSuccess(l.ccPkgGrantOk);
    return true;
  } catch (e) {
    debugPrint('showGrantPackageDialog: $e');
    GlobalSnackbar.showError(l.ccPkgActionError);
    return false;
  }
}

class _GrantDialog extends StatefulWidget {
  final String name;
  const _GrantDialog({required this.name});

  @override
  State<_GrantDialog> createState() => _GrantDialogState();
}

class _GrantDialogState extends State<_GrantDialog> {
  static const _durations = [7, 30, 90, 365];
  PaketId _paket = PaketId.aile;
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      icon: const Icon(Icons.workspace_premium_rounded, color: CcColors.gold, size: 36),
      title: Text(l.ccPkgGrantTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.ccPkgGrantBody(widget.name)),
            const SizedBox(height: 16),
            Text(l.ccPkgGrantPackage, style: const TextStyle(fontWeight: FontWeight.w700, color: CcColors.ink)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in const [PaketId.umre, PaketId.aile, PaketId.full])
                  ChoiceChip(
                    label: Text(PaketSecCard.paketName(context, p)),
                    selected: _paket == p,
                    onSelected: (_) => setState(() => _paket = p),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(l.ccPkgGrantDuration, style: const TextStyle(fontWeight: FontWeight.w700, color: CcColors.ink)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final d in _durations)
                  ChoiceChip(
                    label: Text(l.ccPkgGrantDays(d)),
                    selected: _days == d,
                    onSelected: (_) => setState(() => _days = d),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.commonCancel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: CcColors.mid),
          onPressed: () => Navigator.pop(context, (_paket, _days)),
          child: Text(l.ccPkgGrant),
        ),
      ],
    );
  }
}
