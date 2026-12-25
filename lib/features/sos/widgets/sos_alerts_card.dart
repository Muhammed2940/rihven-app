import 'package:flutter/material.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/theme/app_theme.dart';
import '../data/sos_launch.dart';
import '../data/sos_repository.dart';
import '../models/sos_alert.dart';
import '../screens/sos_detail_screen.dart';
import '../sos_strings.dart';

/// Yönetici paneli: acentenin aktif SOS uyarıları. Uyarı yoksa hiç yer kaplamaz.
/// [agencyId] null/boş ise (yalnız genel admin) tüm acentelerin aktif uyarıları.
/// [alerts] verilirse (rehber paneli: SosRepository.activeForGuide) sorgu yerine o akış kullanılır.
class SosAlertsCard extends StatelessWidget {
  final String? agencyId;
  final Stream<List<SosAlert>>? alerts;
  const SosAlertsCard({super.key, required this.agencyId, this.alerts});

  @override
  Widget build(BuildContext context) {
    final source = alerts;
    if (source != null) {
      return StreamBuilder<List<SosAlert>>(stream: source, builder: (context, snap) => _card(snap.data ?? const []));
    }
    return StreamBuilder<List<SosAlert>>(
      stream: SosRepository.watchActiveFor(agencyId),
      builder: (context, snap) => _card(snap.data ?? const []),
    );
  }

  Widget _card(List<SosAlert> alerts) {
    if (alerts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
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
            Row(
              children: [
                const Icon(Icons.sos_rounded, color: AppColors.bordo, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        SosStrings.cardTitle(alerts.length),
                        style: const TextStyle(
                          color: AppColors.bordo,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          letterSpacing: .3,
                        ),
                      ),
                      const Text(SosStrings.cardSubtitle, style: TextStyle(color: AppColors.text, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final a in alerts) _AlertTile(alert: a),
          ],
        ),
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  final SosAlert alert;
  const _AlertTile({required this.alert});

  @override
  Widget build(BuildContext context) {
    final a = alert;
    final sub = [
      if (a.tripName.isNotEmpty) a.tripName,
      if (a.hotelName.isNotEmpty) a.hotelName,
      formatLastSeen(a.createdAt),
    ].join(' · ');
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SosDetailScreen(alertId: a.id)));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              a.userName.isEmpty ? 'Misafir' : a.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                          if (a.isAcked) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.verified_rounded, size: 16, color: AppColors.success),
                          ],
                        ],
                      ),
                      Text(
                        sub,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                if (a.userTel.trim().isNotEmpty)
                  IconButton(
                    tooltip: SosStrings.call,
                    icon: const Icon(Icons.phone_rounded, color: AppColors.success),
                    onPressed: () => SosLaunch.call(a.userTel),
                  ),
                IconButton(
                  tooltip: SosStrings.map,
                  icon: const Icon(Icons.map_rounded, color: AppColors.bordo),
                  onPressed: open,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
