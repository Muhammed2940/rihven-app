import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../data/ezan_sesleri.dart';
import '../services/ezan_ses_deposu.dart';
import '../widgets/ezan_widgets.dart';

/// Müezzin / kurra seçimi: ülkelere göre gruplu liste, ▶ ile dinleme, seçince indirme.
/// Seçilen kimlikle geri döner.
class MuezzinSecScreen extends StatefulWidget {
  const MuezzinSecScreen({super.key, required this.secili, required this.baslik, this.sabahMi = false});

  final String secili;
  final String baslik;

  /// Sabah vakti için açıldıysa sabah ezanları üstte önerilir.
  final bool sabahMi;

  @override
  State<MuezzinSecScreen> createState() => _MuezzinSecScreenState();
}

class _MuezzinSecScreenState extends State<MuezzinSecScreen> {
  final _depo = EzanSesDeposu.instance;
  final _oynatici = AudioPlayer();
  StreamSubscription<PlayerState>? _durumAbone;
  String? _calan;
  bool _yukleniyor = false;
  late String _secili = widget.secili;

  @override
  void initState() {
    super.initState();
    _depo.yukle().then((_) {
      if (mounted) setState(() {});
    });
    _durumAbone = _oynatici.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed && mounted) {
        setState(() => _calan = null);
      }
    });
  }

  @override
  void dispose() {
    _durumAbone?.cancel();
    _oynatici.dispose();
    super.dispose();
  }

  Future<void> _dinle(String id) async {
    if (_calan == id) {
      await _oynatici.stop();
      setState(() => _calan = null);
      return;
    }
    setState(() {
      _calan = id;
      _yukleniyor = true;
    });
    try {
      await _oynatici.stop();
      final yol = await _depo.yol(id);
      final s = ezanSesiBul(id);
      if (yol != null) {
        await _oynatici.setFilePath(yol);
      } else if (s?.url != null) {
        // İndirmeden önce dinleme: akış.
        await _oynatici.setUrl(s!.url!);
      } else {
        throw StateError('ses yok');
      }
      if (!mounted || _calan != id) return;
      setState(() => _yukleniyor = false);
      await _oynatici.play();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _calan = null;
        _yukleniyor = false;
      });
      GlobalSnackbar.showError(context.l10n.ezanAlarmPreviewFailed);
    }
  }

  Future<void> _sec(String id) async {
    final s = ezanSesiBul(id);
    if (s != null && !_depo.hazirMi(id)) {
      try {
        await _depo.indir(s);
      } catch (_) {
        if (mounted) GlobalSnackbar.showError(context.l10n.ezanAlarmDownloadFailed);
        return;
      }
    }
    if (!mounted) return;
    setState(() => _secili = id);
    await _oynatici.stop();
    if (mounted) Navigator.of(context).pop(id);
  }

  Future<void> _sil(String id) async {
    if (_calan == id) await _oynatici.stop();
    await _depo.sil(id);
    if (mounted) setState(() {});
  }

  Future<void> _cihazdanEkle() async {
    try {
      final o = await _depo.cihazdanEkle();
      if (o != null && mounted) await _sec(o.id);
    } catch (_) {
      if (mounted) GlobalSnackbar.showError(context.l10n.ezanAlarmPreviewFailed);
    }
  }

  String _grupAdi(EzanUlke u) {
    final l = context.l10n;
    return switch (u) {
      EzanUlke.turkiye => l.ezanAlarmGroupTurkiye,
      EzanUlke.mekke => l.ezanAlarmGroupMekke,
      EzanUlke.medine => l.ezanAlarmGroupMedine,
      EzanUlke.suudi => l.ezanAlarmGroupSuudi,
      EzanUlke.misir => l.ezanAlarmGroupMisir,
      EzanUlke.yemen => l.ezanAlarmGroupYemen,
      EzanUlke.kuveyt => l.ezanAlarmGroupKuveyt,
      EzanUlke.kudus => l.ezanAlarmGroupKudus,
    };
  }

  static String _mb(int kb) => (kb / 1024).toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(widget.baslik)),
      body: ValueListenableBuilder<Map<String, double>>(
        valueListenable: _depo.indirilenler,
        builder: (context, inen, _) => ValueListenableBuilder<List<OzelEzanSesi>>(
          valueListenable: _depo.ozeller,
          builder: (context, ozeller, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              EzanNot(icon: Icons.info_outline_rounded, text: l.ezanAlarmVoiceNote),
              if (widget.sabahMi) ...[
                const SizedBox(height: 8),
                EzanNot(icon: Icons.wb_twilight_rounded, text: l.ezanAlarmFajrHint),
              ],
              const SizedBox(height: 14),
              for (final u in EzanUlke.values) ...[
                EzanBaslik(_grupAdi(u), u == EzanUlke.turkiye ? Icons.flag_rounded : Icons.mosque_rounded),
                EzanKart(
                  child: Column(
                    children: [
                      for (final (i, s) in (kEzanSesleri.where((x) => x.ulke == u).toList()
                                ..sort((a, b) => widget.sabahMi ? (b.sabah ? 1 : 0) - (a.sabah ? 1 : 0) : 0))
                              .indexed) ...[
                        if (i > 0) const Divider(height: 1, indent: 60, endIndent: 14),
                        _satir(s, inen[s.id]),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              EzanBaslik(l.ezanAlarmGroupOwn, Icons.library_music_rounded),
              EzanKart(
                child: Column(
                  children: [
                    for (final o in ozeller) ...[
                      _ozelSatir(o),
                      const Divider(height: 1, indent: 60, endIndent: 14),
                    ],
                    ListTile(
                      leading: const EzanRozet(Icons.add_rounded, size: 36),
                      title: Text(
                        l.ezanAlarmAddOwn,
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text),
                      ),
                      subtitle: Text(l.ezanAlarmAddOwnSub, style: const TextStyle(fontSize: 12.5)),
                      onTap: _cihazdanEkle,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l.ezanAlarmVoiceSource,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _oynatDugmesi(String id) {
    final calan = _calan == id;
    return IconButton(
      tooltip: context.l10n.ezanAlarmTest,
      onPressed: () => _dinle(id),
      icon: calan && _yukleniyor
          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))
          : Icon(
              calan ? Icons.stop_circle_rounded : Icons.play_circle_fill_rounded,
              size: 32,
              color: calan ? AppColors.bordo : AppColors.primary,
            ),
    );
  }

  Widget _secimIsareti(bool secili) => Icon(
    secili ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
    color: secili ? AppColors.primary : AppColors.textMuted,
  );

  Widget _satir(EzanSesi s, double? ilerleme) {
    final l = context.l10n;
    final hazir = _depo.hazirMi(s.id);
    final secili = _secili == s.id;
    return InkWell(
      onTap: ilerleme != null ? null : () => _sec(s.id),
      onLongPress: hazir && !s.gomulu ? () => _sil(s.id) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            SizedBox(width: 36, child: _secimIsareti(secili)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.ad,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: secili ? AppColors.primary : AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${s.unvan} · ${s.sureEtiketi}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (s.sabah) EzanEtiket(l.ezanAlarmFajrBadge, renk: AppColors.primary, zemin: AppColors.mint),
                      if (s.gomulu)
                        EzanEtiket(l.ezanAlarmBuiltIn)
                      else if (hazir)
                        EzanEtiket(l.ezanAlarmDownloaded, renk: AppColors.success, zemin: AppColors.mint)
                      else
                        EzanEtiket(l.ezanAlarmSize(_mb(s.boyutKb)), renk: AppColors.textMuted, zemin: AppColors.background),
                    ],
                  ),
                  if (ilerleme != null) ...[
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: ilerleme > 0 ? ilerleme : null,
                      minHeight: 3,
                      color: AppColors.primary,
                      backgroundColor: AppColors.mint,
                    ),
                  ],
                ],
              ),
            ),
            if (hazir && !s.gomulu)
              IconButton(
                tooltip: l.ezanAlarmDelete,
                onPressed: () => _sil(s.id),
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.textMuted, size: 20),
              ),
            _oynatDugmesi(s.id),
          ],
        ),
      ),
    );
  }

  Widget _ozelSatir(OzelEzanSesi o) {
    final l = context.l10n;
    final secili = _secili == o.id;
    return InkWell(
      onTap: () => _sec(o.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            SizedBox(width: 36, child: _secimIsareti(secili)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                o.ad,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: secili ? AppColors.primary : AppColors.text,
                ),
              ),
            ),
            IconButton(
              tooltip: l.ezanAlarmDelete,
              onPressed: () => _sil(o.id),
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.textMuted, size: 20),
            ),
            _oynatDugmesi(o.id),
          ],
        ),
      ),
    );
  }
}
