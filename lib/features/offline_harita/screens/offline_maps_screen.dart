import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../home/widgets/basliklar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/offline_map_store.dart';
import '../models/offline_map_pack.dart';

/// Mekke ve Medine harita paketlerini indirme, güncelleme ve silme ekranı.
/// Paketler kendi sunucumuzun manifestinden gelir (OSM karo sunucusundan indirme yapılmaz).
class OfflineMapsScreen extends StatefulWidget {
  const OfflineMapsScreen({super.key, this.store});

  /// Test için; varsayılan [OfflineMapStore.instance].
  final OfflineMapStore? store;

  @override
  State<OfflineMapsScreen> createState() => _OfflineMapsScreenState();
}

class _OfflineMapsScreenState extends State<OfflineMapsScreen> {
  late final OfflineMapStore _store = widget.store ?? OfflineMapStore.instance;
  List<OfflineMapPack> _packs = const [];
  bool _loading = true;
  bool _manifestFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _manifestFailed = false;
    });
    try {
      await _store.init();
      final packs = await _store.fetchManifest();
      if (!mounted) return;
      setState(() => _packs = packs);
    } catch (e) {
      debugPrint('Çevrimdışı harita manifesti: $e');
      if (mounted) setState(() => _manifestFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _errorText(Object e) {
    final l = context.l10n;
    if (e is OfflineMapException) {
      switch (e.error) {
        case OfflineMapError.checksum:
          return l.haritaErrChecksum;
        case OfflineMapError.unsafeArchive:
        case OfflineMapError.emptyArchive:
        case OfflineMapError.badUrl:
          return l.haritaErrUnsafe;
        case OfflineMapError.disk:
          return l.haritaErrDisk;
        case OfflineMapError.network:
        case OfflineMapError.manifest:
          return l.haritaErrNetwork;
      }
    }
    return l.haritaErrNetwork;
  }

  Future<void> _download(OfflineMapPack pack) async {
    try {
      await _store.download(pack);
      if (mounted && _store.installedPack(pack.id)?.version == pack.version) {
        GlobalSnackbar.showSuccess(context.l10n.haritaInstalledOk);
      }
    } catch (e) {
      debugPrint('Harita indirme: $e');
      if (mounted) GlobalSnackbar.showError(_errorText(e));
    }
  }

  Future<void> _confirmDelete(String id, String name) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.haritaDeleteTitle),
        content: Text(l.haritaDeleteBody(name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.haritaCancel)),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l.haritaDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.delete(id);
    if (mounted) GlobalSnackbar.showInfo(context.l10n.haritaDeleted);
  }

  static String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(bytes < 10 * 1024 * 1024 ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.haritaTitle)),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final lang = Localizations.localeOf(context).languageCode;
          // Manifestte olmayan ama kurulu paketler de listelenir.
          final extraInstalled = _store.installedPacks.where((i) => !_packs.any((p) => p.id == i.id)).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              InfoCardBox(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const InfoIconBadge(Icons.map_rounded),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(l.haritaIntro,
                          style: const TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.textMuted)),
                    ),
                  ],
                ),
              ),
              SectionHeader(
                title: l.haritaTitle,
                icon: Icons.download_for_offline_rounded,
                trailing: Text(
                  l.haritaTotalUsed('${_mb(_store.totalDiskBytes)} MB'),
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                ),
              ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
              else ...[
                if (_manifestFailed)
                  InfoCardBox(
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off_rounded, color: AppColors.warning),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(l.haritaManifestError,
                              style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.text)),
                        ),
                        TextButton(onPressed: _load, child: Text(l.haritaRetry)),
                      ],
                    ),
                  ),
                if (!_manifestFailed && _packs.isEmpty && extraInstalled.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(l.haritaEmpty, style: const TextStyle(color: AppColors.textMuted)),
                    ),
                  ),
                for (final pack in _packs)
                  _PackCard(
                    key: ValueKey(pack.id),
                    name: pack.localizedName(lang),
                    pack: pack,
                    installed: _store.installedPack(pack.id),
                    download: _store.activeDownloads[pack.id],
                    onDownload: () => _download(pack),
                    onCancel: () => _store.cancel(pack.id),
                    onDelete: () => _confirmDelete(pack.id, pack.localizedName(lang)),
                  ),
                for (final inst in extraInstalled)
                  _PackCard(
                    key: ValueKey('i_${inst.id}'),
                    name: inst.id,
                    pack: null,
                    installed: inst,
                    download: null,
                    onDownload: null,
                    onCancel: null,
                    onDelete: () => _confirmDelete(inst.id, inst.id),
                  ),
              ],
              const SizedBox(height: 8),
              Text(
                l.haritaAttribution,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.4, color: AppColors.textMuted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    super.key,
    required this.name,
    required this.pack,
    required this.installed,
    required this.download,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
  });

  final String name;
  final OfflineMapPack? pack;
  final InstalledMapPack? installed;
  final OfflineMapDownload? download;
  final VoidCallback? onDownload;
  final VoidCallback? onCancel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final busy = download != null;
    final hasUpdate = pack != null && installed != null && pack!.version > installed!.version;

    final String status;
    if (busy) {
      status = download!.installing ? l.haritaStatusInstalling : l.haritaStatusDownloading((download!.progress * 100).round());
    } else if (installed == null) {
      status = l.haritaStatusNone;
    } else if (hasUpdate) {
      status = l.haritaStatusUpdate;
    } else {
      status = l.haritaStatusInstalled;
    }

    final String version;
    if (pack != null && installed != null) {
      version = l.haritaVersionBoth(installed!.version, pack!.version);
    } else if (pack != null) {
      version = l.haritaVersionLatest(pack!.version);
    } else {
      version = l.haritaVersionInstalledOnly(installed!.version);
    }

    final sizeBytes = pack?.bytes ?? installed!.bytes;
    final attribution = pack?.attribution ?? installed!.attribution;

    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const InfoIconBadge(Icons.map_rounded),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text)),
                    const SizedBox(height: 3),
                    Text('${l.haritaSize((sizeBytes / (1024 * 1024)).toStringAsFixed(sizeBytes < 10 * 1024 * 1024 ? 1 : 0))} · $version',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                  ],
                ),
              ),
              InfoChip(status, strong: hasUpdate),
            ],
          ),
          if (busy) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: download!.installing ? null : download!.progress,
                minHeight: 6,
                color: AppColors.primary,
                backgroundColor: AppColors.divider,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(attribution, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
              ),
              if (busy)
                OutlinedButton(onPressed: download!.installing ? null : onCancel, child: Text(l.haritaCancel))
              else ...[
                if (installed != null)
                  TextButton(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    child: Text(l.haritaDelete),
                  ),
                if (pack != null && (installed == null || hasUpdate)) ...[
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: onDownload,
                    icon: Icon(hasUpdate ? Icons.system_update_alt_rounded : Icons.download_rounded, size: 18),
                    label: Text(hasUpdate ? l.haritaUpdate : l.haritaDownload),
                  ),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }
}
