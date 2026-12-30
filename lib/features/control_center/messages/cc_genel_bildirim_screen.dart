import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../admin/widgets/no_access_screen.dart';
import '../../home/data/genel_bildirim.dart';
import '../shared/cc_widgets.dart';

/// Kontrol Merkezi › Genel Bildirim: uygulamayı kullanan HERKESE (acenteli, bireysel, girişsiz)
/// giden bildirim — güncelleme, değişiklik, bakım, duyuru. Acente duyurularından ayrı kayıt
/// (`genel_bildirimler`); kullanıcı ikisini aynı Bildirimler sayfasında görür. Yalnız süper admin.
class CcGenelBildirimScreen extends StatefulWidget {
  const CcGenelBildirimScreen({super.key});

  @override
  State<CcGenelBildirimScreen> createState() => _CcGenelBildirimScreenState();
}

class _CcGenelBildirimScreenState extends State<CcGenelBildirimScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  GenelBildirimTuru _tur = GenelBildirimTuru.duyuru;
  bool _sending = false;
  late Future<List<GenelBildirim>> _gecmis = GenelBildirimBackend.instance.son();

  @override
  void initState() {
    super.initState();
    _title.addListener(_yenile);
    _body.addListener(_yenile);
  }

  void _yenile() => setState(() {});

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _gecmis = GenelBildirimBackend.instance.son());
    await _gecmis.catchError((_) => <GenelBildirim>[]);
  }

  (IconData, String) _turBilgi(BuildContext context, GenelBildirimTuru t) {
    final l = context.l10n;
    return switch (t) {
      GenelBildirimTuru.duyuru => (Icons.campaign_rounded, l.genelBildirimTurDuyuru),
      GenelBildirimTuru.guncelleme => (Icons.system_update_rounded, l.genelBildirimTurGuncelleme),
      GenelBildirimTuru.degisiklik => (Icons.auto_awesome_rounded, l.genelBildirimTurDegisiklik),
      GenelBildirimTuru.bakim => (Icons.build_circle_rounded, l.genelBildirimTurBakim),
    };
  }

  /// Tür seçilince başlık boşsa hazır başlık ve metin önerilir.
  void _turSec(GenelBildirimTuru t) {
    final l = context.l10n;
    setState(() => _tur = t);
    if (_title.text.trim().isNotEmpty || _body.text.trim().isNotEmpty) return;
    final (baslik, metin) = switch (t) {
      GenelBildirimTuru.duyuru => ('', ''),
      GenelBildirimTuru.guncelleme => (l.genelBildirimTplGuncellemeTitle, l.genelBildirimTplGuncellemeBody),
      GenelBildirimTuru.degisiklik => (l.genelBildirimTplDegisiklikTitle, l.genelBildirimTplDegisiklikBody),
      GenelBildirimTuru.bakim => (l.genelBildirimTplBakimTitle, l.genelBildirimTplBakimBody),
    };
    _title.text = baslik;
    _body.text = metin;
  }

  Future<void> _gonder() async {
    final l = context.l10n;
    final title = _title.text.trim(), body = _body.text.trim();
    if (title.isEmpty || body.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.genelBildirimConfirmTitle),
        content: Text(l.genelBildirimConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.genelBildirimSend)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sending = true);
    try {
      final push = await GenelBildirimBackend.instance.gonder(title: title, message: body, tur: _tur);
      _title.clear();
      _body.clear();
      GlobalSnackbar.showSuccess(push ? l.genelBildirimSent : l.genelBildirimSentNoPush);
      await _reload();
    } catch (e) {
      GlobalSnackbar.showError(l.genelBildirimSendError);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sil(GenelBildirim b) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.genelBildirimDeleteTitle),
        content: Text(b.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await GenelBildirimBackend.instance.sil(b.id);
      await _reload();
    } catch (_) {
      GlobalSnackbar.showError(l.genelBildirimSendError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final user = context.watch<AppStateProvider>().currentUser;
    if (user == null || !user.isSuperAdmin) return NoAccessScreen(title: l.genelBildirimTitle);
    final hazir = _title.text.trim().isNotEmpty && _body.text.trim().isNotEmpty && !_sending;
    return CcPage(
      title: l.genelBildirimTitle,
      subtitle: l.genelBildirimSubtitle,
      onRefresh: _reload,
      body: [
        CcSection(
          title: l.genelBildirimNew,
          child: CcPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in GenelBildirimTuru.values)
                      ChoiceChip(
                        avatar: Icon(_turBilgi(context, t).$1, size: 18),
                        label: Text(_turBilgi(context, t).$2),
                        selected: _tur == t,
                        onSelected: (_) => _turSec(t),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _title,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: l.genelBildirimFieldTitle),
                ),
                TextField(
                  controller: _body,
                  maxLength: 600,
                  minLines: 3,
                  maxLines: 8,
                  decoration: InputDecoration(labelText: l.genelBildirimFieldBody),
                ),
                const SizedBox(height: 4),
                Text(l.genelBildirimAudienceNote, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: hazir ? _gonder : null,
                  icon: _sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_rounded),
                  label: Text(l.genelBildirimSend),
                ),
              ],
            ),
          ),
        ),
        CcSection(
          title: l.genelBildirimHistory,
          child: FutureBuilder<List<GenelBildirim>>(
            future: _gecmis,
            builder: (context, snap) => CcAsync<List<GenelBildirim>>(
              snapshot: snap,
              errorText: l.homeNotificationsLoadError,
              builder: (list) => list.isEmpty
                  ? CcEmpty(icon: Icons.notifications_none_rounded, message: l.homeNoNotifications)
                  : Column(
                      children: [
                        for (final b in list)
                          CcPanel(
                            padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                            child: Row(
                              children: [
                                Icon(_turBilgi(context, b.tur).$1, color: CcColors.mid),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(b.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text(b.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                                      if (b.createdAt != null)
                                        Text(
                                          DateFormat('d MMM y, HH:mm').format(b.createdAt!.toLocal()),
                                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: l.commonDelete,
                                  icon: const Icon(Icons.delete_outline_rounded),
                                  onPressed: () => _sil(b),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
