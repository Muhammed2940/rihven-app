import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../models/arkadas_models.dart';
import '../providers/arkadas_takibi_provider.dart';
import '../transport/mesh_transport.dart';

String sourceLabel(FriendFix f) {
  final l = l10n;
  if (f.hops > 0) return l.arkadasSourceRelay(f.hops);
  return switch (f.source) {
    FixSource.internet => l.arkadasSourceInternet,
    FixSource.bluetooth => l.arkadasSourceBluetooth,
    FixSource.yerelAg => l.arkadasSourceLan,
  };
}

IconData sourceIcon(FriendFix f) {
  if (f.hops > 0) return Icons.share_rounded;
  return switch (f.source) {
    FixSource.internet => Icons.cloud_done_rounded,
    FixSource.bluetooth => Icons.bluetooth_rounded,
    FixSource.yerelAg => Icons.wifi_tethering_rounded,
  };
}

/// Tazelik rozeti: canlı (yeşil), son bilinen (altın), eski (gri), durdurdu (bordo).
class FreshnessChip extends StatelessWidget {
  const FreshnessChip({super.key, required this.friend});
  final Friend friend;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final fx = friend.lastFix;
    final (String text, Color bg, Color fg) = switch (friend.status) {
      FriendStatus.pending => (l.arkadasPending, AppColors.goldSoft, AppColors.goldDark),
      _ when fx == null => (l.arkadasNoLocation, AppColors.divider, AppColors.textMuted),
      _ when fx.paused => (l.arkadasPausedByThem, AppColors.bordoSoft, AppColors.bordo),
      _ => switch (fx.freshness()) {
          Freshness.live => (l.arkadasLive, AppColors.mint, AppColors.success),
          Freshness.recent => (l.arkadasRecent, AppColors.goldSoft, AppColors.goldDark),
          Freshness.stale => (l.arkadasStale, AppColors.divider, AppColors.textMuted),
        },
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

/// Bağlantı durumu kartı: hangi yolların çalıştığı ve platform kısıtları.
class LinkStatusCard extends StatelessWidget {
  const LinkStatusCard({super.key, required this.p});
  final ArkadasTakibiProvider p;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mode = p.linkMode;
    final (IconData icon, String title, Color color) = switch (mode) {
      LinkMode.internet => (Icons.cloud_done_rounded, l.arkadasLinkInternet, AppColors.success),
      LinkMode.offlineMesh => (Icons.bluetooth_connected_rounded, l.arkadasLinkOffline, AppColors.primary),
      LinkMode.none => (Icons.portable_wifi_off_rounded, p.running ? l.arkadasLinkNone : l.arkadasLinkStopped, AppColors.textMuted),
    };
    final ble = p.ble?.status.value;
    final lan = p.lan?.status.value;
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InfoIconBadge(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.text)),
              ),
            ],
          ),
          if (p.running) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                InfoChip(p.hasAccount ? (p.online ? l.arkadasChipOnline : l.arkadasChipOffline) : l.arkadasChipNoAccount,
                    icon: p.online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, strong: p.online),
                if (ble != null) InfoChip(_bleText(l, ble), icon: Icons.bluetooth_rounded, strong: ble.peers > 0),
                if (lan != null) InfoChip(_lanText(l, lan), icon: Icons.wifi_tethering_rounded, strong: lan.peers > 0),
              ],
            ),
            if (ble != null && _bleNote(l, ble) != null) ...[
              const SizedBox(height: 8),
              InfoNote(_bleNote(l, ble)!, warning: true),
            ],
            if (!kIsWeb && Platform.isIOS) InfoNote(l.arkadasIosNote),
          ],
        ],
      ),
    );
  }

  static String _bleText(AppLocalizations l, TransportStatus s) => switch (s.state) {
        TransportState.running || TransportState.limited => l.arkadasPeers(s.peers),
        TransportState.radioOff => l.arkadasBleOff,
        TransportState.permissionDenied => l.arkadasBleNoPermission,
        TransportState.unsupported => l.arkadasBleUnsupported,
        TransportState.off => '-',
      };

  static String _lanText(AppLocalizations l, TransportStatus s) =>
      s.working ? l.arkadasLanPeers(s.peers) : l.arkadasLanOff;

  static String? _bleNote(AppLocalizations l, TransportStatus s) => switch (s.state) {
        TransportState.radioOff => l.arkadasBleOffNote,
        TransportState.permissionDenied => l.arkadasBleNoPermissionNote,
        TransportState.limited => l.arkadasBleLimitedNote,
        TransportState.unsupported => l.arkadasBleUnsupportedNote,
        _ => null,
      };
}

/// Pusula oku: [bearing] hedefin kuzeye göre açısı, [heading] telefonun baktığı yön.
class DirectionArrow extends StatelessWidget {
  const DirectionArrow({super.key, required this.bearing, required this.heading, this.size = 28, this.color = AppColors.primary});
  final double? bearing;
  final double? heading;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (bearing == null) return Icon(Icons.explore_off_rounded, size: size, color: AppColors.textMuted);
    final a = (bearing! - (heading ?? 0)) * math.pi / 180;
    return Transform.rotate(angle: a, child: Icon(Icons.navigation_rounded, size: size, color: color));
  }
}

/// Arkadaş satırı.
class FriendCard extends StatelessWidget {
  const FriendCard({super.key, required this.friend, required this.p, this.heading, this.onTap, this.onMenu});
  final Friend friend;
  final ArkadasTakibiProvider p;
  final double? heading;
  final VoidCallback? onTap;
  final void Function(String action)? onMenu;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final fx = friend.lastFix;
    final d = fx == null ? null : p.distanceTo(fx);
    final b = fx == null ? null : p.bearingTo(fx.lat, fx.lon);
    final live = fx != null && !fx.paused && fx.freshness() == Freshness.live;
    return InfoCardBox(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: fx == null
                    ? const InfoIconBadge(Icons.person_rounded)
                    : DirectionArrow(bearing: b, heading: heading, size: 34, color: live ? AppColors.primary : AppColors.textMuted),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(friend.name.isEmpty ? '-' : friend.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                      ),
                      const SizedBox(width: 8),
                      FreshnessChip(friend: friend),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (fx != null)
                    Text(
                      [
                        if (d != null) formatDistance(d),
                        l.arkadasUpdated(formatLastSeen(fx.fixTime)),
                      ].join(' · '),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    )
                  else
                    Text(friend.status == FriendStatus.pending ? l.arkadasPendingSub : l.arkadasNoLocationSub,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                  if (fx != null) ...[
                    const SizedBox(height: 6),
                    InfoChip(sourceLabel(fx), icon: sourceIcon(fx)),
                  ],
                ],
              ),
            ),
            if (onMenu != null)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, color: AppColors.textMuted),
                onSelected: onMenu,
                itemBuilder: (_) => [
                  if (fx != null) PopupMenuItem(value: 'compass', child: Text(l.arkadasMenuCompass)),
                  if (fx != null) PopupMenuItem(value: 'map', child: Text(l.arkadasMenuMap)),
                  PopupMenuItem(value: 'groups', child: Text(l.arkadasMenuGroups)),
                  PopupMenuItem(value: 'rename', child: Text(l.arkadasMenuRename)),
                  PopupMenuItem(
                      value: 'alerts', child: Text(friend.alertsEnabled ? l.arkadasMenuAlertsOff : l.arkadasMenuAlertsOn)),
                  PopupMenuItem(
                    value: 'remove',
                    child: Text(l.arkadasMenuRemove, style: const TextStyle(color: AppColors.error)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Gelen istek kartı (karşılıklı onay).
class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.request, required this.onAccept, required this.onReject});
  final IncomingRequest request;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const InfoIconBadge(Icons.person_add_alt_1_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Text(l.arkadasReqTitle(request.name.isEmpty ? '-' : request.name),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l.arkadasReqBody, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textMuted)),
          const SizedBox(height: 8),
          // Güvenlik kodu: karşı tarafın ekranındakiyle aynıysa doğru kişidir.
          InfoChip(l.arkadasFingerprint(fingerprintOf(request.pub)), icon: Icons.verified_user_outlined),
          if (!request.verified) ...[
            const SizedBox(height: 6),
            Text(l.arkadasReqVerifying, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: onReject, child: Text(l.arkadasReject)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(onPressed: request.verified ? onAccept : null, child: Text(l.arkadasAccept)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Paylaşım süresi seçimi: sürekli ya da geçici.
Future<Duration?> showShareDurationSheet(BuildContext context) async {
  final l = context.l10n;
  const forever = Duration(days: 3650);
  final now = DateTime.now();
  final endOfDay = DateTime(now.year, now.month, now.day, 23, 59).difference(now);
  final r = await showModalBottomSheet<Duration>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(l.arkadasDurationTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.all_inclusive_rounded, color: AppColors.primary),
            title: Text(l.arkadasDurationAlways),
            onTap: () => Navigator.pop(c, forever),
          ),
          for (final h in const [1, 4, 8])
            ListTile(
              leading: const Icon(Icons.timer_outlined, color: AppColors.primary),
              title: Text(l.arkadasDurationHours(h)),
              onTap: () => Navigator.pop(c, Duration(hours: h)),
            ),
          if (endOfDay > const Duration(minutes: 30))
            ListTile(
              leading: const Icon(Icons.nights_stay_outlined, color: AppColors.primary),
              title: Text(l.arkadasDurationEndOfDay),
              onTap: () => Navigator.pop(c, endOfDay),
            ),
        ],
      ),
    ),
  );
  if (r == null) return null;
  return r == forever ? Duration.zero : r;
}
