import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../common/services/silme_talebi_service.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/firestore_utils.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../admin/widgets/no_access_screen.dart';
import '../shared/audit_log.dart';
import '../shared/cc_widgets.dart';

/// Kontrol Merkezi › Hesap Silme Talepleri (App Store 5.1.1(v)). Acenteye bağlı kullanıcıların
/// uygulamadan açtığı talepler. Hesap Kullanıcılar ekranından silinir, sonra talep kapatılır.
/// Süper admin, genel yönetici ve destek görür.
class CcDeletionRequestsScreen extends StatefulWidget {
  const CcDeletionRequestsScreen({super.key});

  @override
  State<CcDeletionRequestsScreen> createState() => _CcDeletionRequestsScreenState();
}

class _CcDeletionRequestsScreenState extends State<CcDeletionRequestsScreen> {
  Future<List<Map<String, dynamic>>>? _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() { _future = SilmeTalebiService.instance.liste(); });

  Future<void> _kapat(String uid) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.ccModerDelReqCloseTitle),
        content: Text(l.ccModerDelReqCloseBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.ccModerDelReqClose)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await SilmeTalebiService.instance.kapat(uid);
      GlobalSnackbar.showSuccess(l.ccModerDelReqClosed);
      if (mounted) _reload();
    } catch (e) {
      debugPrint('CcDeletionRequestsScreen: $e');
      GlobalSnackbar.showError(l.ccModerDeleteError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Worker ile hesabı ve verileri siler, sonra talebi kapatır. Geri alınamaz: onay ister.
  Future<void> _sil(String uid, String name) async {
    final l = context.l10n;
    final me = context.read<AppStateProvider>().currentUser;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.ccModerDelReqDelete),
        content: Text(l.adminUserDeleteConfirm(name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CcColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.ccModerDelReqDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await SilmeTalebiService.instance.hesabiSilVeKapat(uid);
      AuditLog.write(action: AuditAction.userDelete, actor: me, targetType: 'user', targetId: uid, targetName: '');
      GlobalSnackbar.showSuccess(l.adminUserDeleted);
      if (mounted) _reload();
    } catch (e) {
      debugPrint('CcDeletionRequestsScreen: $e');
      GlobalSnackbar.showError(l.adminUserDeleteFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final u = context.watch<AppStateProvider>().currentUser;
    if (u == null || !(u.isSuperAdmin || u.isGlobalAdmin || u.isSupport)) {
      return NoAccessScreen(title: l.ccModerDelReqTitle);
    }
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) => CcPage(
        title: l.ccModerDelReqTitle,
        subtitle: l.ccModerDelReqSubtitle,
        actions: [IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _reload)],
        onRefresh: () async {
          _reload();
          await _future;
        },
        body: [
          CcAsync<List<Map<String, dynamic>>>(
            snapshot: snap.connectionState == ConnectionState.waiting ? const AsyncSnapshot.waiting() : snap,
            errorText: l.ccModerLoadError,
            builder: (list) {
              if (list.isEmpty) return CcEmpty(icon: Icons.inbox_outlined, message: l.ccModerDelReqEmpty);
              return Column(
                children: [
                  for (final r in list)
                    CcPanel(
                      child: Row(
                        children: [
                          const Icon(Icons.person_remove_outlined, color: CcColors.danger),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${r['user_name'] ?? ''}',
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: CcColors.ink)),
                                Text(
                                  [
                                    if ((r['login_id'] ?? '').toString().isNotEmpty) 'ID ${r['login_id']}',
                                    '${r['user_type'] ?? ''}',
                                    if ((r['agency_id'] ?? '').toString().isNotEmpty) '${r['agency_id']}',
                                    if (toDateTime(r['created_at']) case final d?) CcFmt.date(d),
                                  ].join('  •  '),
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (u.isGlobalAdmin && SilmeTalebiService.instance.hesapSilinebilir)
                                TextButton(
                                  style: TextButton.styleFrom(foregroundColor: CcColors.danger),
                                  onPressed: _busy ? null : () => _sil(r['id'] as String, '${r['user_name'] ?? ''}'),
                                  child: Text(l.ccModerDelReqDelete),
                                ),
                              TextButton(
                                onPressed: _busy ? null : () => _kapat(r['id'] as String),
                                child: Text(l.ccModerDelReqClose),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
