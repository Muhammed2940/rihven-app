import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../admin/providers/event_provider.dart';
import '../../admin/utils/admin_helpers.dart';
import '../../admin/widgets/events/delete_dialog.dart';
import '../../admin/widgets/events/edit_dialog.dart';
import '../../admin/widgets/events/empty_card.dart';
import '../../admin/widgets/events/event_card.dart';
import '../providers/rehber_provider.dart';
import '../rehber_strings.dart';

/// Takvim: yalnız rehberin seferlerinin etkinlikleri (`events`, `agency_id` + `trip_id`).
/// Admin takviminin bileşenleri (EventCard, ekle/düzenle/sil diyalogları) kullanılır;
/// sefer seçimi zorunludur ("Tüm seferler" yok).
class RehberEventsScreen extends StatefulWidget {
  const RehberEventsScreen({super.key});

  @override
  State<RehberEventsScreen> createState() => _RehberEventsScreenState();
}

class _RehberEventsScreenState extends State<RehberEventsScreen> {
  final RehberProvider _p = RehberProvider.instance;

  /// Rehbere özel örnek: global EventProvider acente geneli okur, bu yalnız seferleri.
  final EventProvider _ep = EventProvider(tripScope: const {});

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _p.ensureLoaded(context.read<AppStateProvider>().currentUser);
      await _reload();
    });
  }

  @override
  void dispose() {
    _ep.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    _ep.tripScope = _p.tripIds;
    await _ep.load(_p.agencyId.isEmpty ? null : _p.agencyId, date: _ep.selectedDate);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _ep.selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) await _ep.selectDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<RehberProvider>.value(value: _p),
        ChangeNotifierProvider<EventProvider>.value(value: _ep),
      ],
      child: Builder(
        builder: (context) {
          final ep = context.watch<EventProvider>();
          final p = context.watch<RehberProvider>();
          return Scaffold(
            appBar: AppBar(title: const Text(RehberStrings.menuCalendar)),
            floatingActionButton: p.trips.isEmpty
                ? null
                : FloatingActionButton.extended(
                    onPressed: () =>
                        showEventEditDialog(context, date: ep.selectedDate, trips: p.trips, requireTrip: true),
                    icon: const Icon(Icons.add),
                    label: Text(t.adminEventAdd),
                  ),
            body: Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => ep.changeDay(-1),
                        icon: const Icon(Icons.chevron_left),
                        label: Text(t.adminPrevious),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: _pickDate,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              children: [
                                Text(
                                  formatLongDate(ep.selectedDate),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                                ),
                                Text(t.adminPickDay, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => ep.changeDay(1),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [Text(t.adminNext), const Icon(Icons.chevron_right)],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ep.isLoading || (p.isLoading && p.trips.isEmpty)
                      ? const Center(child: CircularProgressIndicator())
                      : RefreshIndicator(
                          onRefresh: () async {
                            await p.refresh();
                            await _reload();
                          },
                          child: ep.events.isEmpty
                              ? ListView(children: const [SizedBox(height: 60), EventsEmptyCard()])
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                                  itemCount: ep.events.length,
                                  itemBuilder: (_, i) {
                                    final e = ep.events[i];
                                    return EventCard(
                                      event: e,
                                      tripName: p.tripById(e.tripId)?.name,
                                      onEdit: () => showEventEditDialog(
                                        context,
                                        event: e,
                                        date: ep.selectedDate,
                                        trips: p.trips,
                                        requireTrip: true,
                                      ),
                                      onDelete: () async {
                                        if (await showEventDeleteDialog(context, e)) await ep.delete(e);
                                      },
                                    );
                                  },
                                ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
