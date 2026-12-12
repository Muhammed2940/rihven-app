import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/empty_state_widget.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../admin/models/hotel_model.dart';
import '../../admin/models/trip_model.dart';
import '../../admin/utils/admin_helpers.dart';
import '../providers/rehber_provider.dart';
import '../rehber_strings.dart';

/// Seferlerim: rehberin atandığı seferler (`trip_managers/{tripId}_{uid}`), otelleri ve odaları.
/// Salt okunur; düzenleme acente yetkilisindedir.
class RehberTripsScreen extends StatefulWidget {
  const RehberTripsScreen({super.key});

  @override
  State<RehberTripsScreen> createState() => _RehberTripsScreenState();
}

class _RehberTripsScreenState extends State<RehberTripsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      RehberProvider.instance.ensureLoaded(context.read<AppStateProvider>().currentUser);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<RehberProvider>.value(
      value: RehberProvider.instance,
      child: Scaffold(
        appBar: AppBar(title: const Text(RehberStrings.menuTrips)),
        body: Consumer<RehberProvider>(
          builder: (context, p, _) {
            if (p.isLoading && p.trips.isEmpty) return const Center(child: CircularProgressIndicator());
            return RefreshIndicator(
              onRefresh: p.refresh,
              child: p.trips.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 60),
                        EmptyStateWidget(
                          icon: Icons.flight_takeoff,
                          message: RehberStrings.noTrips,
                          subtitle: RehberStrings.noTripsHint,
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [for (final t in p.trips) _TripCard(trip: t, provider: p)],
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  final TripModel trip;
  final RehberProvider provider;
  const _TripCard({required this.trip, required this.provider});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = trip;
    final guestCount = provider.guestsOfTrip(t.id).length;
    final hotels = provider.hotelsOfTrip(t.id);
    final isMekke = t.location.toLowerCase() == 'mekke';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: provider.trips.length == 1,
        shape: const Border(),
        leading: CircleAvatar(
          backgroundColor: isMekke ? AppColors.primaryLight : AppColors.goldSoft,
          child: Icon(
            isMekke ? Icons.mosque : Icons.location_city,
            color: isMekke ? AppColors.primary : AppColors.goldDark,
          ),
        ),
        title: Text(t.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${t.location.isEmpty ? l.adminTripNoLocation : cityLabel(context, t.location)} • '
              '${t.startDate == null ? l.adminNoDate : '${formatDate(t.startDate)} - ${formatDate(t.endDate)}'}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            Text('👥 ${l.adminTripAssignedCount(guestCount)}', style: const TextStyle(fontSize: 13)),
            if (t.note != null && t.note!.isNotEmpty)
              Text('📋 ${t.note}', style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          Text(
            RehberStrings.hotels,
            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
          ),
          const SizedBox(height: 6),
          if (hotels.isEmpty)
            const Text(RehberStrings.noHotel, style: TextStyle(color: AppColors.textMuted))
          else
            for (final h in hotels) _HotelBlock(hotel: h, provider: provider),
        ],
      ),
    );
  }
}

class _HotelBlock extends StatelessWidget {
  final HotelModel hotel;
  final RehberProvider provider;
  const _HotelBlock({required this.hotel, required this.provider});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final rooms = provider.roomsOfHotel(hotel.id);
    final occupied = rooms.fold<int>(0, (s, r) => s + provider.usersInRoom(r.id).length);
    final capacity = rooms.fold<int>(0, (s, r) => s + r.capacity);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.mint,
                child: Icon(Icons.hotel, color: AppColors.emerald700, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hotel.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(
                      [
                        cityLabel(context, hotel.city),
                        if ((hotel.address ?? '').isNotEmpty) hotel.address!,
                        if ((hotel.phone ?? '').isNotEmpty) hotel.phone!,
                      ].where((s) => s.isNotEmpty).join(' • '),
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    Text(
                      rooms.isEmpty
                          ? l.adminRoomEmpty
                          : '${l.adminRoomCount(rooms.length)} • ${l.adminRoomOccupancy(occupied, capacity)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (rooms.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final r in rooms)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.meeting_room, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            RehberStrings.roomLine(r.roomNumber, provider.usersInRoom(r.id).length, r.capacity) +
                                ((r.gender ?? '').isEmpty ? '' : ' • ${genderLabel(context, r.gender!)}'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          Text(
                            provider.usersInRoom(r.id).isEmpty
                                ? RehberStrings.roomEmpty
                                : provider.usersInRoom(r.id).map((u) => u.userName).join(', '),
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
