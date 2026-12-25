import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/gezi_gorselleri.dart';

/// Koyu başlık çubuğunda okunur "hap" sekmeler (Gezilecek Yerler, Harem Kapıları, Otel ve Restoran).
PreferredSizeWidget hapSekmeler(List<String> etiketler) => PreferredSize(
  preferredSize: const Size.fromHeight(58),
  child: Container(
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
    child: TabBar(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      labelColor: AppColors.emerald800,
      unselectedLabelColor: Colors.white,
      labelStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
      unselectedLabelStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
      labelPadding: EdgeInsets.zero,
      tabs: [
        for (final e in etiketler)
          Tab(
            height: 40,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(e)),
          ),
      ],
    ),
  ),
);

/// Fotoğraf üstünde yarı saydam koyu "cam" rozet.
class CamRozet extends StatelessWidget {
  const CamRozet({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.goldLight),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste başındaki fotoğraflı afiş: Mescid-i Haram / Mescid-i Nebevî fotoğrafı (Gezilecek Yerler'deki
/// gömülü görseller), üstünde başlık, Arapça ad ve cam rozetler.
class MescitAfisi extends StatelessWidget {
  const MescitAfisi({
    super.key,
    required this.yerId,
    required this.baslik,
    required this.arapca,
    this.rozetler = const [],
    this.yukseklik = 132,
  });

  /// `gezi_gorselleri` anahtarı: `mescid_i_haram` veya `mescid_i_nebevi`.
  final String yerId;
  final String baslik;
  final String arapca;
  final List<CamRozet> rozetler;
  final double yukseklik;

  @override
  Widget build(BuildContext context) {
    final asset = geziGorselAsset(yerId);
    return Container(
      height: yukseklik,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (asset != null)
            Image.asset(asset, fit: BoxFit.cover, errorBuilder: (_, _, _) => const _Zemin())
          else
            const _Zemin(),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerEnd,
                end: AlignmentDirectional.centerStart,
                colors: [Colors.black.withValues(alpha: 0.05), AppColors.emerald900.withValues(alpha: 0.88)],
              ),
            ),
          ),
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 14,
            top: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (rozetler.isNotEmpty) ...[Wrap(spacing: 6, runSpacing: 6, children: rozetler), const Spacer()],
                Text(
                  baslik,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    arapca,
                    maxLines: 1,
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      color: AppColors.goldLight,
                      fontSize: 16,
                      height: 1.4,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                    ),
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

class _Zemin extends StatelessWidget {
  const _Zemin();

  @override
  Widget build(BuildContext context) =>
      const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.primaryGradient));
}

/// Kapı kartlarındaki kemerli rozet: zümrüt gradyan üstünde altın sivri kemer çizgisi,
/// içinde kapı numarası (yoksa kapı ikonu).
class KemerRozet extends StatelessWidget {
  const KemerRozet({super.key, required this.no, this.genislik = 64, this.yukseklik = 78, this.vurgu = false});

  final String? no;
  final double genislik;
  final double yukseklik;

  /// Ana kapılarda altın zemin.
  final bool vurgu;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: genislik,
      height: yukseklik,
      child: CustomPaint(
        painter: _KemerPainter(vurgu: vurgu),
        child: Padding(
          padding: EdgeInsets.only(top: yukseklik * 0.28, left: 6, right: 6, bottom: 6),
          child: Center(
            child: no == null
                ? Icon(Icons.door_front_door_rounded, color: vurgu ? AppColors.emerald900 : Colors.white, size: 24)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      no!,
                      style: TextStyle(
                        color: vurgu ? AppColors.emerald900 : Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _KemerPainter extends CustomPainter {
  _KemerPainter({required this.vurgu});

  final bool vurgu;

  /// Sivri (Osmanlı/Memlük) kemerli kapı silueti.
  Path _kemer(Size s, double iceri) {
    final w = s.width - iceri * 2;
    final h = s.height - iceri;
    final x0 = iceri;
    final omuz = iceri + h * 0.42; // kemerin başladığı yükseklik
    return Path()
      ..moveTo(x0, s.height)
      ..lineTo(x0, omuz)
      ..quadraticBezierTo(x0, iceri + h * 0.08, x0 + w / 2, iceri)
      ..quadraticBezierTo(x0 + w, iceri + h * 0.08, x0 + w, omuz)
      ..lineTo(x0 + w, s.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final dis = _kemer(size, 0);
    final rect = Offset.zero & size;
    canvas.drawPath(
      dis,
      Paint()
        ..shader =
            (vurgu
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.goldLight, AppColors.gold],
                      )
                    : const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.emerald600, AppColors.emerald800],
                      ))
                .createShader(rect),
    );
    // İç kemer çizgisi.
    canvas.drawPath(
      _kemer(size, 5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = vurgu ? AppColors.emerald900.withValues(alpha: 0.45) : AppColors.goldLight.withValues(alpha: 0.85),
    );
    // Kemer tepesinde küçük sekiz köşeli yıldız.
    final c = Offset(size.width / 2, size.height * 0.2);
    final r = size.width * 0.075;
    final yildiz = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : r * 0.55;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? yildiz.moveTo(p.dx, p.dy) : yildiz.lineTo(p.dx, p.dy);
    }
    yildiz.close();
    canvas.drawPath(yildiz, Paint()..color = vurgu ? AppColors.emerald900.withValues(alpha: 0.7) : AppColors.goldLight);
  }

  @override
  bool shouldRepaint(_KemerPainter old) => old.vurgu != vurgu;
}
