import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../services/ceviri_motoru.dart';

/// Offline Merkezi (şartname §11): internetsiz kullanım için paketlerin durumu.
/// Çeviri paketleri ML Kit model yöneticisiyle indirilir/silinir; diğer içerikler uygulamanın içindedir.
class OfflineMerkeziScreen extends StatefulWidget {
  const OfflineMerkeziScreen({super.key});

  @override
  State<OfflineMerkeziScreen> createState() => _OfflineMerkeziScreenState();
}

class _OfflineMerkeziScreenState extends State<OfflineMerkeziScreen> {
  static const _diller = ['tr', 'ar', 'en'];
  final Map<String, bool?> _durum = {};
  final Set<String> _isleniyor = {};

  @override
  void initState() {
    super.initState();
    _yenile();
  }

  Future<void> _yenile() async {
    for (final d in _diller) {
      final v = await CeviriMotoru.instance.modelVarMi(d);
      if (mounted) setState(() => _durum[d] = v);
    }
  }

  Future<void> _indir(String d) async {
    setState(() => _isleniyor.add(d));
    try {
      await CeviriMotoru.instance.hazirla(d, d == 'en' ? 'tr' : 'en');
    } catch (_) {
      GlobalSnackbar.showError(l10n.tercumanDownloadFailed);
    }
    await _yenile();
    if (mounted) setState(() => _isleniyor.remove(d));
  }

  Future<void> _sil(String d) async {
    setState(() => _isleniyor.add(d));
    try {
      await CeviriMotoru.instance.kapat();
      await CeviriMotoru.instance.modeliSil(d);
    } catch (_) {}
    await _yenile();
    if (mounted) setState(() => _isleniyor.remove(d));
  }

  String _ad(String d) => switch (d) {
        'ar' => context.l10n.tercumanLangAr,
        'en' => context.l10n.tercumanLangEn,
        _ => context.l10n.tercumanLangTr,
      };

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(t.offlineTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          InfoSectionLabel(t.offlineTranslation, icon: Icons.translate_rounded),
          for (final d in _diller) _paket(d),
          InfoSectionLabel(t.offlineBuiltIn, icon: Icons.inventory_2_rounded),
          for (final (ikon, ad) in [
            (Icons.menu_book_rounded, t.homeQuickQuran),
            (Icons.auto_awesome_rounded, t.esmaTitle),
            (Icons.format_quote_rounded, t.tercumanPhrases),
            (Icons.volunteer_activism_rounded, t.homeDuasTitle),
            (Icons.calendar_month_rounded, t.hicriTitle),
            (Icons.manage_search_rounded, t.ayetAraTitle),
          ])
            InfoCardBox(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  InfoIconBadge(ikon, size: 38),
                  const SizedBox(width: 12),
                  Expanded(child: Text(ad, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.text))),
                  _rozet(t.offlineReady, true),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _paket(String d) {
    final t = context.l10n;
    final var_ = _durum[d];
    final mesgul = _isleniyor.contains(d);
    return InfoCardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Row(
        children: [
          const InfoIconBadge(Icons.language_rounded, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_ad(d), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                Text('~30 MB', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ),
          if (var_ == null || mesgul)
            const Padding(
              padding: EdgeInsets.all(10),
              child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else if (var_) ...[
            _rozet(t.offlineReady, true),
            IconButton(
              tooltip: t.offlineDelete,
              onPressed: () => _sil(d),
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.bordo),
            ),
          ] else
            TextButton.icon(
              onPressed: () => _indir(d),
              icon: const Icon(Icons.download_rounded),
              label: Text(t.tercumanDownload),
            ),
        ],
      ),
    );
  }

  Widget _rozet(String metin, bool iyi) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: iyi ? AppColors.primaryLight : AppColors.goldSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(metin,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: iyi ? AppColors.primary : AppColors.goldDark)),
      );
}
