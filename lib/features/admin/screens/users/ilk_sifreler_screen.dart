import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../common/services/ilk_sifre_service.dart';
import '../../../../core/providers/app_state_provider.dart';
import '../../../../core/providers/locale_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/global_snackbar.dart';
import '../../../control_center/shared/cc_widgets.dart';
import '../../utils/admin_helpers.dart';
import '../../widgets/no_access_screen.dart';

/// İlk Şifreler (yalnız kendi sunucumuzda). Taşıma sonrası (`bin/pin_uret.php`) ya da hesap
/// açma/yenileme sonrası üretilen PIN/şifreler: acente admini kendi misafir ve rehberlerininkini,
/// merkez hepsini görür, kişiye iletir ve listeden kaldırır.
class IlkSifrelerScreen extends StatefulWidget {
  const IlkSifrelerScreen({super.key, this.service});

  final IlkSifreService? service;

  @override
  State<IlkSifrelerScreen> createState() => _IlkSifrelerScreenState();
}

class _IlkSifrelerScreenState extends State<IlkSifrelerScreen> {
  IlkSifreService get _svc => widget.service ?? IlkSifreService.instance;
  Future<List<IlkSifre>>? _future;
  final _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() { _future = _svc.liste(); });

  Future<void> _kopyala(IlkSifre s) async {
    final l = context.l10n;
    await Clipboard.setData(ClipboardData(text: l.ilkSifreCopyText(s.loginId, s.secret)));
    GlobalSnackbar.showSuccess(l.ilkSifreCopied);
  }

  Future<void> _kaldir(IlkSifre s) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.ilkSifreDoneTitle),
        content: Text(l.ilkSifreDoneBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.ilkSifreDone)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add(s.uid));
    try {
      await _svc.kaldir(s.uid);
      GlobalSnackbar.showSuccess(l.ilkSifreRemoved);
      if (mounted) _reload();
    } catch (e) {
      debugPrint('IlkSifrelerScreen: $e');
      GlobalSnackbar.showError(l.ilkSifreRemoveError);
    } finally {
      if (mounted) setState(() => _busy.remove(s.uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final u = context.watch<AppStateProvider>().currentUser;
    if (u == null || !(u.isAgencyAdmin || u.isSuperAdmin || u.isGlobalAdmin || u.isSupport)) {
      return NoAccessScreen(title: l.ilkSifreMenu);
    }
    return FutureBuilder<List<IlkSifre>>(
      future: _future,
      builder: (context, snap) => CcPage(
        title: l.ilkSifreMenu,
        subtitle: l.ilkSifreInfo,
        actions: [IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _reload)],
        onRefresh: () async {
          _reload();
          await _future;
        },
        body: [
          CcAsync<List<IlkSifre>>(
            snapshot: snap.connectionState == ConnectionState.waiting ? const AsyncSnapshot.waiting() : snap,
            errorText: l.ilkSifreLoadError,
            builder: (list) {
              if (list.isEmpty) return CcEmpty(icon: Icons.key_off_rounded, message: l.ilkSifreEmpty);
              return Column(
                children: [
                  for (final s in list)
                    CcPanel(
                      child: Row(
                        children: [
                          const Icon(Icons.key_rounded, color: CcColors.gold),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.userName,
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: CcColors.ink)),
                                Text(
                                  'ID ${s.loginId}  •  ${userTypeLabel(context, s.userType)}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                ),
                                const SizedBox(height: 4),
                                SelectableText(
                                  s.secret,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 2,
                                    color: CcColors.deep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: l.ilkSifreCopy,
                            icon: const Icon(Icons.copy_rounded),
                            onPressed: () => _kopyala(s),
                          ),
                          TextButton(
                            onPressed: _busy.contains(s.uid) ? null : () => _kaldir(s),
                            child: Text(l.ilkSifreDone),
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
