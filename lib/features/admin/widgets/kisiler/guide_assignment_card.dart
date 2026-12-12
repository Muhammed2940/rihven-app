import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/providers/locale_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/models/user_model.dart';
import '../../../rehber/rehber_strings.dart';
import '../../providers/admin_provider.dart';

/// Hacıya kişi bazlı rehber ataması (`users.rehber_uid` + RTDB `guide_assignments`).
/// Seçenekler: hacının acentesindeki `rehber` tipindeki kişiler.
class GuideAssignmentCard extends StatefulWidget {
  final UserModel user;
  const GuideAssignmentCard({super.key, required this.user});

  @override
  State<GuideAssignmentCard> createState() => _GuideAssignmentCardState();
}

class _GuideAssignmentCardState extends State<GuideAssignmentCard> {
  late String? _rehberUid = widget.user.rehberUid;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminProvider>();
    final l = context.l10n;
    final guides = p.rehberUsers.where((r) => r.agencyId == widget.user.agencyId).toList();
    final value = guides.any((g) => g.id == _rehberUid) ? _rehberUid : null;
    final saving = p.isUserSaving(widget.user.id);
    final changed = (value ?? '') != (widget.user.rehberUid ?? '');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            RehberStrings.assignTitle,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.primaryDark),
          ),
          const SizedBox(height: 4),
          const Text(RehberStrings.assignHint, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            key: ValueKey('guide-${widget.user.id}-$value'),
            initialValue: value,
            isExpanded: true,
            decoration: const InputDecoration(labelText: RehberStrings.assignTitle, prefixIcon: Icon(Icons.badge)),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text(RehberStrings.assignNone)),
              for (final g in guides) DropdownMenuItem<String?>(value: g.id, child: Text(g.userName)),
            ],
            onChanged: (v) => setState(() => _rehberUid = v),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ElevatedButton.icon(
              onPressed: saving || !changed ? null : () => p.setUserGuide(widget.user, value),
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save),
              label: Text(saving ? l.adminSaving : l.commonSave),
            ),
          ),
        ],
      ),
    );
  }
}
