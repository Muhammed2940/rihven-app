import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/arapca_arama.dart';
import '../data/esma_data.dart';

/// Esmaül Hüsna: 99 isim, arama (Arapça/okunuş/anlam), yerel favoriler, cihaz sesiyle okuma.
/// İnternetsiz çalışır (veri uygulamanın içinde).
class EsmaScreen extends StatefulWidget {
  const EsmaScreen({super.key});

  @override
  State<EsmaScreen> createState() => _EsmaScreenState();
}

class _EsmaScreenState extends State<EsmaScreen> {
  static const _favKey = 'esma_favoriler';

  final _ara = TextEditingController();
  final _tts = FlutterTts();
  Set<int> _fav = {};
  bool _yalnizFav = false;
  /// Ses hazır mı (dil koduna göre); null = henüz denenmedi.
  final Map<String, bool> _sesHazir = {};
  List<Map<String, String>> _sesler = const [];

  @override
  void initState() {
    super.initState();
    _favOku();
    _ara.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ara.dispose();
    _tts.stop();
    super.dispose();
  }

  Future<void> _favOku() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getStringList(_favKey) ?? const [];
      if (mounted) setState(() => _fav = {for (final s in l) ?int.tryParse(s)});
    } catch (_) {}
  }

  Future<void> _favDegistir(int no) async {
    setState(() => _fav.contains(no) ? _fav.remove(no) : _fav.add(no));
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_favKey, [for (final n in _fav) '$n']);
    } catch (_) {}
  }

  /// Okuma dili uygulama dilini izler: Türkçe arayüzde Türkçe okunuş + anlam.
  String get _dilKodu => switch (localeProvider.locale.languageCode) {
        'ar' => 'ar-SA',
        'en' => 'en-US',
        _ => 'tr-TR',
      };

  String get _sesKey => 'esma_ses_$_dilKodu';

  /// Sesi hazırlar: dil, erkek ses (kayıtlı seçim > adında "male" geçen > ilk ses), pes ton.
  Future<bool> _sesAyarla() async {
    final kod = _dilKodu;
    if (_sesHazir[kod] != null) return _sesHazir[kod]!;
    try {
      final r = await _tts.isLanguageAvailable(kod);
      if (!(r == true || r == 1)) return _sesHazir[kod] = false;
      await _tts.setLanguage(kod);
      final on = kod.substring(0, 2).toLowerCase();
      final hepsi = (await _tts.getVoices as List?) ?? const [];
      _sesler = [
        for (final v in hepsi)
          if (v is Map && '${v['locale']}'.toLowerCase().replaceAll('_', '-').startsWith(on))
            {'name': '${v['name']}', 'locale': '${v['locale']}', 'gender': '${v['gender'] ?? ''}'},
      ];
      final p = await SharedPreferences.getInstance();
      final kayitli = p.getString(_sesKey);
      Map<String, String>? secim = _sesler.where((v) => v['name'] == kayitli).firstOrNull;
      bool erkek(Map<String, String> v) {
        final n = '${v['name']} ${v['gender']}'.toLowerCase();
        return n.contains('male') && !n.contains('female');
      }

      secim ??= _sesler.where(erkek).firstOrNull;
      if (secim != null) await _tts.setVoice({'name': secim['name']!, 'locale': secim['locale']!});
      await _tts.setPitch(0.82); // daha pes, erkek tonuna yakın
      await _tts.setSpeechRate(0.42);
      return _sesHazir[kod] = true;
    } catch (_) {
      return _sesHazir[kod] = false;
    }
  }

  String _okunacak(EsmaIsmi e) => _dilKodu == 'ar-SA' ? e.ar : '${e.okunus}. ${e.anlam.of(context)}';

  Future<void> _dinle(EsmaIsmi e) async {
    if (!await _sesAyarla()) {
      GlobalSnackbar.showInfo(l10n.esmaNoVoice);
      return;
    }
    try {
      await _tts.stop();
      await _tts.speak(_okunacak(e));
    } catch (_) {
      GlobalSnackbar.showInfo(l10n.esmaNoVoice);
    }
  }

  /// Cihazdaki seslerden birini seçme (erkek sesi bulmak için dinleyerek).
  Future<void> _sesSec() async {
    if (!await _sesAyarla() || _sesler.isEmpty) {
      GlobalSnackbar.showInfo(l10n.esmaNoVoice);
      return;
    }
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    var secili = p.getString(_sesKey);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, yenile) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Text(ctx.l10n.esmaVoiceTitle,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.text)),
              const SizedBox(height: 4),
              Text(ctx.l10n.esmaVoiceHint, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: secili,
                onChanged: (v) async {
                  if (v == null) return;
                  yenile(() => secili = v);
                  await p.setString(_sesKey, v);
                  final ses = _sesler.firstWhere((s) => s['name'] == v);
                  await _tts.setVoice({'name': v, 'locale': ses['locale']!});
                },
                child: Column(
                  children: [
                    for (var i = 0; i < _sesler.length; i++)
                      RadioListTile<String>(
                        value: _sesler[i]['name']!,
                        title: Text(ctx.l10n.esmaVoiceN(i + 1)),
                        secondary: IconButton(
                          icon: const Icon(Icons.play_circle_outline_rounded, color: AppColors.primary),
                          onPressed: () async {
                            await _tts.stop();
                            await _tts.setVoice({'name': _sesler[i]['name']!, 'locale': _sesler[i]['locale']!});
                            await _tts.speak(_okunacak(kEsmaulHusna[1]));
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<EsmaIsmi> get _liste {
    final q = _ara.text.trim();
    Iterable<EsmaIsmi> l = kEsmaulHusna;
    if (_yalnizFav) l = l.where((e) => _fav.contains(e.no));
    if (q.isEmpty) return l.toList();
    final qa = arapcaNormal(q);
    final ql = latinNormal(q);
    final qn = int.tryParse(q);
    return l.where((e) {
      if (qn != null) return e.no == qn;
      if (qa.isNotEmpty && arapcaNormal(e.ar).contains(qa)) return true;
      if (ql.isNotEmpty && latinNormal(e.okunus).contains(ql)) return true;
      final anlam = '${e.anlam.tr} ${e.anlam.en ?? ''}'.toLowerCase();
      return anlam.contains(q.toLowerCase());
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final liste = _liste;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.esmaTitle),
        actions: [
          IconButton(tooltip: t.esmaVoiceTitle, onPressed: _sesSec, icon: const Icon(Icons.record_voice_over_rounded)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _ara,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: t.esmaSearchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _ara.text.isEmpty
                    ? null
                    : IconButton(icon: const Icon(Icons.close_rounded), onPressed: _ara.clear),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                FilterChip(
                  selected: _yalnizFav,
                  onSelected: (v) => setState(() => _yalnizFav = v),
                  avatar: Icon(_yalnizFav ? Icons.star_rounded : Icons.star_border_rounded, size: 18, color: AppColors.goldDark),
                  label: Text(t.esmaFavorites(_fav.length)),
                ),
                const Spacer(),
                Text(t.esmaCount(liste.length), style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                for (final e in liste) _satir(e),
                if (liste.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(t.esmaEmpty, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _satir(EsmaIsmi e) {
    final fav = _fav.contains(e.no);
    return InfoCardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _detay(e),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
                child: Text('${e.no}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.okunus, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
                    Text(e.anlam.of(context),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.3)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(e.ar,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontFamily: 'Amiri', fontSize: 22, color: AppColors.emerald800, height: 1.4)),
              IconButton(
                tooltip: context.l10n.esmaFavorite,
                onPressed: () => _favDegistir(e.no),
                icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: fav ? AppColors.gold : AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _detay(EsmaIsmi e) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, yenile) {
          final fav = _fav.contains(e.no);
          final t = ctx.l10n;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(height: 16),
                  Text('${e.no} / 99', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.goldDark)),
                  const SizedBox(height: 8),
                  Text(e.ar,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: 'Amiri', fontSize: 52, color: AppColors.emerald800, height: 1.5)),
                  Text(e.okunus,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.text)),
                  const SizedBox(height: 10),
                  Container(height: 2, width: 60, color: AppColors.gold),
                  const SizedBox(height: 12),
                  Text(e.anlam.of(ctx),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, height: 1.45, color: AppColors.text)),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _dinle(e),
                          icon: const Icon(Icons.volume_up_rounded),
                          label: Text(t.esmaListen),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await _favDegistir(e.no);
                            yenile(() {});
                          },
                          icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: AppColors.gold),
                          label: Text(t.esmaFavorite),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
