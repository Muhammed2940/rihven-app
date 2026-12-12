import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/empty_state_widget.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../admin/providers/notification_provider.dart';
import '../../admin/utils/admin_helpers.dart';
import '../providers/rehber_provider.dart';
import '../rehber_strings.dart';

/// Duyuru: yalnız rehberin kendi seferine (`notifications`, `trip_id` dolu, `agency_id` kendi acentesi).
/// Gönderme admin duyurusuyla aynı yoldan (NotificationProvider.send, hedef: sefer).
class RehberNotificationsScreen extends StatefulWidget {
  const RehberNotificationsScreen({super.key});

  @override
  State<RehberNotificationsScreen> createState() => _RehberNotificationsScreenState();
}

class _RehberNotificationsScreenState extends State<RehberNotificationsScreen> {
  final RehberProvider _p = RehberProvider.instance;

  /// Rehbere özel örnek: geçmiş yalnız kendi seferlerinden okunur.
  final NotificationProvider _np = NotificationProvider(tripScope: const {});
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _message = TextEditingController();
  String? _tripId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _p.ensureLoaded(context.read<AppStateProvider>().currentUser);
      if (!mounted) return;
      if (_tripId == null && _p.trips.length == 1) setState(() => _tripId = _p.trips.first.id);
      await _reload();
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    _np.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    _np.tripScope = _p.tripIds;
    await _np.loadHistory(_p.agencyId.isEmpty ? null : _p.agencyId);
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    // Yalnız kendi seferi: seçim listesi zaten rehberin seferleri.
    if (!_p.tripIds.contains(_tripId)) return;
    _np.tripScope = _p.tripIds;
    final ok = await _np.send(
      title: _title.text,
      message: _message.text,
      agencyId: _p.agencyId.isEmpty ? null : _p.agencyId,
      target: NotificationTargetType.trip,
      tripId: _tripId,
    );
    if (ok && mounted) {
      _title.clear();
      _message.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<RehberProvider>.value(value: _p),
        ChangeNotifierProvider<NotificationProvider>.value(value: _np),
      ],
      child: Builder(
        builder: (context) {
          final p = context.watch<RehberProvider>();
          final np = context.watch<NotificationProvider>();
          return Scaffold(
            appBar: AppBar(title: const Text(RehberStrings.menuNotify)),
            body: RefreshIndicator(
              onRefresh: () async {
                await p.refresh();
                await _reload();
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (p.trips.isEmpty && !p.isLoading)
                    const EmptyStateWidget(
                      icon: Icons.flight_takeoff,
                      message: RehberStrings.noTrips,
                      subtitle: RehberStrings.noTripsHint,
                    )
                  else
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(RehberStrings.notifyHint, style: TextStyle(color: AppColors.textMuted)),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                key: ValueKey('trip-${p.trips.length}-$_tripId'),
                                initialValue: p.trips.any((t) => t.id == _tripId) ? _tripId : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: RehberStrings.notifyTrip,
                                  prefixIcon: Icon(Icons.flight),
                                ),
                                items: [
                                  for (final t in p.trips)
                                    DropdownMenuItem(
                                      value: t.id,
                                      child: Text('${t.name} • ${cityLabel(context, t.location)}'),
                                    ),
                                ],
                                onChanged: (v) => setState(() => _tripId = v),
                                validator: (v) => v == null ? RehberStrings.tripRequired : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _title,
                                decoration: InputDecoration(
                                  labelText: l.adminNotifyTitle,
                                  prefixIcon: const Icon(Icons.title),
                                ),
                                validator: (v) => (v == null || v.trim().isEmpty) ? l.adminNotifyRequired : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _message,
                                minLines: 3,
                                maxLines: 6,
                                decoration: InputDecoration(labelText: l.adminNotifyMessage, alignLabelWithHint: true),
                                validator: (v) => (v == null || v.trim().isEmpty) ? l.adminNotifyRequired : null,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: np.isSending ? null : _send,
                                icon: np.isSending
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.send),
                                label: Text(np.isSending ? l.adminSending : l.adminSend),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  const Text(
                    RehberStrings.notifyHistory,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.text),
                  ),
                  const SizedBox(height: 8),
                  if (np.isLoading && np.history.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (np.history.isEmpty)
                    EmptyStateWidget(icon: Icons.notifications_none, message: l.adminNotifyEmpty)
                  else
                    for (final n in np.history)
                      Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primaryLight,
                            child: Icon(Icons.notifications, color: AppColors.primary),
                          ),
                          title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            [
                              if (p.tripById(n.tripId) != null) p.tripById(n.tripId)!.name,
                              n.message,
                              formatDateTime(n.createdAt),
                            ].join('\n'),
                          ),
                          isThreeLine: true,
                        ),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
