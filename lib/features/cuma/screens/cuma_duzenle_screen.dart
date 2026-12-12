import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../models/cuma_bilgisi.dart';
import '../services/cuma_service.dart';

/// Süper admin: haftalık Cuma bilgisini (imam, hutbe) Mekke ve Medine için girer.
class CumaDuzenleScreen extends StatelessWidget {
  const CumaDuzenleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t.cumaEditTitle),
          bottom: TabBar(
            labelColor: AppColors.surface,
            unselectedLabelColor: AppColors.mint,
            indicatorColor: AppColors.accent,
            indicatorWeight: 3,
            dividerColor: Colors.transparent,
            tabs: [Tab(text: t.commonMecca), Tab(text: t.commonMedina)],
          ),
        ),
        body: StreamBuilder<CumaBilgisi>(
          stream: CumaService.izle(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [for (final s in CumaSehir.values) _Form(sehir: s, ilk: snap.data!.of(s))],
            );
          },
        ),
      ),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.sehir, required this.ilk});

  final CumaSehir sehir;
  final CumaSehirBilgisi ilk;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> with AutomaticKeepAliveClientMixin {
  late DateTime _tarih;
  late final _imam = TextEditingController(text: widget.ilk.imam);
  late final _imamAr = TextEditingController(text: widget.ilk.imamAr);
  late final _baslik = TextEditingController(text: widget.ilk.hutbeBaslik);
  late final _ozet = TextEditingController(text: widget.ilk.hutbeOzet);
  late final _url = TextEditingController(text: widget.ilk.hutbeUrl);
  bool _kaydediliyor = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Eski kayıt düzenlenirken tarih bu haftanın Cuma'sına çekilir.
    final kayitli = cumaTarihi(widget.ilk.tarih);
    _tarih = (kayitli == null || widget.ilk.eski) ? buCuma() : kayitli;
  }

  @override
  void dispose() {
    for (final c in [_imam, _imamAr, _baslik, _ozet, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _tarihSec() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _tarih,
      firstDate: DateTime(2025),
      lastDate: DateTime(2035),
      selectableDayPredicate: (d) => d.weekday == DateTime.friday,
    );
    if (d != null) setState(() => _tarih = d);
  }

  Future<void> _kaydet() async {
    final t = context.l10n;
    setState(() => _kaydediliyor = true);
    try {
      await CumaService.kaydet(
        widget.sehir,
        CumaSehirBilgisi(
          tarih: cumaAnahtari(_tarih),
          imam: _imam.text.trim(),
          imamAr: _imamAr.text.trim(),
          hutbeBaslik: _baslik.text.trim(),
          hutbeOzet: _ozet.text.trim(),
          hutbeUrl: _url.text.trim(),
        ),
      );
      GlobalSnackbar.showSuccess(t.cumaEditSaved);
    } catch (e) {
      GlobalSnackbar.showError(t.cumaEditFailed('$e'));
    } finally {
      if (mounted) setState(() => _kaydediliyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = context.l10n;
    final tarihYazi = DateFormat('d MMMM y, EEEE', Localizations.localeOf(context).toLanguageTag()).format(_tarih);
    InputDecoration dec(String label, IconData icon) => InputDecoration(labelText: label, prefixIcon: Icon(icon));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(t.cumaEditHint, style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.4)),
        const SizedBox(height: 16),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.divider),
          ),
          tileColor: AppColors.surface,
          leading: const Icon(Icons.event_rounded),
          title: Text(t.cumaEditDate, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
          subtitle: Text(tarihYazi,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
          trailing: const Icon(Icons.edit_calendar_rounded),
          onTap: _tarihSec,
        ),
        const SizedBox(height: 14),
        TextField(controller: _imam, decoration: dec(t.cumaEditImam, Icons.person_rounded)),
        const SizedBox(height: 12),
        TextField(
          controller: _imamAr,
          textDirection: TextDirection.rtl,
          decoration: dec(t.cumaEditImamAr, Icons.translate_rounded),
        ),
        const SizedBox(height: 12),
        TextField(controller: _baslik, decoration: dec(t.cumaEditSermonTitle, Icons.title_rounded)),
        const SizedBox(height: 12),
        TextField(
          controller: _ozet,
          minLines: 4,
          maxLines: 10,
          decoration: dec(t.cumaEditSermonSummary, Icons.notes_rounded).copyWith(alignLabelWithHint: true),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: dec(t.cumaEditSermonUrl, Icons.link_rounded),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: _kaydediliyor ? null : _kaydet,
          icon: _kaydediliyor
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save_rounded),
          label: Text(t.cumaEditSave),
        ),
      ],
    );
  }
}
