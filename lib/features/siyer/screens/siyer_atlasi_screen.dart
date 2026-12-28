import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../info_screen/data/gezi_gorselleri.dart';
import '../models/siyer_durak.dart';
import '../widgets/siyer_tema.dart';
import 'siyer_durak_screen.dart';

/// Siyer Atlası: Peygamber Efendimizin hayatı, aşağı indikçe ilerleyen zikzak bir yol haritası.
/// Her dönem kendi gökyüzü renginde; düğümler ekrana girince yaylanarak belirir, sıradaki
/// durak nabız gibi atar. Bir düğüme dokununca durak sayfası açılır.
class SiyerAtlasiScreen extends StatefulWidget {
  const SiyerAtlasiScreen({super.key});

  @override
  State<SiyerAtlasiScreen> createState() => _SiyerAtlasiScreenState();
}

class _SiyerAtlasiScreenState extends State<SiyerAtlasiScreen> {
  final _scroll = ScrollController();
  SiyerVeri? _veri;

  static const _ustYukseklik = 280.0;
  static const _donemBaslik = 150.0;
  static const _adim = 176.0;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final uygulamaDili = localeProvider.locale.languageCode;
    await SiyerIlerleme.instance.yukle();
    final dil = await SiyerDil.instance.yukle(uygulamaDili);
    final v = await SiyerVeri.yukle(dil);
    if (!mounted) return;
    setState(() => _veri = v);
    WidgetsBinding.instance.addPostFrameCallback((_) => _siradakineKaydir());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int _siradaki(SiyerVeri v, Set<String> bitti) {
    final i = v.duraklar.indexWhere((d) => !bitti.contains(d.id));
    return i < 0 ? v.duraklar.length - 1 : i;
  }

  /// Sıradaki durak ekranın ortasına gelecek şekilde kaydır (ilk durakta kaydırma yok).
  void _siradakineKaydir() {
    final v = _veri;
    if (v == null || !_scroll.hasClients) return;
    final hedef = _siradaki(v, SiyerIlerleme.instance.tamamlanan.value);
    if (hedef <= 1) return;
    var y = _ustYukseklik;
    var i = 0;
    for (final d in v.donemler) {
      final n = v.donemDuraklari(d.id).length;
      if (hedef < i + n) {
        y += _donemBaslik + (hedef - i) * _adim;
        break;
      }
      y += _donemBaslik + n * _adim + 40;
      i += n;
    }
    final ekran = MediaQuery.sizeOf(context).height;
    _scroll.animateTo(
      (y - ekran / 2 + _adim / 2).clamp(0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeInOutCubic,
    );
  }

  /// Anlatım dilini değiştir (ilerleme dilden bağımsız korunur).
  Future<void> _dilSec(String dil) async {
    if (dil == _veri?.dil) return;
    await SiyerDil.instance.sec(dil);
    final v = await SiyerVeri.yukle(dil);
    if (mounted) setState(() => _veri = v);
  }

  static const _dilAdlari = {'tr': 'Türkçe', 'en': 'English', 'ar': 'العربية'};

  Future<void> _ac(int index) async {
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 650),
        reverseTransitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => SiyerDurakScreen(veri: _veri!, baslangic: index),
        transitionsBuilder: (_, a, _, child) {
          final v = _veri!;
          final donem = v.donemler.firstWhere((d) => d.id == v.duraklar[index].donem);
          final renkler = SiyerRenk.donem(donem.renk);
          final e = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          // Önce dönem degradesi ekranı kaplar, sonra sayfa onun içinden belirip yerine oturur.
          final perde = CurvedAnimation(parent: a, curve: const Interval(0.35, 1, curve: Curves.easeInOut));
          return Stack(
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: CurvedAnimation(parent: a, curve: const Interval(0, 0.45)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: renkler,
                      ),
                    ),
                  ),
                ),
              ),
              FadeTransition(
                opacity: perde,
                child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(e), child: child),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = _veri;
    return Scaffold(
      backgroundColor: SiyerRenk.gece,
      body: Stack(
        children: [
          const Positioned.fill(child: YildizliGok(adet: 160)),
          if (v == null)
            const Center(child: CircularProgressIndicator(color: SiyerRenk.altin))
          else
            ValueListenableBuilder<Set<String>>(
              valueListenable: SiyerIlerleme.instance.tamamlanan,
              builder: (context, bitti, _) {
                final siradaki = _siradaki(v, bitti);
                final baslar = <String, int>{};
                var b = 0;
                for (final d in v.donemler) {
                  baslar[d.id] = b;
                  b += v.donemDuraklari(d.id).length;
                }
                return CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    _ustBaslik(v, bitti),
                    for (final d in v.donemler)
                      SliverToBoxAdapter(
                        child: Builder(
                          builder: (context) {
                            return _DonemBolumu(
                              donem: d,
                              duraklar: v.donemDuraklari(d.id),
                              baslangicIndex: baslar[d.id]!,
                              bitti: bitti,
                              siradaki: siradaki,
                              adim: _adim,
                              baslikYukseklik: _donemBaslik,
                              onTap: _ac,
                            );
                          },
                        ),
                      ),
                    SliverToBoxAdapter(child: _Kapanis(tamam: bitti.length >= v.duraklar.length)),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _ustBaslik(SiyerVeri v, Set<String> bitti) {
    final l = context.l10n;
    final oran = v.duraklar.isEmpty ? 0.0 : bitti.length / v.duraklar.length;
    return SliverAppBar(
      pinned: true,
      expandedHeight: _ustYukseklik,
      backgroundColor: const Color(0xF004140F),
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Text(l.siyerTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
      actions: [
        PopupMenuButton<String>(
          tooltip: l.siyerLanguage,
          onSelected: _dilSec,
          itemBuilder: (_) => [
            for (final d in SiyerVeri.diller)
              CheckedPopupMenuItem(value: d, checked: d == v.dil, child: Text(_dilAdlari[d]!)),
          ],
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SiyerRenk.altin.withValues(alpha: 0.7)),
              color: Colors.black.withValues(alpha: 0.25),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.translate_rounded, color: SiyerRenk.altin, size: 16),
                const SizedBox(width: 5),
                Text(
                  v.dil.toUpperCase(),
                  style: const TextStyle(color: SiyerRenk.altin, fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
        if (bitti.isNotEmpty)
          PopupMenuButton<int>(
            iconColor: Colors.white,
            onSelected: (_) => SiyerIlerleme.instance.sifirla(),
            itemBuilder: (_) => [PopupMenuItem(value: 0, child: Text(l.siyerReset))],
          ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Mescid-i Nebevî ve Yeşil Kubbe: Resûlullah'ın (s.a.s.) mescidi ve kabri.
            Image.asset(
              'assets/images/gezi/mescid_i_nebevi.webp',
              fit: BoxFit.cover,
              alignment: const Alignment(0.55, 0.25),
              errorBuilder: (_, _, _) => const ColoredBox(color: SiyerRenk.gece),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF04140F).withValues(alpha: 0.75),
                    const Color(0xFF04140F).withValues(alpha: 0.15),
                    const Color(0xFF04140F).withValues(alpha: 0.55),
                    SiyerRenk.gece,
                  ],
                  stops: const [0, 0.3, 0.62, 1],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      'مُحَمَّدٌ رَسُولُ اللَّهِ ﷺ',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 30,
                        color: SiyerRenk.altin,
                        height: 1.3,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 10)],
                      ),
                    ),
                  ),
                  Text(
                    l.siyerSubtitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      height: 1.4,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: oran),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, o, _) => LinearProgressIndicator(
                              value: o,
                              minHeight: 9,
                              backgroundColor: Colors.white.withValues(alpha: 0.12),
                              valueColor: const AlwaysStoppedAnimation(SiyerRenk.altin),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l.siyerProgress(bitti.length, v.duraklar.length),
                        style: const TextStyle(color: SiyerRenk.altin, fontWeight: FontWeight.w800, fontSize: 13),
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

/// Bir dönem: başlık şeridi + zikzak yol + düğümler.
class _DonemBolumu extends StatelessWidget {
  const _DonemBolumu({
    required this.donem,
    required this.duraklar,
    required this.baslangicIndex,
    required this.bitti,
    required this.siradaki,
    required this.adim,
    required this.baslikYukseklik,
    required this.onTap,
  });

  final SiyerDonem donem;
  final List<SiyerDurak> duraklar;
  final int baslangicIndex;
  final Set<String> bitti;
  final int siradaki;
  final double adim;
  final double baslikYukseklik;
  final ValueChanged<int> onTap;

  /// Zikzak: orta, sağ, orta, sol… (genel sıraya göre, dönemler arasında kesintisiz).
  static double xOran(int genelIndex) => const [0.5, 0.74, 0.5, 0.26][genelIndex % 4];

  @override
  Widget build(BuildContext context) {
    final renkler = SiyerRenk.donem(donem.renk);
    final vurgu = SiyerRenk.vurgu(donem.renk);
    final yolYukseklik = duraklar.length * adim + 40;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [for (final c in renkler) c.withValues(alpha: 0.82)],
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            height: baslikYukseklik,
            child: _DonemBasligi(donem: donem, vurgu: vurgu),
          ),
          SizedBox(
            height: yolYukseklik,
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                Offset merkez(int i) => Offset(w * xOran(baslangicIndex + i), adim * i + adim / 2);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _YolPainter(
                          noktalar: [for (var i = 0; i < duraklar.length; i++) merkez(i)],
                          tamamlanan: [for (final d in duraklar) bitti.contains(d.id)],
                          ust: Offset(w * xOran(baslangicIndex == 0 ? 0 : baslangicIndex - 1), -30),
                          alt: Offset(w * xOran(baslangicIndex + duraklar.length), yolYukseklik + 30),
                          vurgu: vurgu,
                        ),
                      ),
                    ),
                    for (var i = 0; i < duraklar.length; i++)
                      _DugumYerlesim(
                        merkez: merkez(i),
                        genislik: w,
                        durak: duraklar[i],
                        genelIndex: baslangicIndex + i,
                        tamam: bitti.contains(duraklar[i].id),
                        siradaki: baslangicIndex + i == siradaki,
                        vurgu: vurgu,
                        sira: i,
                        onTap: () => onTap(baslangicIndex + i),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DonemBasligi extends StatelessWidget {
  const _DonemBasligi({required this.donem, required this.vurgu});

  final SiyerDonem donem;
  final Color vurgu;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: vurgu.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [vurgu.withValues(alpha: 0.5), vurgu.withValues(alpha: 0.08)]),
              ),
              child: Icon(SiyerRenk.donemIkon(donem.renk), color: Colors.white, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    donem.baslik,
                    style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    donem.alt,
                    style: TextStyle(color: vurgu, fontSize: 13, fontWeight: FontWeight.w600),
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

/// Düğümleri birleştiren yumuşak yol: geçilen kısım altın, kalanı kesik çizgi.
class _YolPainter extends CustomPainter {
  _YolPainter({
    required this.noktalar,
    required this.tamamlanan,
    required this.ust,
    required this.alt,
    required this.vurgu,
  });

  final List<Offset> noktalar;
  final List<bool> tamamlanan;
  final Offset ust;
  final Offset alt;
  final Color vurgu;

  Path _egri(Offset a, Offset b) {
    final orta = (a.dy + b.dy) / 2;
    return Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(a.dx, orta, b.dx, orta, b.dx, b.dy);
  }

  void _kesik(Canvas c, Path p, Paint paint) {
    for (final m in p.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        c.drawPath(m.extractPath(d, math.min(d + 14, m.length)), paint);
        d += 24;
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final tum = [ust, ...noktalar, alt];
    final kesik = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.22);
    final altin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: [Color(0xFFF1D592), SiyerRenk.altinKoyu],
      ).createShader(Offset.zero & size);
    final parilti = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..color = SiyerRenk.altin.withValues(alpha: 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    for (var i = 0; i < tum.length - 1; i++) {
      final p = _egri(tum[i], tum[i + 1]);
      // Segment i: (önceki düğüm → bu düğüm). Hedef düğüm tamamlandıysa altın.
      final hedefIndex = i; // tum[i+1] = noktalar[i]
      final gecildi = hedefIndex < tamamlanan.length && tamamlanan[hedefIndex] && (i == 0 || tamamlanan[i - 1]);
      if (gecildi) {
        canvas.drawPath(p, parilti);
        canvas.drawPath(p, altin);
      } else {
        _kesik(canvas, p, kesik);
      }
    }
  }

  @override
  bool shouldRepaint(_YolPainter o) =>
      o.noktalar.length != noktalar.length || !_esit(o.tamamlanan, tamamlanan) || o.ust != ust;

  static bool _esit(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Düğüm + yanındaki etiket; ekrana ilk gelişte yaylanarak belirir.
class _DugumYerlesim extends StatelessWidget {
  const _DugumYerlesim({
    required this.merkez,
    required this.genislik,
    required this.durak,
    required this.genelIndex,
    required this.tamam,
    required this.siradaki,
    required this.vurgu,
    required this.sira,
    required this.onTap,
  });

  final Offset merkez;
  final double genislik;
  final SiyerDurak durak;
  final int genelIndex;
  final bool tamam;
  final bool siradaki;
  final Color vurgu;
  final int sira;
  final VoidCallback onTap;

  static const _cap = 84.0;

  @override
  Widget build(BuildContext context) {
    // Etiket, düğümün boş kalan tarafına.
    final x = merkez.dx / genislik;
    final sagda = x < 0.5 || (x == 0.5 && genelIndex % 8 == 0);
    final etiketGenislik = genislik * (x == 0.5 ? 0.36 : 0.46);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: merkez.dx - _cap / 2,
          top: merkez.dy - _cap / 2,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 700 + sira * 90),
            curve: Interval((sira * 90) / (700 + sira * 90), 1, curve: Curves.elasticOut),
            builder: (context, t, child) => Transform.scale(
              scale: 0.4 + 0.6 * t,
              child: Opacity(opacity: t.clamp(0, 1), child: child),
            ),
            child: _Dugum(durak: durak, tamam: tamam, siradaki: siradaki, vurgu: vurgu, onTap: onTap, cap: _cap),
          ),
        ),
        Positioned(
          left: sagda ? merkez.dx + _cap / 2 + 12 : null,
          right: sagda ? null : genislik - (merkez.dx - _cap / 2 - 12),
          top: merkez.dy - 34,
          width: etiketGenislik,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 600 + sira * 90),
            curve: Interval((sira * 90) / (600 + sira * 90), 1, curve: Curves.easeOutCubic),
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(offset: Offset((sagda ? -16 : 16) * (1 - t), 0), child: child),
            ),
            child: GestureDetector(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: sagda ? CrossAxisAlignment.start : CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: (tamam ? SiyerRenk.altin : vurgu).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      durak.miladi,
                      style: TextStyle(
                        color: tamam ? SiyerRenk.altin : vurgu,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    durak.baslik,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: sagda ? TextAlign.start : TextAlign.end,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    durak.yer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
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

class _Dugum extends StatefulWidget {
  const _Dugum({
    required this.durak,
    required this.tamam,
    required this.siradaki,
    required this.vurgu,
    required this.onTap,
    required this.cap,
  });

  final SiyerDurak durak;
  final bool tamam;
  final bool siradaki;
  final Color vurgu;
  final VoidCallback onTap;
  final double cap;

  @override
  State<_Dugum> createState() => _DugumState();
}

class _DugumState extends State<_Dugum> with SingleTickerProviderStateMixin {
  late final AnimationController _nabiz = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool _basili = false;

  @override
  void initState() {
    super.initState();
    if (widget.siradaki) _nabiz.repeat();
  }

  @override
  void didUpdateWidget(_Dugum old) {
    super.didUpdateWidget(old);
    if (widget.siradaki && !_nabiz.isAnimating) _nabiz.repeat();
    if (!widget.siradaki && _nabiz.isAnimating) _nabiz.stop();
  }

  @override
  void dispose() {
    _nabiz.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cap = widget.cap;
    final foto = geziGorselAsset(widget.durak.gorsel);
    final l = context.l10n;
    return GestureDetector(
      onTapDown: (_) => setState(() => _basili = true),
      onTapCancel: () => setState(() => _basili = false),
      onTapUp: (_) => setState(() => _basili = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _basili ? 0.9 : 1,
        duration: const Duration(milliseconds: 120),
        child: SizedBox(
          width: cap,
          height: cap,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Sıradaki durak: genişleyen halkalar.
              if (widget.siradaki)
                AnimatedBuilder(
                  animation: _nabiz,
                  builder: (context, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      for (final k in [0.0, 0.5])
                        Builder(
                          builder: (context) {
                            final t = (_nabiz.value + k) % 1;
                            return Container(
                              width: cap * (1 + t * 0.7),
                              height: cap * (1 + t * 0.7),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: SiyerRenk.altin.withValues(alpha: (1 - t) * 0.6), width: 3),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              // Alt gölge (3B "basılabilir" his).
              Positioned(
                top: 6,
                child: Container(
                  width: cap,
                  height: cap,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.tamam ? const Color(0xFF8A6A24) : Colors.black.withValues(alpha: 0.45),
                  ),
                ),
              ),
              Container(
                width: cap,
                height: cap,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: widget.tamam
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFF6DFA0), SiyerRenk.altinKoyu],
                        )
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [const Color(0xFF2A2F5A), const Color(0xFF151933).withValues(alpha: 0.95)],
                        ),
                  border: Border.all(
                    color: widget.siradaki ? SiyerRenk.altin : widget.vurgu.withValues(alpha: 0.55),
                    width: widget.siradaki ? 3.5 : 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (widget.tamam || widget.siradaki ? SiyerRenk.altin : widget.vurgu).withValues(alpha: 0.35),
                      blurRadius: 18,
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (foto != null && !widget.tamam)
                      Opacity(opacity: 0.55, child: Image.asset(foto, fit: BoxFit.cover, cacheWidth: 200)),
                    if (foto != null && !widget.tamam)
                      DecoratedBox(decoration: BoxDecoration(color: const Color(0xFF151933).withValues(alpha: 0.35))),
                    Icon(
                      siyerIkon(widget.durak.ikon),
                      size: 34,
                      color: widget.tamam ? const Color(0xFF3A2A0C) : Colors.white,
                      shadows: const [Shadow(color: Colors.black45, blurRadius: 6)],
                    ),
                  ],
                ),
              ),
              if (widget.tamam)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF1C4A3E),
                      border: Border.all(color: SiyerRenk.altin, width: 2),
                    ),
                    child: const Icon(Icons.check_rounded, color: SiyerRenk.altin, size: 18),
                  ),
                ),
              // "BAŞLA" balonu.
              if (widget.siradaki)
                Positioned(
                  top: -34,
                  child: AnimatedBuilder(
                    animation: _nabiz,
                    builder: (context, child) =>
                        Transform.translate(offset: Offset(0, -3 * math.sin(_nabiz.value * 2 * math.pi)), child: child),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: SiyerRenk.altin,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 3))],
                      ),
                      child: Text(
                        widget.durak.id == 'dogum' ? l.siyerStart : l.siyerContinue,
                        style: const TextStyle(
                          color: Color(0xFF14102E),
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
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

/// Yolun sonu: salavat ve kaynak notu.
class _Kapanis extends StatelessWidget {
  const _Kapanis({required this.tamam});

  final bool tamam;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xD11C4A3E), Color(0xFF041615)],
        ),
      ),
      child: Column(
        children: [
          Icon(tamam ? Icons.workspace_premium_rounded : Icons.light_mode_rounded, color: SiyerRenk.altin, size: 46),
          const SizedBox(height: 10),
          Text(
            tamam ? l.siyerFinishTitle : l.siyerEndTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          const Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Amiri', fontSize: 24, color: SiyerRenk.altin, height: 1.6),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l.siyerSalavat,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 22),
          Text(
            l.siyerSource,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11.5, height: 1.5),
          ),
        ],
      ),
    );
  }
}
