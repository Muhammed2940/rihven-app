import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/empty_state_widget.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../admin/screens/single_user_map_view.dart';
import '../../admin/utils/admin_helpers.dart';
import '../../auth/models/user_model.dart';
import '../../sos/data/sos_launch.dart';
import '../providers/rehber_provider.dart';
import '../rehber_strings.dart';

/// Hacılarım: seçili seferdeki (Mekke/Medine ataması) ve kişi bazlı (`rehber_uid`) hacılar.
/// Her satırda ara, WhatsApp, oda bilgisi ve haritada gör.
class RehberGuestsScreen extends StatefulWidget {
  const RehberGuestsScreen({super.key});

  @override
  State<RehberGuestsScreen> createState() => _RehberGuestsScreenState();
}

class _RehberGuestsScreenState extends State<RehberGuestsScreen> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      RehberProvider.instance.ensureLoaded(context.read<AppStateProvider>().currentUser);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _match(UserModel u) {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    return u.userName.toLowerCase().contains(q) || u.userTel.replaceAll(' ', '').contains(q.replaceAll(' ', ''));
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<RehberProvider>.value(
      value: RehberProvider.instance,
      child: Scaffold(
        appBar: AppBar(title: const Text(RehberStrings.menuGuests)),
        body: Consumer<RehberProvider>(
          builder: (context, p, _) {
            if (p.isLoading && p.guests.isEmpty) return const Center(child: CircularProgressIndicator());
            final list = p.visibleGuests.where(_match).toList();
            return Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    children: [
                      TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => _q = v),
                        decoration: InputDecoration(
                          hintText: RehberStrings.searchHint,
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _q.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => setState(() {
                                    _search.clear();
                                    _q = '';
                                  }),
                                ),
                        ),
                      ),
                      if (p.trips.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _chip(p, null, '${RehberStrings.allTrips} (${p.guests.length})'),
                              for (final t in p.trips) _chip(p, t.id, '${t.name} (${p.guestsOfTrip(t.id).length})'),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: p.refresh,
                    child: list.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 60),
                              EmptyStateWidget(icon: Icons.people_outline, message: RehberStrings.noGuests),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                            itemCount: list.length,
                            itemBuilder: (_, i) => _GuestCard(user: list[i], provider: p),
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _chip(RehberProvider p, String? tripId, String label) {
    final selected = p.selectedTripId == tripId;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(color: selected ? Colors.white : AppColors.text),
        showCheckmark: false,
        onSelected: (_) => p.selectTrip(tripId),
      ),
    );
  }
}

class _GuestCard extends StatelessWidget {
  final UserModel user;
  final RehberProvider provider;
  const _GuestCard({required this.user, required this.provider});

  String? _roomLine(BuildContext context, String city, String? tripId, String? hotelId, String? roomId) {
    if ((tripId ?? '').isEmpty || provider.tripById(tripId) == null) return null;
    final hotel = provider.hotelById(hotelId)?.name ?? '';
    final room = provider.roomById(roomId)?.roomNumber ?? '';
    if (hotel.isEmpty && room.isEmpty) return '${cityLabel(context, city)} • ${RehberStrings.notAssignedRoom}';
    return RehberStrings.room(cityLabel(context, city), hotel, room);
  }

  @override
  Widget build(BuildContext context) {
    final u = user;
    final phone = u.userTel.trim();
    final lines = [
      _roomLine(context, 'Mekke', u.mekkeSeferiId, u.mekkeOtelId, u.mekkeOdaId),
      _roomLine(context, 'Medine', u.medineSeferiId, u.medineOtelId, u.medineOdaId),
    ].whereType<String>().toList();
    final direct = provider.directGuestIds.contains(u.id);
    void needPhone(void Function() f) => phone.isEmpty ? GlobalSnackbar.showError(RehberStrings.noPhone) : f();
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primaryLight,
                  child: Text(
                    u.userName.isEmpty ? '?' : u.userName.characters.first.toUpperCase(),
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u.userName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      if (phone.isNotEmpty)
                        Text(
                          phone,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                        ),
                      for (final l in lines) Text('🛏 $l', style: const TextStyle(fontSize: 13)),
                      if (direct)
                        const Text(
                          RehberStrings.directGuest,
                          style: TextStyle(fontSize: 12, color: AppColors.goldDark, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: RehberStrings.call,
                  icon: const Icon(Icons.phone_rounded, color: AppColors.success),
                  onPressed: () => needPhone(() => SosLaunch.call(phone)),
                ),
                IconButton(
                  tooltip: RehberStrings.whatsapp,
                  icon: const Icon(Icons.chat_rounded, color: AppColors.emerald600),
                  onPressed: () => needPhone(() => SosLaunch.whatsapp(phone)),
                ),
                IconButton(
                  tooltip: RehberStrings.showOnMap,
                  icon: const Icon(Icons.map_rounded, color: AppColors.bordo),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          SingleUserMapView(userId: u.id, agencyId: provider.agencyId, userName: u.userName),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
