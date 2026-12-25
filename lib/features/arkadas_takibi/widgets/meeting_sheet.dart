import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../models/arkadas_models.dart';
import '../providers/arkadas_takibi_provider.dart';

/// Buluşma noktası belirleme: ad, süre ve alıcılar (tüm arkadaşlar ya da bir grup).
/// Nokta haritada uzun basılan yer ya da şu anki konumumuzdur.
Future<void> showMeetingSheet(BuildContext context, ArkadasTakibiProvider p, {LatLng? point, Position? at}) async {
  final l = context.l10n;
  final pt = point ?? (at == null ? null : LatLng(at.latitude, at.longitude));
  if (pt == null) {
    GlobalSnackbar.showInfo(l.arkadasMeetingNoPos);
    return;
  }
  final active = p.engine.friends.values.where((f) => f.status == FriendStatus.active).toList();
  if (active.isEmpty) {
    GlobalSnackbar.showInfo(l.arkadasMeetingNoFriends);
    return;
  }
  final label = TextEditingController();
  var hours = 2;
  String? group; // null: herkes
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.arkadasMeetingSet, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(point == null ? l.arkadasMeetingHereSub : l.arkadasMeetingMapSub,
                style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
            const SizedBox(height: 12),
            TextField(
              controller: label,
              maxLength: 40,
              decoration: InputDecoration(labelText: l.arkadasMeetingLabel, hintText: l.arkadasMeetingLabelHint),
            ),
            Text(l.arkadasMeetingDuration, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final h in const [1, 2, 4, 8])
                  ChoiceChip(label: Text(l.arkadasDurationHours(h)), selected: hours == h, onSelected: (_) => set(() => hours = h)),
              ],
            ),
            if (p.engine.groups.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(l.arkadasMeetingTo, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(label: Text(l.arkadasGroupAll), selected: group == null, onSelected: (_) => set(() => group = null)),
                  for (final g in p.engine.groups.values)
                    ChoiceChip(label: Text(g.name), selected: group == g.id, onSelected: (_) => set(() => group = g.id)),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(c, true),
                icon: const Icon(Icons.flag_rounded),
                label: Text(l.arkadasMeetingSend),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  final labelText = label.text.trim();
  // Kapanış animasyonu bitince bırak.
  Future<void>.delayed(const Duration(seconds: 1), label.dispose);
  if (ok != true) return;
  final ids = group == null
      ? active.map((f) => f.id)
      : active.where((f) => p.engine.groups[group]?.members.contains(f.id) ?? false).map((f) => f.id);
  await p.setMeeting(
    MeetingPoint(
      lat: pt.latitude,
      lon: pt.longitude,
      label: labelText.isEmpty ? l.arkadasMeetingTitle : labelText,
      until: DateTime.now().add(Duration(hours: hours)),
    ),
    ids.toList(),
  );
  GlobalSnackbar.showSuccess(l.arkadasMeetingSent);
}
