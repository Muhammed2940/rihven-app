import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../data/ihram_asamalari.dart';

/// Telbiyeyi her söyleyişte dokunulan sayaç. Hedef [kTelbiyeHedef] tekrar.
class TelbiyeSayaci extends StatefulWidget {
  const TelbiyeSayaci({super.key});

  @override
  State<TelbiyeSayaci> createState() => _TelbiyeSayaciState();
}

class _TelbiyeSayaciState extends State<TelbiyeSayaci> {
  int _sayi = 0;

  void _artir() {
    setState(() => _sayi++);
    if (_sayi == kTelbiyeHedef) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final oran = (_sayi / kTelbiyeHedef).clamp(0.0, 1.0);
    final tamam = _sayi >= kTelbiyeHedef;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.mint, AppColors.goldSoft],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: oran,
                    strokeWidth: 6,
                    backgroundColor: AppColors.surface,
                    color: tamam ? AppColors.gold : AppColors.primary,
                  ),
                ),
                Text(
                  '$_sayi',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Telbiye sayacı',
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.text, fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  tamam
                      ? 'Telbiyeyi $kTelbiyeHedef kez söylediniz. Salavat getirip dua edebilirsiniz.'
                      : 'Her söyleyişte dokunun ($_sayi / $kTelbiyeHedef).',
                  style: const TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textMuted),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _artir,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        icon: const Icon(Icons.touch_app_outlined, size: 18),
                        label: const Text('Lebbeyk'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Sıfırla',
                      onPressed: _sayi == 0 ? null : () => setState(() => _sayi = 0),
                      icon: const Icon(Icons.refresh_rounded),
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
