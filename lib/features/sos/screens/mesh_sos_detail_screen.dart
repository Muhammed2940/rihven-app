import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../arkadas_takibi/providers/arkadas_takibi_provider.dart';
import '../../arkadas_takibi/screens/friend_compass_screen.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/sos_launch.dart';
import '../sos_strings.dart';
import '../widgets/sos_mesh_widgets.dart';

/// İnternetsiz ağdan gelen yardım çağrısı: harita (çevrimdışı karolar), pusula, "Gördüm",
/// konum zamanı/doğruluğu, pil, aktarma bilgisi ve acil numaralar.
class MeshSosDetailScreen extends StatelessWidget {
  const MeshSosDetailScreen({super.key, required this.alertId});
  final String alertId;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ArkadasTakibiProvider>();
    final a = p.sos.alerts[alertId];
    if (a == null) {
      return Scaffold(
        appBar: AppBar(title: const Text(SosStrings.detailTitle)),
        body: const Center(child: Text(SosStrings.alertClosed)),
      );
    }
    final pl = a.plain;
    final fixAt = pl.fixAt;
    final stale = fixAt == null || DateTime.now().difference(fixAt) > const Duration(minutes: 3);
    final me = p.myPosition;
    final helpers = a.helpers.values.where((h) => h.$2 >= 3).map((h) => h.$1).toSet().toList();

    return Scaffold(
      appBar: AppBar(title: Text(SosStrings.incomingTitle(a.name))),
      backgroundColor: AppColors.background,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (a.cancelled) const InfoNote(SosStrings.cancelledNotif, icon: Icons.check_circle_rounded),
          InfoCardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const InfoIconBadge(Icons.sos_rounded, color: AppColors.bordo),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          Text(SosStrings.kind(pl.kind),
                              style: const TextStyle(color: AppColors.bordo, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    InfoChip(SosStrings.battery(pl.battery, charging: pl.charging), icon: Icons.battery_alert_rounded),
                    InfoChip(SosStrings.viaHops(a.hops), icon: Icons.share_rounded),
                    InfoChip(
                      a.identityVerified == true ? SosStrings.identityVerified : SosStrings.viaMesh,
                      icon: a.identityVerified == true ? Icons.verified_user_rounded : Icons.bluetooth_rounded,
                      strong: a.identityVerified == true,
                    ),
                    if (a.relayedToServer) const InfoChip(SosStrings.relayedToServer, icon: Icons.cloud_done_rounded),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  pl.hasLocation
                      ? SosStrings.lastKnown(formatLastSeen(fixAt), pl.accuracy)
                      : SosStrings.noLocationStaff,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
                Text('${SosStrings.sentAt}: ${formatLastSeen(pl.startedAt)}',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                if (helpers.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(SosStrings.helpers(helpers), style: const TextStyle(fontSize: 13)),
                  ),
              ],
            ),
          ),
          if (a.identityVerified == null && a.viaAgency) const InfoNote(SosStrings.identityUnverified, warning: true),
          if (pl.hasLocation && stale) const InfoNote(SosStrings.staleWarning, warning: true),
          if (pl.hasLocation)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 260,
                  child: FlutterMap(
                    options: MapOptions(initialCenter: LatLng(pl.lat!, pl.lon!), initialZoom: 16.5),
                    children: [
                      OsmMap.tileLayer(),
                      OsmMap.accuracyLayer([
                        (point: LatLng(pl.lat!, pl.lon!), accuracy: pl.accuracy.toDouble(), stale: stale),
                      ]),
                      MarkerLayer(markers: [
                        if (me != null)
                          OsmMap.personMarker(
                              point: LatLng(me.latitude, me.longitude), name: SosStrings.locationAt, accuracy: me.accuracy),
                        OsmMap.personMarker(
                          point: LatLng(pl.lat!, pl.lon!),
                          name: a.name,
                          highlighted: !stale,
                          stale: stale,
                          accuracy: pl.accuracy.toDouble(),
                        ),
                      ]),
                      OsmMap.attribution(),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (!a.cancelled)
            FilledButton.icon(
              onPressed: a.seenByMe
                  ? null
                  : () async {
                      await p.sos.acknowledge(a.id);
                      GlobalSnackbar.showSuccess(SosStrings.seenSent);
                    },
              icon: const Icon(Icons.visibility_rounded),
              label: Text(a.seenByMe ? SosStrings.acked : SosStrings.seenButton),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.bordo,
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          if (pl.hasLocation) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => FriendCompassScreen(targetId: a.friendId ?? '', sosId: a.id))),
                    icon: const Icon(Icons.explore_rounded),
                    label: const Text(SosStrings.compass),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => SosLaunch.directions(pl.lat!, pl.lon!),
                    icon: const Icon(Icons.directions_rounded),
                    label: const Text(SosStrings.directions),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  ),
                ),
              ],
            ),
          ],
          if (a.cancelled) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                p.sos.dismiss(a.id);
                Navigator.of(context).maybePop();
              },
              child: const Text(SosStrings.dismiss),
            ),
          ],
          const SizedBox(height: 14),
          const SosEmergencyNumbers(),
        ],
      ),
    );
  }
}

