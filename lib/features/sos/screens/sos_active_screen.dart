import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/sos_launch.dart';
import '../mesh/sos_mesh.dart';
import '../mesh/sos_protocol.dart';
import '../models/sos_alert.dart';
import '../providers/sos_controller.dart';
import '../sos_strings.dart';
import '../widgets/sos_mesh_widgets.dart';

/// Misafirin SOS ekranı. [sendOnOpen] true ise açılır açılmaz gönderir (geri sayımdan sonra).
/// Durumlar: gönderiliyor → yardım çağrıldı (rehber gördü mü) / kuyrukta / gönderilemedi (yedek).
class SosActiveScreen extends StatefulWidget {
  final bool sendOnOpen;
  const SosActiveScreen({super.key, this.sendOnOpen = false});

  @override
  State<SosActiveScreen> createState() => _SosActiveScreenState();
}

class _SosActiveScreenState extends State<SosActiveScreen> {
  final SosController _c = SosController.instance;
  SosSendResult? _result;

  @override
  void initState() {
    super.initState();
    if (widget.sendOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final r = await _c.send(context.read<AppStateProvider>());
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        setState(() => _result = r);
      });
    }
  }

  Future<void> _close({required bool found}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(SosStrings.foundConfirmTitle),
        content: const Text(SosStrings.foundConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(SosStrings.countdownCancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(found ? SosStrings.found : SosStrings.close)),
        ],
      ),
    );
    if (ok != true) return;
    await _c.closeSelf(found: found);
    if (mounted) Navigator.of(context).maybePop();
  }

  String _smsText() {
    final name = context.read<AppStateProvider>().currentUser?.userName ?? '';
    final p = _c.lastPosition;
    final url = p != null ? sosMapsUrl(p.latitude, p.longitude) : _c.alert?.mapsUrl;
    return SosStrings.smsBodyKind(name.isEmpty ? 'Misafir' : name, _c.kind, url);
  }

  Future<void> _smsPersonal() async {
    final list = _c.personal;
    if (list.isEmpty) {
      await _editPersonal();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(SosStrings.smsConfirmTitle),
        content: Text(SosStrings.smsConfirmBody(list.length)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(SosStrings.countdownCancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(SosStrings.smsOpen)),
        ],
      ),
    );
    if (ok == true) await SosLaunch.smsMany([for (final c in list) c.phone], _smsText());
  }

  Future<void> _editPersonal() async {
    final r = await showPersonalContactsSheet(context, _c.personal);
    if (r != null) await _c.setPersonal(r);
  }

  /// Sunucu belgesi ve ağ alındılarından birleşik aşama listesi.
  (Map<SosStage, DateTime>, Map<SosStage, String>) _stages() {
    final reached = <SosStage, DateTime>{};
    final by = <SosStage, String>{};
    final own = _c.mesh?.own;
    if (own != null && !own.cancelled) {
      reached.addAll(own.stages);
      for (final h in own.helpers.values) {
        if (h.$3 >= SosAckStage.delivered) by.putIfAbsent(SosStage.delivered, () => h.$1);
        if (h.$3 >= SosAckStage.seen) by.putIfAbsent(SosStage.seen, () => h.$1);
        if (h.$3 >= SosAckStage.server && h.$2 == SosAckRole.staff) by.putIfAbsent(SosStage.server, () => h.$1);
      }
    }
    final a = _c.alert;
    if (a != null && !a.pending) {
      final t = a.createdAt ?? DateTime.now();
      reached.putIfAbsent(SosStage.sent, () => t);
      reached.putIfAbsent(SosStage.server, () => t);
      if (a.isAcked) {
        final at = a.ackedAt ?? a.createdAt ?? DateTime.now();
        reached.putIfAbsent(SosStage.delivered, () => at);
        reached.putIfAbsent(SosStage.seen, () => at);
        by.putIfAbsent(SosStage.seen, () => a.ackedByName ?? '');
      }
    } else if (a != null) {
      reached.putIfAbsent(SosStage.sent, () => a.createdAt ?? DateTime.now());
    }
    return (reached, by);
  }

  List<Widget> _meshSection() {
    final f = _c.friends;
    final (reached, by) = _stages();
    final internet = (f?.online ?? false) || (_c.alert != null && !_c.alert!.pending);
    final ble = f?.ble?.status.value.peers ?? 0;
    final lan = f?.lan?.status.value.peers ?? 0;
    final noChannel = !internet && ble == 0 && lan == 0 && !reached.containsKey(SosStage.nearby) &&
        !reached.containsKey(SosStage.server);
    final noAudience = _c.meshOnly && (_c.mesh?.own?.noAudience ?? false);
    return [
      const SizedBox(height: 16),
      _KindChips(selected: _c.kind, onSelect: _c.setKind),
      const SizedBox(height: 12),
      SosStageLadder(reached: reached, by: by),
      Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(SosStrings.channels(internet, ble, lan),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ),
      if (noAudience)
        const InfoNote(SosStrings.noAudience, warning: true)
      else if (noChannel)
        const InfoNote(SosStrings.noChannel, warning: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_c, if (_c.friends != null) _c.friends!]),
      builder: (context, _) {
        final bireysel = context.select<AppStateProvider, bool>((a) => a.currentUser?.isBireysel ?? false);
        final sending = _c.sending || (widget.sendOnOpen && _result == null);
        final failed = !sending && (_result == SosSendResult.failed || (bireysel && !_c.isActive));
        final closed = !sending && !failed && !_c.isActive;
        return Scaffold(
          appBar: AppBar(title: const Text(SosStrings.buttonTooltip)),
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (sending)
                  _StatusHeader(
                    icon: Icons.sos_rounded,
                    color: AppColors.bordo,
                    title: SosStrings.countdownTitle,
                    body: SosStrings.sending,
                    busy: true,
                  )
                else if (failed)
                  _StatusHeader(
                    icon: Icons.wifi_off_rounded,
                    color: AppColors.error,
                    title: SosStrings.fallbackTitle,
                    body: bireysel ? SosStrings.fallbackBireysel : SosStrings.fallbackBody,
                  )
                else if (closed)
                  _StatusHeader(
                    icon: Icons.check_circle_rounded,
                    color: AppColors.success,
                    title: SosStrings.resolvedSelf,
                    body: _c.lastClosed?.resolution == 'resolved'
                        ? SosStrings.resolvedByStaff
                        : SosStrings.closedBody,
                  )
                else
                  _StatusHeader(
                    icon: Icons.sos_rounded,
                    color: AppColors.bordo,
                    title: SosStrings.activeTitle,
                    body: SosStrings.activeBody,
                    pulse: true,
                  ),
                if (!sending && _c.isActive) ...[
                  ..._meshSection(),
                  if (!_c.meshOnly) ...[
                    const SizedBox(height: 12),
                    _InfoBox(alert: _c.alert, queued: _result == SosSendResult.queued),
                  ],
                  const SizedBox(height: 8),
                  _LocationLine(c: _c),
                ],
                if (!sending && !closed) ...[
                  const SizedBox(height: 20),
                  ..._contactButtons(bireysel),
                ],
                if (!sending && _c.isActive) ...[
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => _close(found: true),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text(SosStrings.found),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      minimumSize: const Size.fromHeight(52),
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => _close(found: false),
                    style: TextButton.styleFrom(foregroundColor: AppColors.textMuted),
                    child: const Text(SosStrings.cancelSos),
                  ),
                ],
                if (!sending) ...[
                  const SizedBox(height: 16),
                  const SosEmergencyNumbers(),
                ],
                if (closed) ...[
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    child: const Text(SosStrings.close),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _contactButtons(bool bireysel) {
    final c = _c.contacts;
    Widget btn(IconData icon, String label, VoidCallback? onTap, {bool primary = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: primary
              ? FilledButton.icon(
                  onPressed: onTap,
                  icon: Icon(icon),
                  label: Text(label),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.bordo,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                )
              : OutlinedButton.icon(
                  onPressed: onTap,
                  icon: Icon(icon),
                  label: Text(label),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.bordo,
                    side: const BorderSide(color: AppColors.bordo),
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
        );
    return [
      if (c.hasGuide)
        btn(Icons.phone_rounded, '${SosStrings.callGuide}${c.guideName.isEmpty ? '' : ' (${c.guideName})'}',
            () => SosLaunch.call(c.guidePhone),
            primary: true),
      btn(Icons.sms_rounded, SosStrings.smsGuide, () => SosLaunch.sms(c.smsPhone, _smsText()), primary: !c.hasGuide),
      if (c.hasAgency)
        btn(Icons.business_rounded, '${SosStrings.callAgency}${c.agencyName.isEmpty ? '' : ' (${c.agencyName})'}',
            () => SosLaunch.call(c.agencyPhone)),
      if (!bireysel && !c.hasGuide && !c.hasAgency)
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text(SosStrings.noGuidePhone, style: TextStyle(color: AppColors.textMuted)),
        ),
      btn(Icons.family_restroom_rounded, SosStrings.smsContacts, _smsPersonal),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: _editPersonal,
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: Text('${SosStrings.myContactsTitle} (${_c.personal.length})'),
        ),
      ),
      btn(Icons.local_hospital_rounded, SosStrings.emergency, () => SosLaunch.call(SosStrings.emergencyNumber)),
    ];
  }
}

class _StatusHeader extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final bool busy;
  final bool pulse;
  const _StatusHeader({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.busy = false,
    this.pulse = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget circle = Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 24, spreadRadius: 4)],
      ),
      child: busy
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 4),
            )
          : Icon(icon, color: Colors.white, size: 60),
    );
    if (pulse) circle = _Pulse(color: color, child: circle);
    return Column(
      children: [
        const SizedBox(height: 8),
        circle,
        const SizedBox(height: 20),
        Text(title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 8),
        Text(body,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: AppColors.text, height: 1.4)),
      ],
    );
  }
}

class _Pulse extends StatefulWidget {
  final Color color;
  final Widget child;
  const _Pulse({required this.color, required this.child});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 168,
      height: 168,
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, child) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 112 + 56 * _a.value,
              height: 112 + 56 * _a.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.25 * (1 - _a.value)),
              ),
            ),
            child!,
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final SosAlert? alert;
  final bool queued;
  const _InfoBox({required this.alert, required this.queued});

  @override
  Widget build(BuildContext context) {
    final a = alert;
    final pending = queued || (a?.pending ?? false);
    final String text;
    final IconData icon;
    final Color bg, fg;
    if (pending) {
      text = SosStrings.activePending;
      icon = Icons.cloud_upload_outlined;
      bg = AppColors.goldSoft;
      fg = AppColors.goldDark;
    } else if (a != null && a.isAcked) {
      text = SosStrings.ackedBy(a.ackedByName ?? '');
      icon = Icons.verified_rounded;
      bg = AppColors.primaryLight;
      fg = AppColors.primaryDark;
    } else {
      text = SosStrings.notAckedYet;
      icon = Icons.hourglass_top_rounded;
      bg = AppColors.bordoSoft;
      fg = AppColors.bordo;
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, color: fg),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class _LocationLine extends StatelessWidget {
  final SosController c;
  const _LocationLine({required this.c});

  @override
  Widget build(BuildContext context) {
    final p = c.lastPosition;
    final when = formatLastSeen(c.lastPositionAt ?? c.alert?.locationAt);
    final acc = (p?.accuracy ?? c.alert?.accuracy)?.round();
    final text = p == null && !(c.alert?.hasLocation ?? false)
        ? SosStrings.noLocation
        : [
            c.locationStale ? SosStrings.lastKnown(when, acc) : SosStrings.lastLocation(when, acc),
            if (c.locationStale) SosStrings.gpsWaiting,
            SosStrings.locationAutoUpdate(c.updateInterval.inSeconds),
            SosStrings.battery(c.battery, charging: c.charging),
          ].join('\n');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.my_location_rounded, size: 18, color: AppColors.textMuted),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 13))),
      ],
    );
  }
}

class _KindChips extends StatelessWidget {
  const _KindChips({required this.selected, required this.onSelect});
  final SosKind selected;
  final ValueChanged<SosKind> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const InfoSectionLabel(SosStrings.kindTitle, icon: Icons.report_rounded),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in SosKind.values)
              ChoiceChip(
                label: Text(SosStrings.kind(k)),
                selected: k == selected,
                onSelected: (_) => onSelect(k),
                selectedColor: AppColors.bordo,
                labelStyle: TextStyle(color: k == selected ? Colors.white : AppColors.bordo, fontWeight: FontWeight.w600),
                side: const BorderSide(color: AppColors.bordo),
                showCheckmark: false,
              ),
          ],
        ),
      ],
    );
  }
}
