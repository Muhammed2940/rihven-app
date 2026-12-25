import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../models/arkadas_models.dart';
import '../providers/arkadas_takibi_provider.dart';
import '../widgets/arkadas_widgets.dart';

/// Pusula ile arkadaş (ya da buluşma noktası) bulma. İnternet ve harita gerektirmez:
/// yalnız GPS, pusula sensörü ve arkadaşın son bilinen konumu.
class FriendCompassScreen extends StatefulWidget {
  const FriendCompassScreen({super.key, required this.targetId, this.meeting = false, this.sosId});

  /// Yardım çağrısına (internetsiz ağdan gelen SOS) yön gösterir.
  final String? sosId;

  /// Arkadaş kimliği; [meeting] ise buluşma noktasının sahibi ('' bizim noktamız).
  final String targetId;
  final bool meeting;

  @override
  State<FriendCompassScreen> createState() => _FriendCompassScreenState();
}

class _FriendCompassScreenState extends State<FriendCompassScreen> {
  StreamSubscription<CompassEvent>? _sub;
  double? _heading;
  bool? _hasSensor;

  @override
  void initState() {
    super.initState();
    final s = FlutterCompass.events;
    if (s == null) {
      _hasSensor = false;
    } else {
      _sub = s.listen((e) {
        if (!mounted) return;
        setState(() {
          _hasSensor = e.heading != null;
          _heading = e.heading;
        });
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.watch<ArkadasTakibiProvider>();
    final sos = widget.sosId == null ? null : p.sos.alerts[widget.sosId];
    final friend = widget.meeting || sos != null ? null : p.engine.friends[widget.targetId];
    final meeting = widget.meeting ? p.engine.meetings[widget.targetId] : null;
    final double? lat = sos?.plain.lat ?? friend?.lastFix?.lat ?? meeting?.lat;
    final double? lon = sos?.plain.lon ?? friend?.lastFix?.lon ?? meeting?.lon;
    final name = sos?.name ?? friend?.name ?? (meeting?.label ?? l.arkadasMeetingTitle);
    final fx = friend?.lastFix;

    final bearing = (lat == null || lon == null) ? null : p.bearingTo(lat, lon);
    final me = p.myPosition;
    final dist = (lat == null || lon == null || me == null)
        ? null
        : Geolocator.distanceBetween(me.latitude, me.longitude, lat, lon);
    final sosFixAt = sos?.plain.fixAt;
    final live = sos != null
        ? (sosFixAt != null && DateTime.now().difference(sosFixAt) < const Duration(minutes: 3))
        : fx == null
            ? meeting != null
            : (fx.freshness() == Freshness.live && !fx.paused);
    final color = live ? AppColors.primary : AppColors.textMuted;
    // Çok yakınken GPS hatası yön göstermeyi anlamsız kılar.
    final myAcc = p.myPosition?.accuracy ?? 0;
    final tooClose = dist != null && dist < math.max(15, myAcc + (fx?.accuracy ?? sos?.plain.accuracy ?? 0));

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          InfoCardBox(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.mint.withValues(alpha: 0.5),
                          border: Border.all(color: AppColors.sage, width: 2),
                        ),
                      ),
                      // Kuzey işareti (telefon dönünce döner).
                      Transform.rotate(
                        angle: -(_heading ?? 0) * math.pi / 180,
                        child: const Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text('N', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.bordo)),
                          ),
                        ),
                      ),
                      if (tooClose)
                        const Icon(Icons.person_pin_circle_rounded, size: 110, color: AppColors.success)
                      else
                        DirectionArrow(bearing: bearing, heading: _heading, size: 150, color: color),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  dist == null ? '—' : (tooClose ? l.arkadasVeryClose : formatDistance(dist)),
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
                if (sos != null) ...[
                  const SizedBox(height: 6),
                  Text(l.arkadasUpdated(formatLastSeen(sosFixAt)),
                      style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                ],
                if (fx != null) ...[
                  const SizedBox(height: 6),
                  FreshnessChip(friend: friend!),
                  const SizedBox(height: 6),
                  Text(l.arkadasUpdated(formatLastSeen(fx.fixTime)),
                      style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                  const SizedBox(height: 6),
                  InfoChip(sourceLabel(fx), icon: sourceIcon(fx)),
                ],
              ],
            ),
          ),
          if (p.myPosition == null) InfoNote(l.arkadasCompassNoGps, warning: true),
          if (_hasSensor == false) InfoNote(l.arkadasCompassNoSensor, warning: true),
          if ((fx != null || sos != null) && !live) InfoNote(l.arkadasCompassStale, warning: true),
          InfoNote(l.arkadasCompassTip),
        ],
      ),
    );
  }
}
