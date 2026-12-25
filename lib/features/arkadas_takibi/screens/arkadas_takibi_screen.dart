import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../home/widgets/basliklar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../sos/widgets/sos_mesh_widgets.dart';
import '../models/arkadas_models.dart';
import '../providers/arkadas_takibi_provider.dart';
import '../widgets/arkadas_widgets.dart';
import '../widgets/meeting_sheet.dart';
import 'add_friend_screen.dart';
import 'arkadas_settings_screen.dart';
import 'friend_compass_screen.dart';

/// Arkadaş Konum Takibi ana ekranı: liste (pusula okları) ve harita.
/// Rehberden ve acenteden bağımsızdır; herkes kullanabilir.
class ArkadasTakibiScreen extends StatefulWidget {
  const ArkadasTakibiScreen({super.key});

  @override
  State<ArkadasTakibiScreen> createState() => _ArkadasTakibiScreenState();
}

class _ArkadasTakibiScreenState extends State<ArkadasTakibiScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  StreamSubscription<CompassEvent>? _compass;
  double? _heading;
  String? _groupFilter;
  bool _busy = false;
  final _map = MapController();
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _compass = FlutterCompass.events?.listen((e) {
      final h = e.heading;
      if (h == null || !mounted) return;
      if (_heading == null || (h - _heading!).abs() > 3) setState(() => _heading = h);
    });
  }

  @override
  void dispose() {
    _compass?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      debugPrint('ARKADAS ekran: $e');
      if (mounted) GlobalSnackbar.showError(context.l10n.arkadasError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _turnOn(ArkadasTakibiProvider p) async {
    final d = await showShareDurationSheet(context);
    if (d == null || !mounted) return;
    await _guard(() async {
      final ok = await p.setActive(context, duration: d == Duration.zero ? null : d);
      if (!ok && mounted) GlobalSnackbar.showError(context.l10n.arkadasLocationDenied);
    });
  }

  Future<void> _onMenu(ArkadasTakibiProvider p, Friend f, String action) async {
    final l = context.l10n;
    switch (action) {
      case 'compass':
        _openCompass(f.id);
      case 'map':
        final fx = f.lastFix;
        if (fx != null && _mapReady) _map.move(LatLng(fx.lat, fx.lon), 17);
        _tabs.animateTo(1);
      case 'groups':
        await _pickGroups(p, f);
      case 'rename':
        final name = await _askText(l.arkadasMenuRename, f.name);
        if (name != null) p.engine.renameFriend(f.id, name);
      case 'alerts':
        p.engine.setFriendAlerts(f.id, !f.alertsEnabled);
      case 'remove':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(l.arkadasRemoveTitle(f.name)),
            content: Text(l.arkadasRemoveBody),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.arkadasCancel)),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(l.arkadasMenuRemove),
              ),
            ],
          ),
        );
        if (ok == true) await _guard(() => p.removeFriend(f.id));
    }
  }

  void _openCompass(String friendId, {bool meeting = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FriendCompassScreen(targetId: friendId, meeting: meeting),
      ),
    );
  }

  Future<String?> _askText(String title, String initial) async {
    final c = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, maxLength: 40),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(context.l10n.arkadasCancel)),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text(context.l10n.arkadasSave)),
        ],
      ),
    );
    return (r == null || r.isEmpty) ? null : r;
  }

  Future<void> _pickGroups(ArkadasTakibiProvider p, Friend f) async {
    final l = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  l.arkadasGroupsFor(f.name),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              for (final g in p.engine.groups.values)
                CheckboxListTile(
                  value: g.members.contains(f.id),
                  title: Text(g.name),
                  onChanged: (_) {
                    p.engine.toggleMember(g.id, f.id);
                    set(() {});
                  },
                ),
              ListTile(
                leading: const Icon(Icons.add_rounded, color: AppColors.primary),
                title: Text(l.arkadasGroupNew),
                onTap: () async {
                  final name = await _askText(l.arkadasGroupNew, '');
                  if (name == null) return;
                  final g = p.engine.createGroup(name);
                  p.engine.toggleMember(g.id, f.id);
                  set(() {});
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Friend> _visible(ArkadasTakibiProvider p) {
    final g = _groupFilter == null ? null : p.engine.groups[_groupFilter];
    final list = p.engine.friends.values.where((f) => g == null || g.members.contains(f.id)).toList()
      ..sort((a, b) {
        // Canlılar üstte, sonra en yeni güncellenen.
        final ta = a.lastFix?.fixTime.millisecondsSinceEpoch ?? 0;
        final tb = b.lastFix?.fixTime.millisecondsSinceEpoch ?? 0;
        return tb.compareTo(ta);
      });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.watch<ArkadasTakibiProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(l.arkadasTitle),
        actions: [
          IconButton(
            tooltip: l.arkadasAddFriend,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AddFriendScreen())),
          ),
          IconButton(
            tooltip: l.arkadasSettings,
            icon: const Icon(Icons.tune_rounded),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ArkadasSettingsScreen())),
          ),
        ],
        bottom: TabBar(
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: AppColors.goldLight,
          indicatorWeight: 3,
          dividerColor: Colors.transparent,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700),
          controller: _tabs,
          tabs: [
            Tab(text: l.arkadasTabList),
            Tab(text: l.arkadasTabMap),
          ],
        ),
      ),
      body: !p.ready
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              physics: const NeverScrollableScrollPhysics(),
              children: [_list(p), _mapView(p)],
            ),
    );
  }

  Widget _sharingCard(ArkadasTakibiProvider p) {
    final l = context.l10n;
    final mode = p.sharingMode;
    final until = p.engine.sharing.until;
    final (String title, String sub, IconData icon) = switch (mode) {
      SharingMode.active => (
        l.arkadasShareOn,
        until == null ? l.arkadasShareOnSub : l.arkadasShareUntil(_hm(until)),
        Icons.share_location_rounded,
      ),
      SharingMode.paused => (l.arkadasSharePaused, l.arkadasSharePausedSub, Icons.pause_circle_outline_rounded),
      SharingMode.off => (l.arkadasShareOff, l.arkadasShareOffSub, Icons.location_off_rounded),
    };
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InfoIconBadge(icon, color: mode == SharingMode.active ? AppColors.primary : AppColors.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: const TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (mode != SharingMode.active)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : () => _turnOn(p),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l.arkadasShareStart),
                  ),
                ),
              if (mode == SharingMode.active)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _guard(p.pause),
                    icon: const Icon(Icons.pause_rounded),
                    label: Text(l.arkadasSharePause),
                  ),
                ),
              if (mode != SharingMode.off) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: _busy ? null : () => _guard(p.turnOff),
                    icon: const Icon(Icons.stop_rounded),
                    label: Text(l.arkadasShareStop),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Widget _meetingCards(ArkadasTakibiProvider p) {
    final l = context.l10n;
    final active = p.engine.meetings.values.where((m) => m.isActive()).toList();
    return Column(
      children: [
        for (final m in active)
          InfoCardBox(
            child: Row(
              children: [
                const InfoIconBadge(Icons.flag_rounded, color: AppColors.goldDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.label.isEmpty ? l.arkadasMeetingTitle : m.label,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text),
                      ),
                      Text(
                        [
                          m.mine ? l.arkadasMeetingMine : l.arkadasMeetingFrom(p.engine.friends[m.fromId]?.name ?? '-'),
                          if (p.distanceTo(_asFix(m)) != null) formatDistance(p.distanceTo(_asFix(m))!),
                          l.arkadasMeetingUntil(_hm(m.until)),
                        ].join(' · '),
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l.arkadasMenuCompass,
                  icon: DirectionArrow(
                    bearing: p.bearingTo(m.lat, m.lon),
                    heading: _heading,
                    color: AppColors.goldDark,
                  ),
                  onPressed: () => _openCompass(m.fromId, meeting: true),
                ),
                if (m.mine)
                  IconButton(
                    tooltip: l.arkadasMeetingClear,
                    icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                    onPressed: () => _guard(() => p.setMeeting(null, p.engine.friends.keys)),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  static FriendFix _asFix(MeetingPoint m) => FriendFix(
    lat: m.lat,
    lon: m.lon,
    accuracy: 0,
    fixTime: DateTime.now(),
    receivedAt: DateTime.now(),
    source: FixSource.internet,
  );

  Widget _list(ArkadasTakibiProvider p) {
    final l = context.l10n;
    final friends = _visible(p);
    final requests = p.engine.requests.values.toList();
    return RefreshIndicator(
      onRefresh: () async => setState(() {}),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(l.arkadasIntro, style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.textMuted)),
          MeshSosAlertsCard(mesh: p.sos),
          const SizedBox(height: 14),
          _sharingCard(p),
          LinkStatusCard(p: p),
          if (requests.isNotEmpty) ...[
            SectionHeader(title: l.arkadasRequestsTitle, icon: Icons.mark_email_unread_rounded),
            for (final r in requests)
              RequestCard(
                request: r,
                onAccept: () {
                  final msg = context.l10n.arkadasReqVerifying;
                  _guard(() async {
                    if (!await p.accept(r.id)) GlobalSnackbar.showInfo(msg);
                  });
                },
                onReject: () => _guard(() => p.reject(r.id)),
              ),
          ],
          _meetingCards(p),
          SectionHeader(
            title: l.arkadasFriendsTitle,
            icon: Icons.groups_rounded,
            trailing: p.engine.friends.isEmpty
                ? null
                : TextButton.icon(
                    onPressed: () => showMeetingSheet(context, p, at: p.myPosition),
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: Text(l.arkadasMeetingSet),
                  ),
          ),
          if (p.engine.groups.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(l.arkadasGroupAll),
                      selected: _groupFilter == null,
                      onSelected: (_) => setState(() => _groupFilter = null),
                    ),
                  ),
                  for (final g in p.engine.groups.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text('${g.name} (${g.members.length})'),
                        selected: _groupFilter == g.id,
                        onSelected: (_) => setState(() => _groupFilter = g.id),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          if (friends.isEmpty)
            InfoCardBox(
              child: Column(
                children: [
                  const InfoIconBadge(Icons.group_add_rounded, size: 56),
                  const SizedBox(height: 12),
                  Text(
                    l.arkadasEmpty,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.text),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l.arkadasEmptyBody,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AddFriendScreen())),
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: Text(l.arkadasAddFriend),
                  ),
                ],
              ),
            )
          else
            for (final f in friends)
              FriendCard(
                key: ValueKey(f.id),
                friend: f,
                p: p,
                heading: _heading,
                onTap: f.lastFix == null ? null : () => _openCompass(f.id),
                onMenu: (a) => _onMenu(p, f, a),
              ),
        ],
      ),
    );
  }

  Widget _mapView(ArkadasTakibiProvider p) {
    final l = context.l10n;
    final me = p.myPosition;
    final fixes = [
      for (final f in p.engine.friends.values)
        if (f.lastFix != null) (f, f.lastFix!),
    ];
    final center = me != null
        ? LatLng(me.latitude, me.longitude)
        : (fixes.isNotEmpty ? LatLng(fixes.first.$2.lat, fixes.first.$2.lon) : OsmMap.mekke);
    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 16,
            onMapReady: () => _mapReady = true,
            onLongPress: (_, pt) => showMeetingSheet(context, p, point: pt),
          ),
          children: [
            OsmMap.tileLayer(),
            OsmMap.accuracyLayer([
              for (final (_, fx) in fixes)
                (
                  point: LatLng(fx.lat, fx.lon),
                  accuracy: fx.accuracy.toDouble(),
                  stale: fx.freshness() != Freshness.live || fx.paused,
                ),
            ]),
            MarkerLayer(
              markers: [
                for (final m in p.engine.meetings.values.where((m) => m.isActive()))
                  Marker(
                    point: LatLng(m.lat, m.lon),
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: const Icon(Icons.flag_rounded, color: AppColors.goldDark, size: 40),
                  ),
                for (final (f, fx) in fixes)
                  OsmMap.personMarker(
                    point: LatLng(fx.lat, fx.lon),
                    // Eski konum canlı gibi gösterilmez: gri + "x dk önce".
                    name: fx.freshness() == Freshness.live && !fx.paused
                        ? f.name
                        : '${f.name} · ${formatLastSeen(fx.fixTime)}',
                    stale: fx.freshness() != Freshness.live || fx.paused,
                    accuracy: fx.accuracy.toDouble(),
                    onTap: () => _openCompass(f.id),
                  ),
                if (me != null)
                  Marker(
                    point: LatLng(me.latitude, me.longitude),
                    width: 22,
                    height: 22,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
                      ),
                    ),
                  ),
              ],
            ),
            OsmMap.attribution(),
          ],
        ),
        PositionedDirectional(top: 12, start: 12, end: 12, child: InfoNote(l.arkadasMapHint)),
        if (me != null)
          PositionedDirectional(
            bottom: 24,
            end: 16,
            child: FloatingActionButton.small(
              heroTag: 'arkadas_me',
              onPressed: () => _map.move(LatLng(me.latitude, me.longitude), 17),
              child: const Icon(Icons.my_location_rounded),
            ),
          ),
      ],
    );
  }
}
