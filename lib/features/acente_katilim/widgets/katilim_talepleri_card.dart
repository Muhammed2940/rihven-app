import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../data/acente_katilim_service.dart';

/// Acente admini paneli: acenteye katılım kodu ve bekleyen katılım talepleri (onayla / reddet).
/// Onaylanan bireysel kullanıcıya sefer/otel/oda Kullanıcılar ekranından atanır.
class KatilimTalepleriCard extends StatefulWidget {
  final String agencyId;
  const KatilimTalepleriCard({super.key, required this.agencyId});

  @override
  State<KatilimTalepleriCard> createState() => _KatilimTalepleriCardState();
}

class _KatilimTalepleriCardState extends State<KatilimTalepleriCard> {
  final _svc = AcenteKatilimService.instance;
  late final Stream<List<KatilimTalebi>> _talepler = _svc.bekleyenler(widget.agencyId);
  String? _kod;
  bool _kodYukleniyor = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _svc.acenteKodu(widget.agencyId).then((k) {
      if (mounted) setState(() => (_kod = k, _kodYukleniyor = false));
    }).catchError((Object e) {
      debugPrint('Katılım kodu okunamadı: $e');
      if (mounted) setState(() => _kodYukleniyor = false);
    });
  }

  Future<String> _acenteAdi() async {
    try {
      final d = await FirebaseFirestore.instance.collection('agencies').doc(widget.agencyId).get();
      final n = (d.data()?['name'] as String?)?.trim() ?? '';
      if (n.isNotEmpty) return n;
    } catch (_) {}
    return widget.agencyId;
  }

  Future<void> _kodUret() async {
    final l = context.l10n;
    if (_kod != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(l.katilimNewCodeTitle),
          content: Text(l.katilimNewCodeBody),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.commonCancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.katilimNewCode)),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final kod = await _svc.kodOlustur(widget.agencyId, await _acenteAdi());
      if (mounted) setState(() => _kod = kod);
    } catch (e) {
      debugPrint('Katılım kodu üretilemedi: $e');
      GlobalSnackbar.showError(l.katilimFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onayla(KatilimTalebi t) async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      await _svc.onayla(t, widget.agencyId);
      GlobalSnackbar.showSuccess(l.katilimApprovedAdmin(t.userName));
    } catch (e) {
      debugPrint('Katılım onayı: $e');
      GlobalSnackbar.showError(l.katilimFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reddet(KatilimTalebi t) async {
    setState(() => _busy = true);
    try {
      await _svc.reddet(t.uid);
    } catch (e) {
      debugPrint('Katılım reddi: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.group_add_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l.katilimAdminTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.text)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(l.katilimAdminBody, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.35)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _kodYukleniyor
                        ? const LinearProgressIndicator(minHeight: 2)
                        : SelectableText(
                            _kod ?? l.katilimNoCode,
                            style: TextStyle(
                              fontSize: _kod == null ? 13 : 22,
                              letterSpacing: _kod == null ? 0 : 6,
                              fontWeight: FontWeight.w800,
                              color: AppColors.text,
                            ),
                          ),
                  ),
                ),
                if (_kod != null)
                  IconButton(
                    tooltip: l.katilimCopy,
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _kod!));
                      GlobalSnackbar.showInfo(l.katilimCopied);
                    },
                  ),
                IconButton(
                  tooltip: _kod == null ? l.katilimCreateCode : l.katilimNewCode,
                  icon: Icon(_kod == null ? Icons.add_circle_outline : Icons.refresh_rounded),
                  onPressed: _busy ? null : _kodUret,
                ),
              ],
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<KatilimTalebi>>(
              stream: _talepler,
              builder: (context, snap) {
                final list = snap.data ?? const <KatilimTalebi>[];
                if (list.isEmpty) {
                  return Text(l.katilimNoRequests, style: const TextStyle(color: AppColors.textMuted));
                }
                return Column(
                  children: [
                    for (final t in list)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.primaryLight,
                              child: Icon(Icons.person_rounded, color: AppColors.primary, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.userName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  if (t.email.isNotEmpty)
                                    Text(t.email, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l.katilimReject,
                              onPressed: _busy ? null : () => _reddet(t),
                              icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                            ),
                            FilledButton(
                              onPressed: _busy ? null : () => _onayla(t),
                              child: Text(l.katilimApprove),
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
      ),
    );
  }
}
