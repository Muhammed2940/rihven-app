import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../local/local_telsiz_controller.dart';
import 'telsiz_widgets.dart';

/// Rehber: Hotspot modu (internetsiz). Hotspot'u açar, ağ bilgisini QR ile gösterir.
class HotspotGuidePanel extends StatelessWidget {
  const HotspotGuidePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final c = LocalTelsizController.instance;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final l = context.l10n;
        if (!c.isSupported) {
          return TelsizCard(
            child: Column(
              children: [
                const Icon(Icons.wifi_tethering_off_rounded, size: 48, color: AppColors.textMuted),
                const SizedBox(height: 12),
                Text(l.telsizHotspotUnsupported, textAlign: TextAlign.center),
              ],
            ),
          );
        }
        final live = c.isLive;
        final info = c.hotspot;
        return Column(
          children: [
            if (c.phase == LocalPhase.error && c.errorMessage != null) ...[
              _Banner(
                text: c.errorMessage!,
                onClose: c.clearError,
                action: c.permissionPermanentlyDenied
                    ? TextButton(onPressed: openAppSettings, child: Text(l.telsizOpenSettings))
                    : null,
              ),
              const SizedBox(height: 16),
            ],
            Center(
              child: TelsizBigButton(
                active: live,
                busy: c.isBusy,
                icon: live ? Icons.stop_rounded : Icons.wifi_tethering_rounded,
                label: c.isBusy ? l.telsizConnecting : (live ? l.telsizHotspotStop : l.telsizHotspotStart),
                onTap: c.isBusy ? null : (live ? c.stopHotspot : c.startHotspot),
              ),
            ),
            const SizedBox(height: 16),
            if (live && info != null)
              TelsizCard(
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
              )
            else
              TelsizHint(icon: Icons.wifi_off_rounded, text: l.telsizHotspotHint),
          ],
        );
      },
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
            child: SelectableText(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text),
            ),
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
          Expanded(
            child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text)),
          ),
          ?action,
          IconButton(onPressed: onClose, icon: const Icon(Icons.close, size: 20)),
        ],
      ),
    );
  }
}
