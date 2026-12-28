import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../common/constant/surahs_info.dart';
import '../../../core/providers/locale_provider.dart';
import '../../info_screen/data/gezi_gorselleri.dart';
import '../models/siyer_durak.dart';
import '../widgets/siyer_ses.dart';
import '../widgets/siyer_tema.dart';

/// Durak sayfaları: yatay kaydırarak önceki/sonraki olaya geçilir.
class SiyerDurakScreen extends StatefulWidget {
  const SiyerDurakScreen({super.key, required this.veri, required this.baslangic});

  final SiyerVeri veri;
  final int baslangic;

  @override
  State<SiyerDurakScreen> createState() => _SiyerDurakScreenState();
}

class _SiyerDurakScreenState extends State<SiyerDurakScreen> {
  late final PageController _pc = PageController(initialPage: widget.baslangic);

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<void> _tamamla(int i) async {
    final d = widget.veri.duraklar[i];
    final yeni = !SiyerIlerleme.instance.tamamlanan.value.contains(d.id);
    await SiyerIlerleme.instance.tamamla(d.id);
    if (!mounted) return;
    if (yeni) {
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) => const _TamamKutlama(),
      );
    }
    if (!mounted) return;
    if (i + 1 < widget.veri.duraklar.length) {
      await _pc.nextPage(duration: const Duration(milliseconds: 600), curve: Curves.easeInOutCubic);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final duraklar = widget.veri.duraklar;
    return Scaffold(
      backgroundColor: SiyerRenk.gece,
      body: Stack(
        children: [
          // Zemin: iki durağın dönem degradesi kaydırma oranına göre birbirine akar.
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _pc,
              builder: (context, _) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _zeminRenkleri(_sayfa()),
                  ),
                ),
              ),
            ),
          ),
          const Positioned.fill(child: YildizliGok(adet: 90, tohum: 11)),
          PageView.builder(
            controller: _pc,
            itemCount: duraklar.length,
            itemBuilder: (context, i) => AnimatedBuilder(
              animation: _pc,
              builder: (context, child) => _GecisKatmani(fark: _sayfa() - i, renk: _donem(i).renk, child: child!),
              // Arapça içerik sağdan sola.
              child: Directionality(
                textDirection: widget.veri.dil == 'ar' ? TextDirection.rtl : Directionality.of(context),
                child: _DurakSayfa(
                  durak: duraklar[i],
                  donem: _donem(i),
                  sira: i,
                  toplam: duraklar.length,
                  onTamam: () => _tamamla(i),
                  onOnceki: i == 0
                      ? null
                      : () => _pc.previousPage(duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  SiyerDonem _donem(int i) => widget.veri.donemler.firstWhere((d) => d.id == widget.veri.duraklar[i].donem);

  /// Kaydırma sırasında kesirli sayfa; ilk karede (henüz bağlanmamışken) başlangıç sayfası.
  double _sayfa() {
    if (_pc.hasClients && _pc.position.haveDimensions) return _pc.page ?? widget.baslangic.toDouble();
    return widget.baslangic.toDouble();
  }

  List<Color> _zeminRenkleri(double sayfa) {
    final son = widget.veri.duraklar.length - 1;
    final p = sayfa.clamp(0.0, son.toDouble());
    final a = p.floor();
    final b = math.min(a + 1, son);
    final t = Curves.easeInOut.transform(p - a);
    final ra = SiyerRenk.donem(_donem(a).renk);
    final rb = SiyerRenk.donem(_donem(b).renk);
    return [for (var k = 0; k < ra.length; k++) Color.lerp(ra[k], rb[k], t)!];
  }
}

/// Bir durak sayfasının geçiş efekti: kenara giderken hafifçe küçülür, köşeleri yuvarlanır,
/// üstüne dönem renginde bir degrade perde iner; içerik biraz geride kalır (parallax).
class _GecisKatmani extends StatelessWidget {
  const _GecisKatmani({required this.fark, required this.renk, required this.child});

  /// Görünen sayfaya göre uzaklık: 0 tam ortada, ±1 tamamen kenarda.
  final double fark;
  final String renk;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = fark.clamp(-1.0, 1.0);
    final m = f.abs();
    if (m < 0.001) return ColoredBox(color: SiyerRenk.kagit, child: child);
    final egri = Curves.easeOut.transform(m);
    final genislik = MediaQuery.sizeOf(context).width;
    final renkler = SiyerRenk.donem(renk);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Sayfa ekrandan çıkarken ters yönde biraz kayar: kaydırmadan daha yavaş gider.
    final kayma = f * genislik * 0.28 * (rtl ? -1 : 1);
    // Perdenin koyu ucu, sayfanın gelen komşuya bakan kenarında.
    final sagdan = (f > 0) != rtl;
    return Transform.translate(
      offset: Offset(kayma, 0),
      child: Transform.scale(
        scale: 1 - 0.10 * egri,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28 * egri),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              ColoredBox(color: SiyerRenk.kagit, child: child),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: sagdan ? Alignment.centerRight : Alignment.centerLeft,
                        end: sagdan ? Alignment.centerLeft : Alignment.centerRight,
                        colors: [
                          renkler.last.withValues(alpha: 0.85 * egri),
                          renkler.first.withValues(alpha: 0.55 * egri),
                          SiyerRenk.altin.withValues(alpha: 0.12 * egri),
                        ],
                        stops: const [0, 0.6, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DurakSayfa extends StatefulWidget {
  const _DurakSayfa({
    required this.durak,
    required this.donem,
    required this.sira,
    required this.toplam,
    required this.onTamam,
    required this.onOnceki,
  });

  final SiyerDurak durak;
  final SiyerDonem donem;
  final int sira;
  final int toplam;
  final VoidCallback onTamam;
  final VoidCallback? onOnceki;

  @override
  State<_DurakSayfa> createState() => _DurakSayfaState();
}

class _DurakSayfaState extends State<_DurakSayfa> {
  SiyerSes? _ses;

  @override
  void initState() {
    super.initState();
    SiyerSes.olustur(widget.durak).then((s) {
      if (!mounted) {
        s.dispose();
        return;
      }
      setState(() => _ses = s);
    });
  }

  @override
  void dispose() {
    _ses?.durdur();
    _ses?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.durak;
    final l = context.l10n;
    return CustomScrollView(
      slivers: [
        _kapak(context),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
          sliver: SliverList.list(
            children: [
              SiyerSesKarti(ses: _ses),
              const SizedBox(height: 22),
              _Anlatim(durak: d, ses: _ses),
              if (d.ayet != null) ...[const SizedBox(height: 8), _AyetKarti(ayet: d.ayet!, dil: d.dil)],
              const SizedBox(height: 18),
              _IbretKarti(metin: d.ibret),
              const SizedBox(height: 26),
              ValueListenableBuilder<Set<String>>(
                valueListenable: SiyerIlerleme.instance.tamamlanan,
                builder: (context, bitti, _) {
                  final tamam = bitti.contains(d.id);
                  final son = widget.sira == widget.toplam - 1;
                  return Row(
                    children: [
                      if (widget.onOnceki != null)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SiyerRenk.murekkep,
                            side: const BorderSide(color: Color(0x33000000)),
                            minimumSize: const Size(56, 56),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          ),
                          onPressed: widget.onOnceki,
                          child: const Icon(Icons.arrow_back_rounded),
                        ),
                      if (widget.onOnceki != null) const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: tamam ? const Color(0xFF1C4A3E) : SiyerRenk.altinKoyu,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          onPressed: widget.onTamam,
                          icon: Icon(tamam ? Icons.arrow_forward_rounded : Icons.check_circle_rounded),
                          label: Text(tamam ? (son ? l.siyerBackToMap : l.siyerNext) : l.siyerComplete),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kapak(BuildContext context) {
    final d = widget.durak;
    final l = context.l10n;
    final foto = geziGorselAsset(d.gorsel);
    final renkler = SiyerRenk.donem(widget.donem.renk);
    final vurgu = SiyerRenk.vurgu(widget.donem.renk);
    return SliverAppBar(
      pinned: true,
      expandedHeight: 340,
      backgroundColor: renkler.first,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Text(
        l.siyerStation(widget.sira + 1, widget.toplam),
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (foto != null)
              Image.asset(foto, fit: BoxFit.cover)
            else ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: renkler),
                ),
              ),
              YildizliGok(adet: 60, tohum: d.id.length * 13),
              Positioned(
                right: -30,
                top: 50,
                child: Icon(siyerIkon(d.ikon), size: 220, color: Colors.white.withValues(alpha: 0.07)),
              ),
            ],
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                    renkler.first.withValues(alpha: 0.95),
                  ],
                  stops: const [0, 0.35, 1],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _Etiket(d.miladi, SiyerRenk.altin, dolu: true),
                      if (d.hicri.isNotEmpty) _Etiket(d.hicri, vurgu),
                      if (d.yas.isNotEmpty) _Etiket(d.yas, vurgu),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    d.baslik,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.place_rounded, size: 16, color: vurgu),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(d.yer, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Etiket extends StatelessWidget {
  const _Etiket(this.text, this.renk, {this.dolu = false});

  final String text;
  final Color renk;
  final bool dolu;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: dolu ? renk : Colors.black.withValues(alpha: 0.3),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: renk.withValues(alpha: 0.7)),
    ),
    child: Text(
      text,
      style: TextStyle(color: dolu ? const Color(0xFF14102E) : renk, fontSize: 12, fontWeight: FontWeight.w800),
    ),
  );
}

/// Anlatım paragrafları: ilk harf büyük (süslü), sesli okumada okunan paragraf vurgulanır.
class _Anlatim extends StatelessWidget {
  const _Anlatim({required this.durak, required this.ses});

  final SiyerDurak durak;
  final SiyerSes? ses;

  @override
  Widget build(BuildContext context) {
    final s = ses;
    Widget govde(int aktif) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < durak.anlatim.length; i++)
          _Paragraf(metin: durak.anlatim[i], ilk: i == 0, aktif: aktif == i + 1),
      ],
    );
    if (s == null) return govde(-1);
    return ListenableBuilder(listenable: s, builder: (context, _) => govde(s.paragraf));
  }
}

class _Paragraf extends StatelessWidget {
  const _Paragraf({required this.metin, required this.ilk, required this.aktif});

  final String metin;
  final bool ilk;
  final bool aktif;

  static const _stil = TextStyle(fontSize: 17, height: 1.75, color: SiyerRenk.murekkep);

  @override
  Widget build(BuildContext context) {
    final icerik = ilk && metin.isNotEmpty
        ? Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: metin.substring(0, 1),
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 46,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: SiyerRenk.altinKoyu,
                  ),
                ),
                TextSpan(text: metin.substring(1)),
              ],
            ),
            style: _stil,
          )
        : Text(metin, style: _stil);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.fromLTRB(aktif ? 14 : 0, aktif ? 10 : 0, aktif ? 12 : 0, aktif ? 10 : 0),
      decoration: BoxDecoration(
        color: aktif ? const Color(0xFFF3E4BC) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: aktif ? SiyerRenk.altinKoyu : Colors.transparent, width: 4)),
      ),
      child: icerik,
    );
  }
}

class _AyetKarti extends StatelessWidget {
  const _AyetKarti({required this.ayet, required this.dil});

  final SiyerAyet ayet;
  final String dil;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B2B26), Color(0xFF163832)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: SiyerRenk.altin.withValues(alpha: 0.4)),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book_rounded, color: SiyerRenk.altin, size: 18),
              const SizedBox(width: 6),
              Text(
                l.siyerVerse,
                style: const TextStyle(color: SiyerRenk.altin, fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              ayet.ar,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 23, height: 2.1, color: Colors.white),
            ),
          ),
          const SizedBox(height: 10),
          Center(child: Container(width: 60, height: 1.5, color: SiyerRenk.altin.withValues(alpha: 0.6))),
          if (ayet.meal.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '${ayet.kesit ? '… ' : ''}${ayet.meal}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontSize: 15.5,
                height: 1.6,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            '— ${surahName(ayet.sure, dil)}, ${ayet.ayetNo}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: SiyerRenk.altin, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _IbretKarti extends StatelessWidget {
  const _IbretKarti({required this.metin});

  final String metin;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF6EEDB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SiyerRenk.altinKoyu.withValues(alpha: 0.5), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [Color(0xFFF1D592), SiyerRenk.altinKoyu]),
            ),
            child: const Icon(Icons.lightbulb_rounded, color: Color(0xFF3A2A0C), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.siyerLesson,
                  style: const TextStyle(color: Color(0xFF8A6A24), fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  metin,
                  style: const TextStyle(
                    color: SiyerRenk.murekkep,
                    fontSize: 16,
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Durak tamamlanınca kısa kutlama: yıldız patlaması + onay.
class _TamamKutlama extends StatefulWidget {
  const _TamamKutlama();

  @override
  State<_TamamKutlama> createState() => _TamamKutlamaState();
}

class _TamamKutlamaState extends State<_TamamKutlama> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..forward().whenComplete(() {
      if (mounted) Navigator.of(context).pop();
    });

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Center(
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, _) {
          final t = Curves.elasticOut.transform((_a.value * 1.6).clamp(0, 1));
          return Stack(
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < 12; i++)
                Transform.translate(
                  offset: Offset.fromDirection(i * 0.5236, 40 + 90 * Curves.easeOut.transform(_a.value)),
                  child: Opacity(
                    opacity: (1 - _a.value).clamp(0, 1),
                    child: Icon(Icons.auto_awesome_rounded, color: i.isEven ? SiyerRenk.altin : Colors.white, size: 18),
                  ),
                ),
              Transform.scale(
                scale: 0.3 + 0.7 * t,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [Color(0xFFF6DFA0), SiyerRenk.altinKoyu]),
                        boxShadow: [BoxShadow(color: Color(0x88E2C27F), blurRadius: 30)],
                      ),
                      child: const Icon(Icons.check_rounded, size: 56, color: Color(0xFF3A2A0C)),
                    ),
                    const SizedBox(height: 14),
                    Material(
                      color: Colors.transparent,
                      child: Text(
                        l.siyerCompleted,
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
