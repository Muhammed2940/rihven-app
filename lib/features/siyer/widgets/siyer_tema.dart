import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

/// Siyer Atlası'nın kendine has gece/çöl teması (uygulamanın ana tasarımından bilerek ayrı).
class SiyerRenk {
  SiyerRenk._();

  static const gece = Color(0xFF070B1E);
  static const altin = Color(0xFFE2C27F);
  static const altinKoyu = Color(0xFFC6993B);
  static const kagit = Color(0xFFFBF5E6);
  static const murekkep = Color(0xFF2A2118);

  /// Dönem zemini (üstten alta).
  static List<Color> donem(String renk) => switch (renk) {
    'fecr' => const [Color(0xFF0D0F2B), Color(0xFF2B1F4A), Color(0xFF5B3557)],
    'gece' => const [Color(0xFF070B1E), Color(0xFF0C1433), Color(0xFF131D45)],
    'col' => const [Color(0xFF2A1A12), Color(0xFF6B4322), Color(0xFFA8743A)],
    _ => const [Color(0xFF041615), Color(0xFF0B2B26), Color(0xFF1C4A3E)],
  };

  /// Dönemin vurgu rengi (düğüm halkası, etiket).
  static Color vurgu(String renk) => switch (renk) {
    'fecr' => const Color(0xFFF0B184),
    'gece' => const Color(0xFF9DB4FF),
    'col' => const Color(0xFFF4D9A1),
    _ => const Color(0xFF8EE0B5),
  };

  static IconData donemIkon(String renk) => switch (renk) {
    'fecr' => Icons.wb_twilight_rounded,
    'gece' => Icons.nightlight_round,
    'col' => Icons.route_rounded,
    _ => FlutterIslamicIcons.solidMosque,
  };
}

IconData siyerIkon(String ad) => switch (ad) {
  'yildiz' => Icons.auto_awesome_rounded,
  'cadir' => Icons.festival_rounded,
  'ay' => Icons.nightlight_round,
  'deve' => Icons.route_rounded,
  'el' => Icons.handshake_rounded,
  'ev' => Icons.home_rounded,
  'kabe' => FlutterIslamicIcons.solidKaaba,
  'kitap' => FlutterIslamicIcons.solidQuran2,
  'kalp' => Icons.favorite_rounded,
  'dag' => Icons.landscape_rounded,
  'kalkan' => Icons.shield_rounded,
  'zincir' => Icons.link_off_rounded,
  'dua' => FlutterIslamicIcons.solidPrayer,
  'hilal' => FlutterIslamicIcons.solidCrescentMoon,
  'magara' => Icons.filter_hdr_rounded,
  'cami' => FlutterIslamicIcons.solidMosque,
  'kazma' => Icons.construction_rounded,
  'kalem' => Icons.history_edu_rounded,
  'mektup' => Icons.mail_rounded,
  'kale' => Icons.castle_rounded,
  'gunes' => Icons.wb_sunny_rounded,
  'nur' => Icons.light_mode_rounded,
  _ => Icons.circle,
};

/// Yavaşça parıldayan yıldızlı gökyüzü.
class YildizliGok extends StatefulWidget {
  const YildizliGok({super.key, this.adet = 120, this.tohum = 7});

  final int adet;
  final int tohum;

  @override
  State<YildizliGok> createState() => _YildizliGokState();
}

class _YildizliGokState extends State<YildizliGok> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, _) => CustomPaint(painter: _YildizPainter(widget.adet, widget.tohum, _a.value)),
      ),
    );
  }
}

class _YildizPainter extends CustomPainter {
  _YildizPainter(this.adet, this.tohum, this.t);

  final int adet;
  final int tohum;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(tohum);
    final p = Paint();
    for (var i = 0; i < adet; i++) {
      final x = r.nextDouble() * size.width;
      final y = r.nextDouble() * size.height;
      final boy = 0.6 + r.nextDouble() * 1.6;
      final faz = r.nextDouble();
      final parlak = 0.25 + 0.75 * (0.5 + 0.5 * math.sin((t + faz) * 2 * math.pi));
      p.color = Color.fromRGBO(255, 246, 220, 0.15 + 0.55 * parlak * r.nextDouble());
      canvas.drawCircle(Offset(x, y), boy, p);
    }
  }

  @override
  bool shouldRepaint(_YildizPainter o) => o.t != t;
}
