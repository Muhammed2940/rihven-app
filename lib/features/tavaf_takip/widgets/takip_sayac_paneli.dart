import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/takip_metinleri.dart';

/// Yedi şavt göstergesi, büyük sayı ve elle düzeltme (−, +, sıfırla).
class TakipSayacPaneli extends StatelessWidget {
  const TakipSayacPaneli({
    super.key,
    required this.mevcut,
    required this.ilerleme,
    required this.altYazi,
    required this.onArttir,
    required this.onAzalt,
    required this.onSifirla,
    this.sifirlaMetni = 'Sıfırla',
    this.toplam = 7,
  });

  final int mevcut;

  /// 0-7 sürekli ilerleme (devam eden şavtın doluluğu için).
  final double ilerleme;
  final String altYazi;
  final VoidCallback onArttir;
  final VoidCallback onAzalt;
  final VoidCallback onSifirla;
  final String sifirlaMetni;
  final int toplam;

  @override
  Widget build(BuildContext context) {
    final bitti = mevcut >= toplam;
    final kesir = (ilerleme - mevcut).clamp(0.0, 1.0);
    return InfoCardBox(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= toplam; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _Nokta(
                    no: i,
                    dolu: i <= mevcut,
                    kismi: i == mevcut + 1 ? kesir : 0,
                    altin: bitti,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _YuvarlakDugme(
                ikon: Icons.remove_rounded,
                ipucu: TakipMetin.azalt,
                onTap: mevcut > 0 ? onAzalt : null,
              ),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$mevcut',
                            style: TextStyle(
                                fontSize: 44,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                color: bitti ? AppColors.goldDark : AppColors.primary)),
                        Text(' / $toplam', style: const TextStyle(fontSize: 16, color: AppColors.textMuted)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(altYazi,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.goldDark)),
                  ],
                ),
              ),
              _YuvarlakDugme(
                ikon: Icons.add_rounded,
                ipucu: TakipMetin.arttir,
                buyuk: true,
                onTap: bitti ? null : onArttir,
              ),
            ],
          ),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: mevcut > 0 ? onSifirla : null,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: Text(sifirlaMetni),
            ),
          ),
        ],
      ),
    );
  }
}

class _Nokta extends StatelessWidget {
  const _Nokta({required this.no, required this.dolu, required this.kismi, required this.altin});

  final int no;
  final bool dolu;
  final double kismi;
  final bool altin;

  @override
  Widget build(BuildContext context) {
    final renk = altin ? AppColors.gold : AppColors.primary;
    return SizedBox(
      width: 32,
      height: 32,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!dolu && kismi > 0)
            SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                value: kismi,
                strokeWidth: 3,
                color: AppColors.gold,
                backgroundColor: Colors.transparent,
              ),
            ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 27,
            height: 27,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dolu ? renk : AppColors.primaryLight),
            child: Text('$no',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: dolu ? Colors.white : AppColors.primary)),
          ),
        ],
      ),
    );
  }
}

class _YuvarlakDugme extends StatelessWidget {
  const _YuvarlakDugme({required this.ikon, required this.ipucu, required this.onTap, this.buyuk = false});

  final IconData ikon;
  final String ipucu;
  final VoidCallback? onTap;
  final bool buyuk;

  @override
  Widget build(BuildContext context) {
    final s = buyuk ? 64.0 : 48.0;
    final aktif = onTap != null;
    return Tooltip(
      message: ipucu,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Ink(
            width: s,
            height: s,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: buyuk && aktif ? AppColors.primaryGradient : null,
              color: buyuk ? (aktif ? null : AppColors.divider) : AppColors.primaryLight,
            ),
            child: Icon(ikon,
                size: buyuk ? 34 : 26,
                color: buyuk ? Colors.white : (aktif ? AppColors.primary : AppColors.textMuted)),
          ),
        ),
      ),
    );
  }
}
