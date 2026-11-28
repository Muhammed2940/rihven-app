import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../auth/models/user_model.dart';
import '../../shops/screens/qr_scanner_screen.dart';
import '../local/hotspot_service.dart';
import '../local/local_telsiz_controller.dart';
import 'telsiz_widgets.dart';

/// Misafir: Hotspot (internetsiz) yayını.
/// - QR Okut: uygulama Wi-Fi'a bağlanır (Android 10+, sistem bir kez sorar) ve dinler.
/// - Telefon rehberin Wi-Fi'ına başka yoldan bağlandıysa ekran açıkken rehber
///   kendiliğinden bulunur ve dinleme başlar.
class HotspotGuestCard extends StatefulWidget {
  final UserModel user;
  const HotspotGuestCard({super.key, required this.user});

  @override
  State<HotspotGuestCard> createState() => _HotspotGuestCardState();
}

class _HotspotGuestCardState extends State<HotspotGuestCard> {
  final c = LocalTelsizController.instance;
  Timer? _auto;

  UserModel get user => widget.user;

  @override
  void initState() {
    super.initState();
    c.autoJoinEnabled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => c.autoDetect(user));
    _auto = Timer.periodic(const Duration(seconds: 8), (_) => c.autoDetect(user));
  }

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  Future<void> _scan() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => QrScannerScreen(hint: context.l10n.telsizLocalScanHint)),
    );
    if (raw == null || !mounted) return;
    final info = HotspotInfo.tryParse(raw);
    if (info == null) {
      GlobalSnackbar.showError(context.l10n.telsizLocalBadQr);
      return;
    }
    if (await HotspotService.instance.canJoinWifi) {
      await c.joinFromQr(user: user, info: info);
    } else {
      // Uygulama içinden bağlanılamıyor (iPhone / eski Android): bilgiyi göster.
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(ctx.l10n.telsizLocalJoinManualTitle),
          content: Text(ctx.l10n.telsizLocalJoinManualBody(info.ssid, info.password)),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.l10n.commonOk))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final l = context.l10n;
        final mine = c.isGuest;
        final live = mine && c.isLive;
        final busy = mine && c.isBusy;
        String? banner;
        if (mine && c.phase == LocalPhase.error) banner = c.errorMessage;
        if (mine && c.phase == LocalPhase.ended) {
          banner = switch (c.endReason) {
            'kick' => l.telsizLocalKicked,
            'end' => l.telsizEnded,
            _ => l.telsizLocalLost,
          };
        }
        return TelsizCard(
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
                    child: const Icon(Icons.wifi_tethering_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          live ? c.guideName : l.telsizLocalGuestTitle,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l.telsizModeHotspot,
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  if (live) TelsizStatusChip(text: l.telsizLiveBadge, color: AppColors.error, pulsing: true, dense: true),
                ],
              ),
              if (banner != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(banner, style: const TextStyle(color: AppColors.text))),
                    IconButton(onPressed: c.clearEnded, icon: const Icon(Icons.close, size: 18)),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              if (!live) ...[
                Text(
                  l.telsizLocalGuestHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted, height: 1.4),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: busy || c.role != LocalRole.none ? null : _scan,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: Text(l.telsizLocalScanQr),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: busy || (c.role != LocalRole.none && !mine) ? null : () => c.startGuest(user: user),
                    icon: busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_find_rounded),
                    label: Text(busy ? l.telsizLocalSearching : l.telsizLocalListen),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ] else ...[
                ValueListenableBuilder<double>(
                  valueListenable: c.levelNotifier,
                  builder: (context, level, _) =>
                      TelsizLevelMeter(level: level, label: c.talking ? l.telsizMicLevel : l.telsizGuideVoice),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.volume_down_rounded, color: AppColors.textMuted),
                    Expanded(
                      child: Slider(
                        value: c.volume,
                        min: 0,
                        max: 2,
                        divisions: 20,
                        activeColor: AppColors.primary,
                        label: NumberFormat.percentPattern().format(c.volume),
                        onChanged: c.setVolume,
                      ),
                    ),
                    const Icon(Icons.volume_up_rounded, color: AppColors.textMuted),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.divider),
                const SizedBox(height: 16),
                if (c.guestTalking) ...[
                  TelsizStatusChip(text: l.telsizIsTalking(c.speakerName), color: AppColors.accent, pulsing: true),
                  const SizedBox(height: 14),
                ],
                if (c.canTalk) ...[
                  TelsizTalkButton(
                    talking: c.talking,
                    label: c.talking ? l.telsizTalkingNow : l.telsizHoldToTalk,
                    onStart: c.startTalking,
                    onStop: c.stopTalking,
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: c.talking ? null : c.releaseTalk,
                    icon: const Icon(Icons.pan_tool_alt_outlined, size: 18),
                    label: Text(l.telsizReleaseTalk),
                    style: TextButton.styleFrom(foregroundColor: AppColors.textMuted),
                  ),
                ] else if (c.talkRequested) ...[
                  TelsizStatusChip(text: l.telsizWaitingApproval, color: AppColors.warning, pulsing: true),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: c.cancelTalkRequest,
                      icon: const Icon(Icons.close_rounded),
                      label: Text(l.telsizCancelRequest),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textMuted,
                        side: const BorderSide(color: AppColors.divider),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ] else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: c.requestTalk,
                      icon: const Icon(Icons.front_hand_rounded),
                      label: Text(l.telsizRequestTalk),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: c.talking ? null : c.stopGuest,
                  icon: const Icon(Icons.stop_rounded),
                  label: Text(l.telsizStop),
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
