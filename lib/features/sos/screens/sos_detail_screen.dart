import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../admin/widgets/confirm_dialog.dart';
import '../data/sos_launch.dart';
import '../data/sos_repository.dart';
import '../models/sos_alert.dart';
import '../sos_strings.dart';

/// Rehber / yönetici: tek SOS uyarısı. Haritada misafirin son konumu (belge her ~20 sn
/// güncellenir), arama, yol tarifi, "Gördüm" ve "Çözüldü".
class SosDetailScreen extends StatefulWidget {
  final String alertId;
  const SosDetailScreen({super.key, required this.alertId});

  @override
  State<SosDetailScreen> createState() => _SosDetailScreenState();
}

class _SosDetailScreenState extends State<SosDetailScreen> {
  final MapController _map = MapController();
  bool _mapReady = false;
  LatLng? _lastCentered;
  bool _busy = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _ack() async {
    final u = context.read<AppStateProvider>().currentUser;
    if (u == null) return;
    setState(() => _busy = true);
    try {
      await SosRepository.acknowledge(widget.alertId, uid: u.id, name: u.userName)
          .timeout(const Duration(seconds: 10));
      GlobalSnackbar.showSuccess(SosStrings.ackOk);
    } catch (_) {
      GlobalSnackbar.showError(SosStrings.actionFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolve() async {
    final u = context.read<AppStateProvider>().currentUser;
    if (u == null) return;
    final ok = await showConfirmDialog(
      context,
      title: SosStrings.resolveConfirmTitle,
      message: SosStrings.resolveConfirmBody,
      confirmText: SosStrings.resolve,
      destructive: false,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await SosRepository.resolveByStaff(widget.alertId, uid: u.id, name: u.userName)
          .timeout(const Duration(seconds: 10));
      GlobalSnackbar.showSuccess(SosStrings.resolvedOk);
      if (mounted) Navigator.of(context).maybePop();
    } catch (_) {
      GlobalSnackbar.showError(SosStrings.actionFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: SosRepository.ref(widget.alertId).snapshots(),
      builder: (context, snap) {
        final a = snap.hasData && snap.data!.exists ? SosAlert.fromDoc(snap.data!) : null;
        final point = a != null && a.hasLocation ? LatLng(a.latitude!, a.longitude!) : null;
        if (point != null && _mapReady && point != _lastCentered) {
          _lastCentered = point;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _map.move(point, _map.camera.zoom < 15 ? 17 : _map.camera.zoom);
          });
        }
        return Scaffold(
          appBar: AppBar(title: Text(a == null || a.userName.isEmpty ? SosStrings.detailTitle : 'SOS: ${a.userName}')),
          body: a == null
              ? Center(
                  child: snap.hasError
                      ? const Text(SosStrings.actionFailed)
                      : const CircularProgressIndicator(),
                )
              : Column(
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          FlutterMap(
                            mapController: _map,
                            options: MapOptions(
                              initialCenter: point ?? OsmMap.mekke,
                              initialZoom: point == null ? 13 : 17,
                              onMapReady: () {
                                _mapReady = true;
                                _lastCentered = point;
                              },
                            ),
                            children: [
                              OsmMap.tileLayer(),
                              if (point != null)
                                OsmMap.accuracyLayer([(point: point, accuracy: a.accuracy ?? 0, stale: !a.isActive)]),
                              if (point != null)
                                MarkerLayer(markers: [
                                  OsmMap.personMarker(
                                    point: point,
                                    name: a.userName.isEmpty ? 'Misafir' : a.userName,
                                    highlighted: a.isActive,
                                    stale: !a.isActive,
                                    accuracy: a.accuracy ?? 0,
                                  ),
                                ]),
                              OsmMap.attribution(),
                            ],
                          ),
                          if (point == null)
                            const PositionedDirectional(
                              top: 12,
                              start: 12,
                              end: 12,
                              child: Card(
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text(SosStrings.noLocationStaff, textAlign: TextAlign.center),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    _Panel(
                      alert: a,
                      busy: _busy,
                      onAck: _ack,
                      onResolve: _resolve,
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  final SosAlert alert;
  final bool busy;
  final VoidCallback onAck;
  final VoidCallback onResolve;
  const _Panel({required this.alert, required this.busy, required this.onAck, required this.onResolve});

  @override
  Widget build(BuildContext context) {
    final a = alert;
    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Icon(icon, size: 16, color: AppColors.textMuted),
              const SizedBox(width: 8),
              Text('$label: ', style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
              Expanded(
                child: Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ],
          ),
        );
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!a.isActive)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '${SosStrings.alertClosed} ${a.resolution == 'resolved' ? SosStrings.closedBy(a.resolvedByName ?? '') : SosStrings.closedByGuest}',
                    style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600),
                  ),
                ),
              if (a.userTel.isNotEmpty) row(Icons.phone_rounded, SosStrings.phone, a.userTel),
              if (a.tripName.isNotEmpty) row(Icons.flight_takeoff_rounded, SosStrings.trip, a.tripName),
              if (a.hotelName.isNotEmpty) row(Icons.hotel_rounded, SosStrings.hotel, a.hotelName),
              row(Icons.schedule_rounded, SosStrings.sentAt, formatLastSeen(a.createdAt)),
              if (a.hasLocation)
                row(Icons.my_location_rounded, SosStrings.locationAt,
                    '${formatLastSeen(a.locationAt)}${a.accuracy == null ? '' : '  (±${a.accuracy!.round()} m)'}'),
              if (a.isActive && a.isAcked)
                row(Icons.verified_rounded, SosStrings.acked, a.ackedByName ?? ''),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: a.userTel.trim().isEmpty ? null : () => SosLaunch.call(a.userTel),
                      icon: const Icon(Icons.phone_rounded),
                      label: const Text(SosStrings.call),
                      style: FilledButton.styleFrom(backgroundColor: AppColors.success, minimumSize: const Size(0, 46)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: a.hasLocation ? () => SosLaunch.directions(a.latitude!, a.longitude!) : null,
                      icon: const Icon(Icons.directions_rounded),
                      label: const Text(SosStrings.directions),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                    ),
                  ),
                ],
              ),
              if (a.isActive) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (!a.isAcked) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: busy ? null : onAck,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.bordo,
                            side: const BorderSide(color: AppColors.bordo),
                            minimumSize: const Size(0, 46),
                          ),
                          child: const Text(SosStrings.ack, textAlign: TextAlign.center),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: busy ? null : onResolve,
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text(SosStrings.resolve),
                        style: FilledButton.styleFrom(backgroundColor: AppColors.bordo, minimumSize: const Size(0, 46)),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
