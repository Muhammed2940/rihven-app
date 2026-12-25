import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../dualar/data/quran_text_repository.dart';
import '../../dualar/data/quran_translation_service.dart';
import '../../../common/constant/surahs_info.dart';
import '../data/kart_arka_planlari.dart';
import '../data/soz_verisi.dart';

/// Söz Kartları: ayet, hadis ve güzel sözleri Rıhven logolu, arka planı değişebilir
/// kartlar hâlinde paylaşma. Vakit Ayetleri'nden (duvar kâğıdı) ayrı bir bölümdür.
class SozKartlariScreen extends StatefulWidget {
  const SozKartlariScreen({super.key});

  @override
  State<SozKartlariScreen> createState() => _SozKartlariScreenState();
}

class _SozKartlariScreenState extends State<SozKartlariScreen> {
  final _kartKey = GlobalKey();
  late PageController _pc;
  SozTuru _tur = SozTuru.ayet;
  // Renkler (100) + manzaralar (100) + fotoğraflar; şerit seçili kategorinin dilimini gösterir.
  late final List<KartArkaPlan> _renkler = renkArkaPlanlari();
  late final List<KartArkaPlan> _manzaralar = manzaraArkaPlanlari();
  late final List<KartArkaPlan> _fotolar = fotoArkaPlanlari();
  int _kategori = 0;
  KartArkaPlan? _secili;
  SozIcerik? _secilenAyet;
  int _sira = 0;
  bool _hikaye = false;
  double _olcek = 1.0;
  bool _paylasiyor = false;
  List<SozIcerik> _liste = const [];

  @override
  void initState() {
    super.initState();
    _pc = PageController(viewportFraction: 0.86);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listeyiKur();
  }

  void _listeyiKur() {
    final dil = Localizations.localeOf(context).languageCode;
    _liste = [if (_tur == SozTuru.ayet && _secilenAyet != null) _secilenAyet!, ...sozListesi(_tur, dil)];
    _sira = _sira.clamp(0, _liste.length - 1);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _turSec(SozTuru t) {
    if (t == _tur) return;
    setState(() {
      _tur = t;
      _sira = 0;
      _listeyiKur();
    });
    if (_pc.hasClients) _pc.jumpToPage(0);
  }

  void _karistir() {
    if (_liste.length < 2) return;
    var yeni = _sira;
    final r = math.Random();
    while (yeni == _sira) {
      yeni = r.nextInt(_liste.length);
    }
    _pc.animateToPage(yeni, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
  }

  /// Sure ve ayet aralığı seçip karta koy: Arapça cihazdaki Kur'an metninden, meal
  /// quran.com'dan (bir kez indirilince cihazda saklanır).
  Future<void> _ayetSec() async {
    final l = context.l10n;
    final dil = Localizations.localeOf(context).languageCode;
    final secim = await showModalBottomSheet<(int, int, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _AyetSecici(),
    );
    if (secim == null || !mounted) return;
    final (sure, bas, son) = secim;
    try {
      final q = await QuranTextRepository.instance.load();
      final ar = [for (var a = bas; a <= son; a++) q.ayahText(sure, a)].join(' ۝ ');
      final mealId = QuranTranslationService.translationIdFor(dil);
      String metin;
      if (mealId == null) {
        metin = ar;
      } else {
        final parcalar = <String>[];
        for (var a = bas; a <= son; a++) {
          parcalar.add(await QuranTranslationService.instance.fetch(mealId, sure, a));
        }
        metin = parcalar.join(' ');
      }
      final ic = SozIcerik(
        tur: SozTuru.ayet,
        metin: metin,
        arapca: mealId == null ? null : ar,
        kaynak: '${surahName(sure, dil)}, $bas${son > bas ? '–$son' : ''}',
      );
      if (!mounted) return;
      setState(() {
        _secilenAyet = ic;
        _sira = 0;
        _listeyiKur();
      });
      if (_pc.hasClients) _pc.jumpToPage(0);
    } on QuranTranslationException catch (e) {
      GlobalSnackbar.showError(e.offline ? l.sozMealOffline : l.sozShareFailed);
    } catch (e) {
      debugPrint('Ayet seçilemedi: $e');
      GlobalSnackbar.showError(l.sozShareFailed);
    }
  }

  Future<void> _paylas() async {
    final l = context.l10n;
    setState(() => _paylasiyor = true);
    try {
      // Sayfa geçişi bitsin, kart tam çizilsin.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final ro = _kartKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (ro == null) throw StateError('kart yok');
      final oran = 1080 / ro.size.width;
      final img = await ro.toImage(pixelRatio: oran);
      final bayt = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/rihven_kart_${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(bayt!.buffer.asUint8List(), flush: true);
      final s = _liste[_sira];
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path, mimeType: 'image/png')],
          text: '${s.metin}\n— ${s.kaynak}\n\nRıhven',
        ),
      );
    } catch (e) {
      debugPrint('Söz kartı paylaşılamadı: $e');
      GlobalSnackbar.showError(l.sozShareFailed);
    } finally {
      if (mounted) setState(() => _paylasiyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final arka = _secili ?? _renkler.first;
    final serit = switch (_kategori) {
      1 => _manzaralar,
      2 => _fotolar,
      _ => _renkler,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.sozTitle)),
      body: SafeArea(
        child: Column(
          children: [
            // Tür seçimi
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
                ),
                child: Row(
                  children: [
                    for (final (t, ad, ikon) in [
                      (SozTuru.ayet, l.sozAyet, FlutterIslamicIcons.solidQuran2),
                      (SozTuru.hadis, l.sozHadis, Icons.format_quote_rounded),
                      (SozTuru.soz, l.sozSoz, Icons.auto_awesome_rounded),
                      (SozTuru.esma, l.sozEsma, FlutterIslamicIcons.solidAllah),
                    ])
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _turSec(t),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              gradient: _tur == t ? AppColors.primaryGradient : null,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(ikon, size: 16, color: _tur == t ? AppColors.goldLight : AppColors.textMuted),
                                const SizedBox(width: 4),
                                Text(
                                  ad,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: _tur == t ? FontWeight.w800 : FontWeight.w600,
                                    color: _tur == t ? Colors.white : AppColors.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_tur == SozTuru.ayet)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: _ayetSec,
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: Text(l.sozPickVerse, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            // Kartlar (kaydırarak değişir)
            Expanded(
              child: PageView.builder(
                controller: _pc,
                itemCount: _liste.length,
                onPageChanged: (i) => setState(() => _sira = i),
                itemBuilder: (context, i) => Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    child: AnimatedScale(
                      scale: i == _sira ? 1 : 0.92,
                      duration: const Duration(milliseconds: 250),
                      child: AspectRatio(
                        aspectRatio: _hikaye ? 9 / 16 : 4 / 5,
                        child: RepaintBoundary(
                          key: i == _sira ? _kartKey : null,
                          child: SozKarti(icerik: _liste[i], arka: arka, olcek: _olcek, hikaye: _hikaye),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Text(
              '${_sira + 1} / ${_liste.length}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            // Biçim ve yazı boyu
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _Hap(
                    secili: !_hikaye,
                    icon: Icons.crop_portrait_rounded,
                    text: l.sozPost,
                    onTap: () => setState(() => _hikaye = false),
                  ),
                  const SizedBox(width: 8),
                  _Hap(
                    secili: _hikaye,
                    icon: Icons.smartphone_rounded,
                    text: l.sozStory,
                    onTap: () => setState(() => _hikaye = true),
                  ),
                  const Spacer(),
                  _YuvarlakDugme(
                    icon: Icons.text_decrease_rounded,
                    onTap: () => setState(() => _olcek = (_olcek - 0.1).clamp(0.7, 1.4)),
                  ),
                  const SizedBox(width: 6),
                  _YuvarlakDugme(
                    icon: Icons.text_increase_rounded,
                    onTap: () => setState(() => _olcek = (_olcek + 0.1).clamp(0.7, 1.4)),
                  ),
                  const SizedBox(width: 6),
                  _YuvarlakDugme(icon: Icons.shuffle_rounded, onTap: _karistir),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Arka plan kategorisi: Renkler / Manzaralar / Fotoğraflar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final (i, ad, n) in [
                    (0, l.sozBgColors, _renkler.length),
                    (1, l.sozBgScenes, _manzaralar.length),
                    (2, l.sozBgPhotos, _fotolar.length),
                  ]) ...[
                    _Hap(
                      secili: _kategori == i,
                      icon: [Icons.palette_rounded, Icons.landscape_rounded, Icons.photo_rounded][i],
                      text: '$ad ($n)',
                      onTap: () => setState(() => _kategori = i),
                    ),
                    if (i < 2) const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 62,
              child: ListView.separated(
                key: PageStorageKey('arka_$_kategori'),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: serit.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final a = serit[i];
                  final secili = identical(a, arka);
                  return GestureDetector(
                    onTap: () => setState(() => _secili = a),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 50,
                      height: 62,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: secili ? AppColors.gold : Colors.transparent, width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 2))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: ArkaPlanZemin(arka: a, kucuk: true),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                onPressed: _paylasiyor || _liste.isEmpty ? null : _paylas,
                icon: _paylasiyor
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.ios_share_rounded),
                label: Text(l.sozShare),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paylaşılan kartın kendisi. Ölçüler kart genişliğine göre ölçeklenir (360 dp taban).
class SozKarti extends StatelessWidget {
  const SozKarti({super.key, required this.icerik, required this.arka, required this.olcek, required this.hikaye});

  final SozIcerik icerik;
  final KartArkaPlan arka;
  final double olcek;
  final bool hikaye;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final yazi = arka.acik ? const Color(0xFF1F2A26) : Colors.white;
    final altin = arka.acik ? const Color(0xFF8A6A24) : const Color(0xFFE2C27F);
    final etiket = switch (icerik.tur) {
      SozTuru.ayet => l.sozLabelAyet,
      SozTuru.hadis => l.sozLabelHadis,
      SozTuru.soz => l.sozLabelSoz,
      SozTuru.esma => l.sozLabelEsma,
    };
    final esma = icerik.tur == SozTuru.esma;
    return LayoutBuilder(
      builder: (context, c) {
        final k = c.maxWidth / 360;
        final uzun = icerik.metin.length;
        // Uzun metinlerde yazı küçülür.
        final temel =
            (uzun > 220
                ? 17.0
                : uzun > 140
                ? 19.5
                : uzun > 70
                ? 22.0
                : 25.0) *
            (hikaye ? 1.08 : 1);
        return ClipRRect(
          borderRadius: BorderRadius.circular(24 * k),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ArkaPlanZemin(arka: arka),
              // İnce altın çerçeve
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(12 * k),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16 * k),
                      border: Border.all(color: altin.withValues(alpha: 0.45), width: 1.2 * k),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(30 * k, 34 * k, 30 * k, 26 * k),
                child: Column(
                  children: [
                    Text(
                      etiket,
                      style: TextStyle(
                        color: altin,
                        fontSize: 11.5 * k,
                        letterSpacing: 3 * k,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    if (esma) ...[
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          icerik.arapca!,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: 'Amiri', color: altin, fontSize: 64 * k * olcek, height: 1.5),
                        ),
                      ),
                      Text(
                        icerik.baslik ?? '',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: yazi, fontSize: 26 * k * olcek, fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 12 * k),
                      _Susleme(renk: altin, k: k),
                      SizedBox(height: 12 * k),
                    ] else if (icerik.arapca != null) ...[
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          icerik.arapca!,
                          textAlign: TextAlign.center,
                          maxLines: hikaye ? 6 : 4,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'AmiriQuran',
                            color: yazi,
                            fontSize: (icerik.arapca!.length > 120 ? 17 : 21) * k * olcek,
                            height: 1.9,
                          ),
                        ),
                      ),
                      SizedBox(height: 12 * k),
                      _Susleme(renk: altin, k: k),
                      SizedBox(height: 12 * k),
                    ] else ...[
                      Icon(Icons.format_quote_rounded, color: altin.withValues(alpha: 0.8), size: 40 * k),
                      SizedBox(height: 6 * k),
                    ],
                    Text(
                      icerik.metin,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: yazi,
                        fontSize: temel * k * olcek * (icerik.arapca != null ? 0.82 : 1),
                        height: 1.5,
                        fontWeight: FontWeight.w600,
                        shadows: arka.acik ? null : const [Shadow(color: Colors.black38, blurRadius: 8)],
                      ),
                    ),
                    SizedBox(height: 14 * k),
                    Text(
                      '— ${icerik.kaynak}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: altin,
                        fontSize: 13 * k,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    // Rıhven imzası
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 24 * k,
                          height: 24 * k,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(7 * k),
                            image: const DecorationImage(image: AssetImage('assets/images/play_store_512.png')),
                          ),
                        ),
                        SizedBox(width: 7 * k),
                        Text(
                          'Rıhven',
                          style: TextStyle(
                            color: yazi.withValues(alpha: 0.85),
                            fontSize: 13 * k,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2 * k,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Susleme extends StatelessWidget {
  const _Susleme({required this.renk, required this.k});

  final Color renk;
  final double k;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(width: 50 * k, height: 1 * k, color: renk.withValues(alpha: 0.6)),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 8 * k),
        child: Icon(Icons.auto_awesome, size: 12 * k, color: renk),
      ),
      Container(width: 50 * k, height: 1 * k, color: renk.withValues(alpha: 0.6)),
    ],
  );
}

class _Hap extends StatelessWidget {
  const _Hap({required this.secili, required this.icon, required this.text, required this.onTap});

  final bool secili;
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: secili ? AppColors.primary : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: secili ? AppColors.primary : AppColors.divider),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: secili ? Colors.white : AppColors.textMuted),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: secili ? Colors.white : AppColors.text),
          ),
        ],
      ),
    ),
  );
}

class _YuvarlakDugme extends StatelessWidget {
  const _YuvarlakDugme({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const CircleBorder(side: BorderSide(color: AppColors.divider)),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Icon(icon, size: 20, color: AppColors.primary),
      ),
    ),
  );
}

/// Sure + başlangıç/bitiş ayeti seçici (en çok 10 ayet).
class _AyetSecici extends StatefulWidget {
  const _AyetSecici();

  @override
  State<_AyetSecici> createState() => _AyetSeciciState();
}

class _AyetSeciciState extends State<_AyetSecici> {
  int _sure = 1;
  int _bas = 1;
  int _son = 1;
  QuranText? _q;

  @override
  void initState() {
    super.initState();
    QuranTextRepository.instance.load().then((q) {
      if (mounted) setState(() => _q = q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final dil = Localizations.localeOf(context).languageCode;
    final q = _q;
    final adet = q?.ayahCount(_sure) ?? 1;
    final sonMax = math.min(adet, _bas + 9);
    InputDecoration dekor(String e) => InputDecoration(
      labelText: e,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: q == null
          ? const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.sozPickVerse, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: _sure,
                  isExpanded: true,
                  decoration: dekor(l.sozPickSurah),
                  menuMaxHeight: 420,
                  items: [
                    for (var i = 1; i <= 114; i++) DropdownMenuItem(value: i, child: Text('$i. ${surahName(i, dil)}')),
                  ],
                  onChanged: (v) => setState(() {
                    _sure = v ?? 1;
                    _bas = 1;
                    _son = 1;
                  }),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: ValueKey('bas_$_sure'),
                        initialValue: _bas,
                        decoration: dekor(l.sozPickFrom),
                        menuMaxHeight: 360,
                        items: [for (var i = 1; i <= adet; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                        onChanged: (v) => setState(() {
                          _bas = v ?? 1;
                          if (_son < _bas || _son > _bas + 9) _son = _bas;
                        }),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: ValueKey('son_${_sure}_$_bas'),
                        initialValue: _son.clamp(_bas, sonMax),
                        decoration: dekor(l.sozPickTo),
                        menuMaxHeight: 360,
                        items: [for (var i = _bas; i <= sonMax; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                        onChanged: (v) => setState(() => _son = v ?? _bas),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  constraints: const BoxConstraints(maxHeight: 140),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(14)),
                  child: SingleChildScrollView(
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        [for (var a = _bas; a <= _son.clamp(_bas, sonMax); a++) q.ayahText(_sure, a)].join(' ۝ '),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 19, height: 1.9),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.pop(context, (_sure, _bas, _son.clamp(_bas, sonMax))),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(l.sozPickAdd),
                ),
              ],
            ),
    );
  }
}
