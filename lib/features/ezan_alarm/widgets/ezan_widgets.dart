import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Ezan hatırlatıcısı ekranlarının ortak parçaları (Vakit Ayetleri ekranıyla aynı dil).
class EzanKart extends StatelessWidget {
  const EzanKart({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class EzanRozet extends StatelessWidget {
  const EzanRozet(this.icon, {super.key, this.size = 42});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(size * 0.31)),
    child: Icon(icon, color: AppColors.goldLight, size: size * 0.52),
  );
}

class EzanBaslik extends StatelessWidget {
  const EzanBaslik(this.text, this.icon, {super.key});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4, top: 4),
    child: Row(
      children: [
        Icon(icon, size: 17, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primary),
          ),
        ),
      ],
    ),
  );
}

class EzanNot extends StatelessWidget {
  const EzanNot({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(14)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.goldDark, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.45, color: AppColors.text)),
        ),
      ],
    ),
  );
}

/// Küçük etiket (ör. "Uygulamada", "Sabah ezanı").
class EzanEtiket extends StatelessWidget {
  const EzanEtiket(this.text, {super.key, this.renk = AppColors.goldDark, this.zemin = AppColors.goldSoft});

  final String text;
  final Color renk;
  final Color zemin;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: zemin, borderRadius: BorderRadius.circular(8)),
    child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: renk)),
  );
}
