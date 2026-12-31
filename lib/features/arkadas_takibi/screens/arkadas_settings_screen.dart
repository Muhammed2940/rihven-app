import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../home/widgets/basliklar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../offline_harita/screens/offline_maps_screen.dart';
import '../../shops/screens/qr_scanner_screen.dart';
import '../../telsiz/local/hotspot_service.dart';
import '../providers/arkadas_takibi_provider.dart';
import '../transport/lan_transport.dart';

/// Arkadaş Takibi ayarları: uyarılar, gruplar, yerel ağ (hotspot), çevrimdışı haritalar,
/// platform kısıtları ve veri silme.
class ArkadasSettingsScreen extends StatefulWidget {
  const ArkadasSettingsScreen({super.key});

  @override
  State<ArkadasSettingsScreen> createState() => _ArkadasSettingsScreenState();
}

class _ArkadasSettingsScreenState extends State<ArkadasSettingsScreen> {
  final _hotspot = HotspotService.instance;
  bool _busy = false;

  Future<void> _openHotspot() async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      await _hotspot.start();
    } on HotspotException catch (e) {
      GlobalSnackbar.showError(switch (e.code) {
        'permission' => l.arkadasHotspotPermission,
        'location_off' => l.arkadasHotspotLocationOff,
        _ => l.arkadasHotspotFailed,
      });
    } catch (_) {
      GlobalSnackbar.showError(l.arkadasHotspotFailed);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _closeHotspot() async {
    await _hotspot.stop();
    if (mounted) setState(() {});
  }

  Future<void> _joinHotspot() async {
    final l = context.l10n;
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => QrScannerScreen(hint: l.arkadasHotspotScanHint)),
    );
    if (raw == null || !mounted) return;
    final info = HotspotInfo.tryParse(raw);
    if (info == null) {
      GlobalSnackbar.showError(l.arkadasHotspotBadQr);
      return;
    }
    final ok = await _hotspot.joinWifi(info);
    if (ok) {
      GlobalSnackbar.showSuccess(l.arkadasHotspotJoined(info.ssid));
    } else {
      GlobalSnackbar.showInfo(l.arkadasHotspotJoinManual(info.ssid, info.password));
    }
  }

  Future<String?> _askText(String title, String initial) async {
    final r = await showDialog<String>(context: context, builder: (_) => _MetinDialog(title: title, initial: initial));
    return (r == null || r.isEmpty) ? null : r;
  }

  Future<void> _wipe(ArkadasTakibiProvider p) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.arkadasWipeTitle),
        content: Text(l.arkadasWipeBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.arkadasCancel)),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l.arkadasWipe),
          ),
        ],
      ),
    );
    if (ok != true) return;
    for (final id in p.engine.friends.keys.toList()) {
      await p.removeFriend(id);
    }
    // Ayrılma bildirimleri ve sunucudaki bağlantıların silinmesi gitmeden kasa silinmesin.
    final delivered = await p.drainOutbox(const Duration(seconds: 15));
    await p.turnOff();
    await p.engine.wipe();
    if (mounted) delivered ? GlobalSnackbar.showSuccess(l.arkadasWiped) : GlobalSnackbar.showInfo(l.arkadasWipedOffline);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.watch<ArkadasTakibiProvider>();
    final info = _hotspot.info;
    final android = !kIsWeb && Platform.isAndroid;
    return Scaffold(
      appBar: AppBar(title: Text(l.arkadasSettings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: l.arkadasAlertsTitle, icon: Icons.notifications_active_rounded),
          InfoCardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.arkadasAlertDistance, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in const [200, 500, 1000, 0])
                      ChoiceChip(
                        label: Text(m == 0 ? l.arkadasAlertOff : '$m m'),
                        selected: p.distanceAlertMeters == m,
                        onSelected: (_) => setState(() => p.distanceAlertMeters = m),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.arkadasAlertLost),
                  subtitle: Text(l.arkadasAlertLostSub, style: const TextStyle(fontSize: 12.5)),
                  value: p.lostAlerts,
                  onChanged: (v) => setState(() => p.lostAlerts = v),
                ),
                Text(l.arkadasAlertsNote, style: const TextStyle(fontSize: 12, height: 1.4, color: AppColors.textMuted)),
                if (p.isStaff)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.arkadasSosListen),
                    subtitle: Text(l.arkadasSosListenSub, style: const TextStyle(fontSize: 12.5)),
                    value: p.sosListen,
                    onChanged: (v) async {
                      await p.setSosListen(context, v);
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ),
          SectionHeader(title: l.arkadasGroupsTitle, icon: Icons.diversity_3_rounded),
          InfoCardBox(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              children: [
                for (final g in p.engine.groups.values)
                  ListTile(
                    leading: const Icon(Icons.group_rounded, color: AppColors.primary),
                    title: Text(g.name),
                    subtitle: Text(l.arkadasGroupMembers(g.members.length)),
                    trailing: PopupMenuButton<String>(
                      onSelected: (a) async {
                        if (a == 'rename') {
                          final n = await _askText(l.arkadasMenuRename, g.name);
                          if (n != null) p.engine.renameGroup(g.id, n);
                        } else {
                          p.engine.deleteGroup(g.id);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'rename', child: Text(l.arkadasMenuRename)),
                        PopupMenuItem(value: 'delete', child: Text(l.arkadasGroupDelete)),
                      ],
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.add_rounded, color: AppColors.primary),
                  title: Text(l.arkadasGroupNew),
                  subtitle: Text(l.arkadasGroupHint),
                  onTap: () async {
                    final n = await _askText(l.arkadasGroupNew, '');
                    if (n != null) p.engine.createGroup(n);
                  },
                ),
              ],
            ),
          ),
          // Yerel ağ taşıması iOS'ta kapalı (bkz. LanTransport.destekli).
          if (LanTransport.destekli) ...[
          SectionHeader(title: l.arkadasLanTitle, icon: Icons.wifi_tethering_rounded),
          InfoCardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.arkadasLanBody, style: const TextStyle(fontSize: 13, height: 1.45, color: AppColors.textMuted)),
                const SizedBox(height: 12),
                if (info != null) ...[
                  Center(child: QrImageView(data: info.qrData, size: 200, backgroundColor: Colors.white)),
                  const SizedBox(height: 6),
                  Center(child: Text('${info.ssid} · ${info.password}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _closeHotspot,
                    icon: const Icon(Icons.portable_wifi_off_rounded),
                    label: Text(l.arkadasHotspotClose),
                  ),
                ] else if (android)
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _openHotspot,
                    icon: const Icon(Icons.wifi_tethering_rounded),
                    label: Text(l.arkadasHotspotOpen),
                  )
                else
                  InfoNote(l.arkadasHotspotIos),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _joinHotspot,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  label: Text(l.arkadasHotspotJoin),
                ),
                InfoNote(l.arkadasHotspotNote),
              ],
            ),
          ),
          ],
          SectionHeader(title: l.arkadasMapsTitle, icon: Icons.map_rounded),
          InfoCardBox(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: ListTile(
              leading: const InfoIconBadge(Icons.download_for_offline_rounded),
              title: Text(l.arkadasMapsOpen),
              subtitle: Text(l.arkadasMapsSub),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OfflineMapsScreen())),
            ),
          ),
          SectionHeader(title: l.arkadasLimitsTitle, icon: Icons.info_outline_rounded),
          InfoCardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BulletText(l.arkadasLimitRange),
                BulletText(l.arkadasLimitRelay),
                BulletText(android ? l.arkadasLimitAndroid : l.arkadasLimitIos),
                BulletText(l.arkadasLimitBattery),
                BulletText(l.arkadasLimitPrivacy),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => _wipe(p),
            icon: const Icon(Icons.delete_forever_rounded),
            label: Text(l.arkadasWipe),
          ),
        ],
      ),
    );
  }
}

/// Tek satırlık metin sorar. Controller kapanış animasyonu bitince dispose edilir.
class _MetinDialog extends StatefulWidget {
  const _MetinDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_MetinDialog> createState() => _MetinDialogState();
}

class _MetinDialogState extends State<_MetinDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(controller: _c, autofocus: true, maxLength: 30),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.arkadasCancel)),
        TextButton(onPressed: () => Navigator.pop(context, _c.text.trim()), child: Text(context.l10n.arkadasSave)),
      ],
    );
  }
}
