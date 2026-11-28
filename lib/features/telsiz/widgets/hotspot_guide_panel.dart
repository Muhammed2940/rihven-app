import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/user_model.dart';
import '../local/hotspot_service.dart';
import '../local/local_telsiz_controller.dart';
import 'telsiz_widgets.dart';

/// Rehber: Hotspot modu (internetsiz). Hotspot + yerel yayın, QR, bağlananlar, söz istekleri.
/// Android: tek dokunuş (uygulama hotspot'u açar). iPhone: rehber Kişisel Erişim
/// Noktası'nı Ayarlar'dan açar; ağ bilgisini yalnız ilk seferde girer (saklanır).
class HotspotGuidePanel extends StatefulWidget {
  final UserModel user;
  const HotspotGuidePanel({super.key, required this.user});

  @override
  State<HotspotGuidePanel> createState() => _HotspotGuidePanelState();
}

class _HotspotGuidePanelState extends State<HotspotGuidePanel> {
  final _c = LocalTelsizController.instance;
  final _ssid = TextEditingController();
  final _pass = TextEditingController();
  bool _hasSaved = false;
  bool _editManual = false;

  @override
  void initState() {
    super.initState();
    if (!_c.canOpenHotspot) {
      _c.savedManualHotspot().then((h) {
        if (h == null || !mounted) return;
        setState(() {
          _ssid.text = h.ssid;
          _pass.text = h.password;
          _hasSaved = true;
        });
      });
    }
  }

  @override
  void dispose() {
    _ssid.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    HotspotInfo? manual;
    if (!_c.canOpenHotspot) {
      final s = _ssid.text.trim();
      if (s.isEmpty) {
        setState(() => _editManual = true);
        return;
      }
      manual = HotspotInfo(s, _pass.text);
    }
    final ok = await _c.startGuide(user: widget.user, manual: manual);
    if (ok && mounted && manual != null) {
      setState(() {
        _hasSaved = true;
        _editManual = false;
      });
    }
  }

  Future<void> _stop() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(ctx.l10n.telsizEndBroadcastTitle),
        content: Text(ctx.l10n.telsizEndBroadcastConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.telsizEnd, style: const TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok == true) await _c.stopGuide();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final l = context.l10n;
        final live = _c.isGuide && _c.isLive;
        final busy = _c.isGuide && _c.isBusy;
        final info = _c.hotspot;
        final err = _c.phase == LocalPhase.error && !_c.isGuest ? _c.errorMessage : null;
        final showForm = !_c.canOpenHotspot && !live && (!_hasSaved || _editManual);
        return Column(
          children: [
            if (err != null) ...[
              _Banner(
                text: err,
                onClose: _c.clearEnded,
                action: _c.permissionPermanentlyDenied
                    ? TextButton(onPressed: openAppSettings, child: Text(l.telsizOpenSettings))
                    : null,
              ),
              const SizedBox(height: 16),
            ],
            if (showForm) ...[
              _ManualHotspotForm(ssid: _ssid, pass: _pass, enabled: !busy),
              const SizedBox(height: 20),
            ] else if (!_c.canOpenHotspot && !live) ...[
              // iPhone, bilgi kayıtlı: yalnız hatırlatma + düzenle.
              TelsizCard(
                child: Row(
                  children: [
                    const Icon(Icons.wifi_tethering_rounded, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(l.telsizHotspotManualReminder(_ssid.text),
                          style: const TextStyle(color: AppColors.text, height: 1.4)),
                    ),
                    TextButton(onPressed: () => setState(() => _editManual = true), child: Text(l.commonEdit)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            Center(
              child: TelsizBigButton(
                active: live,
                busy: busy,
                icon: live ? Icons.stop_rounded : Icons.wifi_tethering_rounded,
                label: busy
                    ? l.telsizConnecting
                    : live
                    ? l.telsizEndBroadcast
                    : (_c.canOpenHotspot ? l.telsizHotspotStart : l.telsizStartBroadcast),
                onTap: busy ? null : (live ? _stop : _start),
              ),
            ),
            const SizedBox(height: 16),
            if (live) ...[
              Center(
                child: TelsizStatusChip(
                  text: _c.guestTalking
                      ? l.telsizIsTalking(_c.speakerName)
                      : (_c.micEnabled ? l.telsizOnAir : l.telsizOnAirMuted),
                  color: _c.guestTalking ? AppColors.accent : AppColors.error,
                  pulsing: true,
                ),
              ),
              const SizedBox(height: 20),
              if (info != null) _QrCard(info: info),
              if (_c.localAddresses.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l.telsizLocalAddress(_c.localAddresses.join(', ')),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
              const SizedBox(height: 16),
              _LiveStats(c: _c),
              const SizedBox(height: 16),
              _LocalRequestsCard(c: _c),
              const SizedBox(height: 16),
              _PeersCard(c: _c),
            ] else
              TelsizHint(
                icon: Icons.wifi_off_rounded,
                text: _c.canOpenHotspot ? l.telsizHotspotHint : l.telsizHotspotManualHint,
              ),
          ],
        );
      },
    );
  }
}

/// iPhone rehber: Ayarlar'dan açtığı Kişisel Erişim Noktası'nın bilgisi (bir kez).
class _ManualHotspotForm extends StatelessWidget {
  final TextEditingController ssid;
  final TextEditingController pass;
  final bool enabled;
  const _ManualHotspotForm({required this.ssid, required this.pass, required this.enabled});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    InputDecoration deco(String label, IconData icon) => InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.primary),
          filled: true,
          fillColor: AppColors.primaryLight.withValues(alpha: 0.5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        );
    return TelsizCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.telsizHotspotManualTitle, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text)),
          const SizedBox(height: 6),
          Text(l.telsizHotspotManualBody, style: const TextStyle(color: AppColors.textMuted, height: 1.4)),
          const SizedBox(height: 14),
          TextField(controller: ssid, enabled: enabled, decoration: deco(l.telsizHotspotNetwork, Icons.wifi_rounded)),
          const SizedBox(height: 10),
          TextField(controller: pass, enabled: enabled, decoration: deco(l.telsizHotspotPassword, Icons.key_rounded)),
        ],
      ),
    );
  }
}

class _LiveStats extends StatelessWidget {
  final LocalTelsizController c;
  const _LiveStats({required this.c});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return TelsizCard(
      child: Column(
        children: [
          TelsizStat(icon: Icons.headphones_rounded, label: l.telsizListeners, value: '${c.listenerCount}'),
          const SizedBox(height: 18),
          ValueListenableBuilder<double>(
            valueListenable: c.levelNotifier,
            builder: (context, level, _) => TelsizLevelMeter(level: level, label: l.telsizMicLevel),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: c.toggleMute,
              icon: Icon(c.micEnabled ? Icons.mic_off_rounded : Icons.mic_rounded),
              label: Text(c.micEnabled ? l.telsizMute : l.telsizUnmute),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.micEnabled ? AppColors.error : AppColors.primary,
                side: BorderSide(color: (c.micEnabled ? AppColors.error : AppColors.primary).withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalRequestsCard extends StatelessWidget {
  final LocalTelsizController c;
  const _LocalRequestsCard({required this.c});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final list = c.requests;
    return TelsizCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.front_hand_rounded, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(l.telsizTalkRequests, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text)),
            ],
          ),
          if (c.speakerUid.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    c.guestTalking ? Icons.mic_rounded : Icons.mic_off_rounded,
                    color: c.guestTalking ? AppColors.error : AppColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${l.telsizSpeakerLabel}: ${c.speakerName}',
                          style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text),
                        ),
                        Text(
                          c.guestTalking ? l.telsizSpeakerTalking : l.telsizSpeakerSilent,
                          style: TextStyle(fontSize: 12, color: c.guestTalking ? AppColors.error : AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: c.revoke,
                    child: Text(l.telsizRevoke, style: const TextStyle(color: AppColors.error)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l.telsizNoTalkRequests, style: const TextStyle(color: AppColors.textMuted)),
            )
          else
            for (final r in list)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.primaryLight,
                      child: Icon(Icons.person_rounded, color: AppColors.primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        r.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text),
                      ),
                    ),
                    IconButton(
                      tooltip: l.telsizReject,
                      onPressed: () => c.reject(r.uid),
                      icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                    ),
                    FilledButton(
                      onPressed: () => c.grant(r.uid),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(l.telsizGrant),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _QrCard extends StatelessWidget {
  final HotspotInfo info;
  const _QrCard({required this.info});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return TelsizCard(
      child: Column(
        children: [
          Text(
            l.telsizHotspotScanTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
          ),
          const SizedBox(height: 4),
          Text(
            l.telsizHotspotScanBody,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, height: 1.4),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: QrImageView(data: info.qrData, size: 220, backgroundColor: Colors.white),
          ),
          const SizedBox(height: 16),
          _CopyRow(label: l.telsizHotspotNetwork, value: info.ssid),
          const SizedBox(height: 8),
          _CopyRow(label: l.telsizHotspotPassword, value: info.password),
        ],
      ),
    );
  }
}

class _PeersCard extends StatelessWidget {
  final LocalTelsizController c;
  const _PeersCard({required this.c});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final peers = c.peers;
    return TelsizCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                '${l.telsizLocalPeers} (${peers.length})',
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (peers.isEmpty)
            Text(l.telsizLocalNoPeers, style: const TextStyle(color: AppColors.textMuted))
          else
            for (final p in peers)
              Row(
                children: [
                  Icon(
                    p.uid == c.speakerUid ? Icons.mic_rounded : Icons.headphones_rounded,
                    size: 18,
                    color: p.uid == c.speakerUid ? AppColors.accent : AppColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p.name, overflow: TextOverflow.ellipsis)),
                  TextButton(
                    onPressed: () => c.kick(p.uid),
                    child: Text(l.telsizKick, style: const TextStyle(color: AppColors.error)),
                  ),
                ],
              ),
        ],
      ),
    );
  }
}

class _CopyRow extends StatelessWidget {
  final String label;
  final String value;
  const _CopyRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(color: AppColors.textMuted)),
          Expanded(
            child: SelectableText(value, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () => Clipboard.setData(ClipboardData(text: value)),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String text;
  final VoidCallback onClose;
  final Widget? action;
  const _Banner({required this.text, required this.onClose, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.error),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text))),
          ?action,
          IconButton(onPressed: onClose, icon: const Icon(Icons.close, size: 20)),
        ],
      ),
    );
  }
}
