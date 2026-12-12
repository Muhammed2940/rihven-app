import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../admin/screens/all_locations_map_view.dart';
import '../providers/rehber_provider.dart';
import '../rehber_strings.dart';

/// Canlı konum: yalnız atanmış hacılar. Admin haritası ([AllLocationsMapView]) kullanılır ama
/// acente düğümü okunmaz; her hacı `locations/{agencyId}/{uid}` üzerinden tek tek dinlenir
/// (RTDB kuralı `guide_assignments/{rehberUid}/{uid}`).
class RehberMapScreen extends StatefulWidget {
  const RehberMapScreen({super.key});

  @override
  State<RehberMapScreen> createState() => _RehberMapScreenState();
}

class _RehberMapScreenState extends State<RehberMapScreen> {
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
      child: Consumer<RehberProvider>(
        builder: (context, p, _) {
          if (p.isLoading && p.guests.isEmpty) {
            return Scaffold(
              appBar: AppBar(title: const Text(RehberStrings.menuMap)),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          if (p.agencyId.isEmpty) {
            return Scaffold(
              appBar: AppBar(title: const Text(RehberStrings.menuMap)),
              body: const Center(
                child: Padding(padding: EdgeInsets.all(32), child: Text(RehberStrings.noAgency)),
              ),
            );
          }
          final ids = p.guests.map((u) => u.id).toList();
          return AllLocationsMapView(
            key: ValueKey(ids.join(',')),
            agencyId: p.agencyId,
            userIds: ids,
            userNames: {for (final u in p.guests) u.id: u.userName},
          );
        },
      ),
    );
  }
}
