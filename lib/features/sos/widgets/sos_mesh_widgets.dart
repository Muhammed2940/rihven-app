import 'package:flutter/material.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/sos_launch.dart';
import '../data/sos_personal_contacts.dart';
import '../mesh/sos_mesh.dart';
import '../screens/mesh_sos_detail_screen.dart';
import '../sos_strings.dart';

/// Yardım çağrısının beş aşaması: gönderildi → aracıya → sunucuya → alıcıya → görüldü.
/// Ulaşılmayan aşama soluk gösterilir (ulaştı sanılmasın).
class SosStageLadder extends StatelessWidget {
  const SosStageLadder({super.key, required this.reached, this.by = const {}});

  final Map<SosStage, DateTime> reached;
  final Map<SosStage, String> by;

  @override
  Widget build(BuildContext context) {
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const InfoSectionLabel(SosStrings.stagesTitle, icon: Icons.route_rounded),
          const SizedBox(height: 8),
          for (final s in SosStage.values) _row(s),
        ],
      ),
    );
  }

  Widget _row(SosStage s) {
    final at = reached[s];
    final ok = at != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              color: ok ? AppColors.success : AppColors.textMuted.withValues(alpha: 0.6), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${SosStrings.stage(s)}${ok ? SosStrings.stageBy(by[s] ?? '') : ''}',
              style: TextStyle(
                color: ok ? AppColors.text : AppColors.textMuted,
                fontWeight: ok ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          if (ok) Text(formatLastSeen(at), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

/// Suudi Arabistan acil numaraları (uygulama içinde sabit; internetsiz de görünür).
/// Arama onay sonrası açılır (yanlışlıkla aramayı önler).
class SosEmergencyNumbers extends StatelessWidget {
  const SosEmergencyNumbers({super.key});

  Future<void> _call(BuildContext context, String number, String label) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(SosStrings.callConfirmTitle),
        content: Text(SosStrings.callConfirmBody(number, label)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(SosStrings.countdownCancel)),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.phone_rounded),
            label: const Text(SosStrings.callNow),
          ),
        ],
      ),
    );
    if (ok == true) await SosLaunch.call(number);
  }

  @override
  Widget build(BuildContext context) {
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const InfoSectionLabel(SosStrings.emergencyTitle, icon: Icons.local_hospital_rounded),
          const SizedBox(height: 4),
          for (final (n, label) in SosStrings.emergencyNumbers)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(
                backgroundColor: AppColors.bordoSoft,
                child: Text(n, style: const TextStyle(color: AppColors.bordo, fontWeight: FontWeight.w800, fontSize: 13)),
              ),
              title: Text(label),
              trailing: const Icon(Icons.phone_rounded, color: AppColors.bordo),
              onTap: () => _call(context, n, label),
            ),
          const InfoNote(SosStrings.emergencyNote),
        ],
      ),
    );
  }
}

/// Acil durum kişilerini düzenleme (yalnız telefonda saklanır).
Future<List<SosPersonalContact>?> showPersonalContactsSheet(BuildContext context, List<SosPersonalContact> current) {
  return showModalBottomSheet<List<SosPersonalContact>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PersonalContactsSheet(initial: current),
  );
}

class _PersonalContactsSheet extends StatefulWidget {
  const _PersonalContactsSheet({required this.initial});
  final List<SosPersonalContact> initial;

  @override
  State<_PersonalContactsSheet> createState() => _PersonalContactsSheetState();
}

class _PersonalContactsSheetState extends State<_PersonalContactsSheet> {
  late final List<SosPersonalContact> _list = [...widget.initial];
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _add() {
    final phone = _phone.text.trim();
    if (phone.replaceAll(RegExp(r'[^0-9]'), '').length < 6) return;
    setState(() {
      _list.add(SosPersonalContact(_name.text.trim(), phone));
      _name.clear();
      _phone.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final full = _list.length >= SosPersonalContacts.maxContacts;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(SosStrings.myContactsTitle, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(SosStrings.myContactsSub, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const SizedBox(height: 8),
          if (_list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(SosStrings.myContactsEmpty, style: TextStyle(color: AppColors.textMuted)),
            ),
          for (var i = 0; i < _list.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const InfoIconBadge(Icons.person_rounded, size: 36),
              title: Text(_list[i].name.isEmpty ? _list[i].phone : _list[i].name),
              subtitle: _list[i].name.isEmpty ? null : Text(_list[i].phone),
              trailing: IconButton(
                tooltip: SosStrings.contactDelete,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => setState(() => _list.removeAt(i)),
              ),
            ),
          if (!full) ...[
            const SizedBox(height: 8),
            TextField(controller: _name, decoration: const InputDecoration(labelText: SosStrings.contactName)),
            const SizedBox(height: 8),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: SosStrings.contactPhone),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text(SosStrings.addContact)),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context, _list),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text(SosStrings.contactSave),
          ),
        ],
      ),
    );
  }
}

/// İnternetsiz ağdan (ya da kutudan) gelen yardım çağrıları. Yoksa yer kaplamaz.
class MeshSosAlertsCard extends StatelessWidget {
  const MeshSosAlertsCard({super.key, required this.mesh});

  final SosMesh mesh;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: mesh,
      builder: (context, _) {
        final list = mesh.activeAlerts
            // Personel: sunucuya taşınmış çağrı zaten sos_alerts kartında (iki kez görünmesin).
            .where((a) => a.friendId != null || (mesh.isStaff && !a.relayedToServer))
            .toList();
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.bordoSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.bordo, width: 1.5),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.sos_rounded, color: AppColors.bordo, size: 26),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(SosStrings.incomingCardTitle,
                          style: TextStyle(color: AppColors.bordo, fontWeight: FontWeight.w900, letterSpacing: .3)),
                    ),
                  ],
                ),
                for (final a in list) _tile(context, a),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tile(BuildContext context, MeshSosAlert a) {
    final p = a.plain;
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MeshSosDetailScreen(alertId: a.id))),
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            const InfoIconBadge(Icons.person_pin_circle_rounded, color: AppColors.bordo, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.text)),
                  Text(
                    '${SosStrings.kind(p.kind)} · ${formatLastSeen(a.updatedAt)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            if (a.seenByMe) const InfoChip(SosStrings.acked, icon: Icons.check_rounded),
            const Icon(Icons.chevron_right_rounded, color: AppColors.bordo),
          ],
        ),
      ),
    );
  }
}
