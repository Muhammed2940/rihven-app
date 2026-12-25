import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../admin/screens/admin_dashboard_screen.dart';
import '../../admin/widgets/confirm_dialog.dart';
import '../../admin/widgets/drawer.dart';
import '../../admin/widgets/stat_card.dart';
import '../../auth/providers/login_provider.dart';
import '../../sos/data/sos_repository.dart';
import '../../sos/models/sos_alert.dart';
import '../../arkadas_takibi/providers/arkadas_takibi_provider.dart';
import '../../sos/widgets/sos_alerts_card.dart';
import '../../sos/widgets/sos_mesh_widgets.dart';
import '../providers/rehber_provider.dart';
import '../rehber_strings.dart';

/// Rehber paneli menüsü (ana kartlar ve drawer ortak).
List<AdminMenuItem> rehberMenuItems() => const [
  AdminMenuItem(
    RehberStrings.menuTrips,
    RehberStrings.menuTripsSub,
    Icons.flight_takeoff,
    '/rehber/trips',
    AppColors.gold,
  ),
  AdminMenuItem(
    RehberStrings.menuGuests,
    RehberStrings.menuGuestsSub,
    Icons.people_alt,
    '/rehber/guests',
    AppColors.emerald700,
  ),
  AdminMenuItem(RehberStrings.menuMap, RehberStrings.menuMapSub, Icons.map, '/rehber/map', AppColors.bordo),
  AdminMenuItem(
    RehberStrings.menuCalendar,
    RehberStrings.menuCalendarSub,
    Icons.event_note,
    '/rehber/events',
    AppColors.emerald600,
  ),
  AdminMenuItem(
    RehberStrings.menuNotify,
    RehberStrings.menuNotifySub,
    Icons.campaign,
    '/rehber/notifications',
    AppColors.antrasit,
  ),
  AdminMenuItem(
    RehberStrings.menuRadio,
    RehberStrings.menuRadioSub,
    Icons.settings_input_antenna_rounded,
    '/telsiz',
    AppColors.success,
  ),
  AdminMenuItem(RehberStrings.menuProfile, RehberStrings.menuProfileSub, Icons.person, '/profil', AppColors.emerald800),
];

/// Rehberin ana ekranı (AppWrapper, `user.isRehber`). Admin panelinin kart dilini kullanır.
class RehberDashboardScreen extends StatefulWidget {
  const RehberDashboardScreen({super.key});

  @override
  State<RehberDashboardScreen> createState() => _RehberDashboardScreenState();
}

class _RehberDashboardScreenState extends State<RehberDashboardScreen> {
  final RehberProvider _p = RehberProvider.instance;
  Stream<List<SosAlert>>? _sos;
  String _sosKey = '';

  @override
  void initState() {
    super.initState();
    _p.addListener(_syncSos);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _p.ensureLoaded(context.read<AppStateProvider>().currentUser);
    });
    _syncSos();
  }

  @override
  void dispose() {
    _p.removeListener(_syncSos);
    super.dispose();
  }

  /// SOS akışını rehberin seferleri / kişi bazlı hacıları değişince yeniden kurar.
  void _syncSos() {
    final trips = _p.tripIds.toList()..sort();
    final direct = _p.directGuestIds.toList()..sort();
    final key = '${_p.agencyId}|${trips.join(',')}|${direct.join(',')}';
    if (key == _sosKey) return;
    _sosKey = key;
    final s = SosRepository.activeForGuide(agencyId: _p.agencyId, tripIds: trips, guestUids: direct);
    if (mounted) {
      setState(() => _sos = s);
    } else {
      _sos = s;
    }
  }

  Future<void> _logout() async {
    final t = context.l10n;
    final ok = await showConfirmDialog(
      context,
      title: t.adminLogout,
      message: t.adminLogoutConfirm,
      confirmText: t.adminLogout,
    );
    if (ok && mounted) await context.read<LoginProvider>().logout(context);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppStateProvider>().currentUser;
    final t = context.l10n;
    return ChangeNotifierProvider<RehberProvider>.value(
      value: _p,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(RehberStrings.panelTitle),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [IconButton(tooltip: t.adminLogout, icon: const Icon(Icons.logout), onPressed: _logout)],
        ),
        drawer: const RehberDrawer(),
        body: Consumer<RehberProvider>(
          builder: (context, p, _) {
            if (p.isLoading && p.trips.isEmpty && p.guests.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            return RefreshIndicator(
              onRefresh: p.refresh,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    RehberStrings.welcome(user?.userName ?? ''),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.text),
                  ),
                  // SOS: yalnız kendi seferlerinin ve hacılarının aktif uyarıları (yoksa görünmez).
                  if (_sos != null && p.agencyId.isNotEmpty) SosAlertsCard(agencyId: p.agencyId, alerts: _sos),
                  // İnternetsiz ağdan gelen (henüz sunucuya taşınmamış) çağrılar.
                  MeshSosAlertsCard(mesh: context.read<ArkadasTakibiProvider>().sos),
                  if (p.error != null) ...[
                    const SizedBox(height: 8),
                    Text(p.error!, style: const TextStyle(color: AppColors.error)),
                  ],
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.9,
                    children: [
                      StatCard(
                        title: RehberStrings.statTrips,
                        value: '${p.trips.length}',
                        icon: Icons.flight_takeoff,
                        color: AppColors.gold,
                        onTap: () => Navigator.pushNamed(context, '/rehber/trips'),
                      ),
                      StatCard(
                        title: RehberStrings.statGuests,
                        value: '${p.guests.length}',
                        icon: Icons.people_alt,
                        onTap: () => Navigator.pushNamed(context, '/rehber/guests'),
                      ),
                      StatCard(
                        title: RehberStrings.statHotels,
                        value: '${p.hotels.length}',
                        icon: Icons.hotel,
                        color: AppColors.emerald700,
                        onTap: () => Navigator.pushNamed(context, '/rehber/trips'),
                      ),
                      StatCard(
                        title: RehberStrings.statRooms,
                        value: '${p.rooms.length}',
                        icon: Icons.meeting_room,
                        color: AppColors.bordo,
                        onTap: () => Navigator.pushNamed(context, '/rehber/trips'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    t.adminManagement,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.text),
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.25,
                    children: [for (final m in rehberMenuItems()) AdminMenuCard(item: m)],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Rehber paneli drawer'ı: admin drawer'ı, rehber menüsüyle.
class RehberDrawer extends StatelessWidget {
  const RehberDrawer({super.key});

  @override
  Widget build(BuildContext context) => buildAdminDrawer(context, items: rehberMenuItems());
}
