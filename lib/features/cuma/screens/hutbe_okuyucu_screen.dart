import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../tercuman/services/ceviri_motoru.dart';
import '../models/cuma_bilgisi.dart';
import '../models/haremeyn_program.dart';

/// Hutbenin tamamı uygulamanın içinde, okunaklı düzende. Kaynak metin İngilizce; kullanıcının
/// dili Türkçe/Arapça ise cihazda otomatik çevrilir (ML Kit) ve çeviri cihazda saklanır.
class HutbeOkuyucuScreen extends StatefulWidget {
  const HutbeOkuyucuScreen({super.key, required this.hutbe});

  final CumaHutbesi hutbe;

  static Future<void> ac(BuildContext context, CumaHutbesi h) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => HutbeOkuyucuScreen(hutbe: h)));

  @override
  State<HutbeOkuyucuScreen> createState() => _HutbeOkuyucuScreenState();
}

enum _Durum { orijinal, paketYok, indiriliyor, cevriliyor, cevrildi, hata }

class _HutbeOkuyucuScreenState extends State<HutbeOkuyucuScreen> {
  static const _yaziKey = 'hutbe_yazi_olcek';

  late final String _hedef = localeProvider.locale.languageCode;
  _Durum _durum = _Durum.orijinal;
  bool _ceviriGoster = true;
  String? _ceviriBaslik;
  List<String>? _ceviri;
  bool _cihazda = false; // çeviride ML Kit kullanıldı mı (Google atfı)
  int _ilerleme = 0;
  double _olcek = 1.0;

  bool get _ceviriGerekli => _hedef != 'en';

  // v2 önbelleği: {b: başlık, k: bloklar, c: ML Kit kullanıldı mı}. `c` olmayan eski kayıtlarda atıf gösterilmez.
  String get _cacheKey => 'hutbe_ceviri_v2_${widget.hutbe.link.hashCode}_$_hedef';

  @override
  void initState() {
    super.initState();
    _olcekOku();
    if (_ceviriGerekli) _baslat();
  }

  Future<void> _olcekOku() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getDouble(_yaziKey);
      if (v != null && mounted) setState(() => _olcek = v);
    } catch (_) {}
  }

  Future<void> _olcekDegistir(double fark) async {
    setState(() => _olcek = (_olcek + fark).clamp(0.85, 1.6));
    try {
      final p = await SharedPreferences.getInstance();
      await p.setDouble(_yaziKey, _olcek);
    } catch (_) {}
  }

  Future<void> _baslat() async {
    // 1) Daha önce çevrildiyse cihazdan.
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_cacheKey);
      if (s != null) {
        final j = jsonDecode(s) as Map<String, dynamic>;
        if (!mounted) return;
        setState(() {
          _ceviriBaslik = j['b'] as String?;
          _ceviri = (j['k'] as List).cast<String>();
          _cihazda = j['c'] == true;
          _durum = _Durum.cevrildi;
        });
        return;
      }
    } catch (_) {}
    // 2) Çevir (CeviriMotoru: varsa sunucu, yoksa cihaz modeli; model yoksa paketi indir).
    await _cevir();
  }

  Future<void> _indirVeCevir() async {
    setState(() => _durum = _Durum.indiriliyor);
    try {
      await CeviriMotoru.instance.hazirla('en', _hedef);
      await _cevir(paketDene: false);
    } catch (_) {
      if (mounted) setState(() => _durum = _Durum.hata);
    }
  }

  Future<void> _cevir({bool paketDene = true}) async {
    final h = widget.hutbe;
    setState(() {
      _durum = _Durum.cevriliyor;
      _ilerleme = 0;
      _ceviri = [];
      _cihazda = false;
    });
    try {
      final m = CeviriMotoru.instance;
      final ilk = await m.cevirAyrintili(h.baslik, 'en', _hedef, dini: true);
      final baslik = ilk.metin;
      var cihazda = ilk.kaynak == CeviriKaynagi.cihaz;
      if (mounted) {
        setState(() {
          _ceviriBaslik = baslik;
          _cihazda = cihazda;
        });
      }
      final sonuc = <String>[];
      for (final b in h.bloklar) {
        final blok = await m.cevirAyrintili(b.metin, 'en', _hedef, dini: true);
        sonuc.add(blok.metin);
        cihazda |= blok.kaynak == CeviriKaynagi.cihaz;
        if (!mounted) return;
        setState(() {
          _cihazda = cihazda;
          _ceviri = List.of(sonuc);
          _ilerleme = sonuc.length;
        });
      }
      setState(() => _durum = _Durum.cevrildi);
      final p = await SharedPreferences.getInstance();
      await p.setString(_cacheKey, jsonEncode({'b': baslik, 'k': sonuc, 'c': cihazda}));
    } on CeviriPaketiYok {
      // İnternet yok ve cihaz modeli yok: paketi indirip tekrar dene (internet gelince).
      if (paketDene && mounted) {
        await _indirVeCevir();
      } else if (mounted) {
        setState(() => _durum = _Durum.hata);
      }
    } catch (_) {
      if (mounted) setState(() => _durum = _Durum.hata);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final h = widget.hutbe;
    final ceviriVar = _ceviriGerekli && _ceviriGoster && (_ceviri?.isNotEmpty ?? false);
    final baslik = (ceviriVar && _ceviriBaslik != null) ? _ceviriBaslik! : h.baslik;
    final dil = Localizations.localeOf(context).toLanguageTag();
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text(t.cumaSermonLabel),
        actions: [
          IconButton(tooltip: t.hutbeSmaller, onPressed: () => _olcekDegistir(-0.1), icon: const Icon(Icons.text_decrease_rounded)),
          IconButton(tooltip: t.hutbeLarger, onPressed: () => _olcekDegistir(0.1), icon: const Icon(Icons.text_increase_rounded)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          Text(
            '${h.sehir == CumaSehir.mekke ? t.cumaMosqueMecca : t.cumaMosqueMedina} · ${DateFormat('d MMMM y', dil).format(h.tarih)}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.goldDark),
          ),
          const SizedBox(height: 8),
          Text(baslik,
              style: TextStyle(fontSize: 22 * _olcek, fontWeight: FontWeight.w800, height: 1.3, color: AppColors.paperInk)),
          if (h.hatip.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.record_voice_over_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(h.hatip,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.primary)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Container(height: 2, width: 64, color: AppColors.gold),
          const SizedBox(height: 14),
          if (_ceviriGerekli) _ceviriSeridi(),
          if (ceviriVar && _cihazda)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(t.tercumanGoogleCredit, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            ),
          for (var i = 0; i < h.bloklar.length; i++) _blok(h.bloklar[i], ceviriVar && i < _ceviri!.length ? _ceviri![i] : null),
          const SizedBox(height: 20),
          Text(t.hutbeSource, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _ceviriSeridi() {
    final t = context.l10n;
    final toplam = widget.hutbe.bloklar.length;
    final (IconData ikon, String metin, bool yukleniyor) = switch (_durum) {
      _Durum.paketYok || _Durum.indiriliyor => (Icons.download_rounded, t.hutbeDownloading, true),
      _Durum.cevriliyor => (Icons.translate_rounded, t.hutbeTranslating(_ilerleme, toplam), true),
      _Durum.cevrildi => (Icons.translate_rounded, _ceviriGoster ? t.hutbeShowingTranslation : t.hutbeShowingOriginal, false),
      _Durum.hata => (Icons.wifi_off_rounded, t.hutbeTranslateFailed, false),
      _Durum.orijinal => (Icons.translate_rounded, t.hutbeShowingOriginal, false),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: AppColors.paperDark.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          if (yukleniyor)
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.goldDark))
          else
            Icon(ikon, size: 18, color: AppColors.goldDark),
          const SizedBox(width: 10),
          Expanded(child: Text(metin, style: const TextStyle(fontSize: 12.5, color: AppColors.paperInk, height: 1.3))),
          if (_durum == _Durum.hata)
            TextButton(onPressed: _indirVeCevir, child: Text(t.homeRefresh))
          else if (_durum == _Durum.cevrildi)
            TextButton(
              onPressed: () => setState(() => _ceviriGoster = !_ceviriGoster),
              child: Text(_ceviriGoster ? t.hutbeShowOriginal : t.hutbeShowTranslation),
            ),
        ],
      ),
    );
  }

  Widget _blok(HutbeBlok b, String? ceviri) {
    final metin = ceviri ?? b.metin;
    switch (b.tur) {
      case 'h':
        return Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Text(metin,
              style: TextStyle(fontSize: 18.5 * _olcek, fontWeight: FontWeight.w800, height: 1.35, color: AppColors.emerald800)),
        );
      case 'li':
        return Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 9 * _olcek),
                child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(metin, style: TextStyle(fontSize: 16 * _olcek, height: 1.6, color: AppColors.paperInk))),
            ],
          ),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(metin, style: TextStyle(fontSize: 16.5 * _olcek, height: 1.65, color: AppColors.paperInk)),
        );
    }
  }
}
