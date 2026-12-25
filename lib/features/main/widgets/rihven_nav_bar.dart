import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';

class RihvenNavItem {
  const RihvenNavItem({required this.icon, required this.activeIcon, required this.label});

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Rıhven alt menüsü: petrol yeşili zemin; seçili sekmenin arkasına altın çizgili bir
/// mihrap kemeri kayar, simge kemerin içinde yükselir ve altında küçük bir yıldız parlar.
/// Etiketler her zaman görünür (yaşlı kullanıcı simgeyi tahmin etmek zorunda kalmasın).
class RihvenNavBar extends StatelessWidget {
  const RihvenNavBar({super.key, required this.items, required this.currentIndex, required this.onTap});

  final List<RihvenNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _yukseklik = 70.0;
  static const _sure = Duration(milliseconds: 520);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppColors.petrolGradient,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [BoxShadow(color: Color(0x33052E35), blurRadius: 18, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _yukseklik,
          child: LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth / items.length;
              final rtl = Directionality.of(context) == TextDirection.rtl;
              final sira = rtl ? items.length - 1 - currentIndex : currentIndex;
              return Stack(
                children: [
                  // Kayan mihrap kemeri.
                  AnimatedPositioned(
                    duration: _sure,
                    curve: Curves.easeOutBack,
                    left: sira * w + (w - 58) / 2,
                    top: 6,
                    width: 58,
                    height: 44,
                    child: const CustomPaint(painter: _KemerPainter()),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _Sekme(
                            item: items[i],
                            secili: i == currentIndex,
                            onTap: () {
                              if (i != currentIndex) HapticFeedback.selectionClick();
                              onTap(i);
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Sekme extends StatelessWidget {
  const _Sekme({required this.item, required this.secili, required this.onTap});

  final RihvenNavItem item;
  final bool secili;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: secili,
      button: true,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightColor: Colors.transparent,
        splashColor: AppColors.goldLight.withValues(alpha: 0.15),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            // Seçili simge kemerin içinde yukarı kalkar ve büyür.
            AnimatedSlide(
              duration: RihvenNavBar._sure,
              curve: Curves.easeOutBack,
              offset: secili ? const Offset(0, -0.12) : Offset.zero,
              child: AnimatedScale(
                duration: RihvenNavBar._sure,
                curve: Curves.easeOutBack,
                scale: secili ? 1.15 : 1,
                child: Icon(
                  secili ? item.activeIcon : item.icon,
                  size: 25,
                  color: secili ? AppColors.goldLight : Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: secili ? FontWeight.w800 : FontWeight.w500,
                color: secili ? AppColors.goldLight : Colors.white.withValues(alpha: 0.72),
              ),
              child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            // Seçilince beliren küçük sekiz köşeli yıldız.
            AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: secili ? 1 : 0,
              child: AnimatedScale(
                duration: RihvenNavBar._sure,
                curve: Curves.elasticOut,
                scale: secili ? 1 : 0.2,
                child: const SizedBox(width: 9, height: 9, child: CustomPaint(painter: _YildizPainter())),
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

/// Sivri mihrap kemeri: hafif altın dolgu + altın kenar.
class _KemerPainter extends CustomPainter {
  const _KemerPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.45)
      ..quadraticBezierTo(0, h * 0.12, w * 0.5, 0)
      ..quadraticBezierTo(w, h * 0.12, w, h * 0.45)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.goldLight.withValues(alpha: 0.32), AppColors.goldLight.withValues(alpha: 0.04)],
        ).createShader(Offset.zero & s),
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.goldLight, AppColors.goldLight.withValues(alpha: 0)],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Sekiz köşeli yıldız (iki üst üste kare).
class _YildizPainter extends CustomPainter {
  const _YildizPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()..color = AppColors.goldLight;
    final r = Rect.fromCenter(center: s.center(Offset.zero), width: s.width * 0.72, height: s.height * 0.72);
    canvas.drawRect(r, paint);
    canvas.save();
    canvas.translate(s.width / 2, s.height / 2);
    canvas.rotate(0.785398);
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
