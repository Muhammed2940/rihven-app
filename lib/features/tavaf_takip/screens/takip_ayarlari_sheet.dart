import 'package:flutter/material.dart';

import '../../../core/config/magaza_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/takip_metinleri.dart';
import '../services/tavaf_takip_kontrolcu.dart';

/// Demo hızları.
const kDemoHizlari = [1.0, 4.0, 10.0, 30.0];

/// Takip ayarları: demo hızı, GPS doğruluk eşiği, titreşim ve kısa açıklama.
Future<void> takipAyarlariniGoster(BuildContext context, TavafTakipKontrolcu k) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      maxChildSize: 0.92,
      builder: (ctx, scroll) => ListenableBuilder(
        listenable: k,
        builder: (ctx, _) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            InfoSectionLabel(TakipMetin.ayarlar, icon: Icons.tune_rounded),
            if (kDemoKonum) InfoCardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(TakipMetin.demoHizi,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                  const SizedBox(height: 8),
                  DemoHizSecici(secili: k.demoHizi, onSec: k.demoHiziAyarla),
                  const SizedBox(height: 8),
                  Text(TakipMetin.demoAciklama, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                ],
              ),
            ),
            InfoCardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(TakipMetin.dogrulukEsigi,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                      ),
                      InfoChip('±${k.dogrulukEsigi.round()} m', strong: true),
                    ],
                  ),
                  Slider(
                    value: k.dogrulukEsigi,
                    min: 10,
                    max: 50,
                    divisions: 8,
                    onChanged: k.dogrulukEsigiAyarla,
                  ),
                  Text(TakipMetin.dogrulukEsigiAciklama(k.dogrulukEsigi),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.4)),
                ],
              ),
            ),
            InfoCardBox(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: k.titresim,
                onChanged: k.titresimAyarla,
                title: Text(TakipMetin.titresim, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(TakipMetin.titresimAciklama, style: const TextStyle(fontSize: 12.5)),
              ),
            ),
            InfoSectionLabel(TakipMetin.nasilCalisir, icon: Icons.help_outline_rounded),
            InfoNote(TakipMetin.nasilCalisirMetin),
          ],
        ),
      ),
    ),
  );
}

/// 1x / 4x / 10x / 30x seçici.
class DemoHizSecici extends StatelessWidget {
  const DemoHizSecici({super.key, required this.secili, required this.onSec, this.kompakt = false});

  final double secili;
  final ValueChanged<double> onSec;
  final bool kompakt;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: kompakt ? MainAxisSize.min : MainAxisSize.max,
      children: [
        for (final h in kDemoHizlari)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: GestureDetector(
              onTap: () => onSec(h),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(horizontal: kompakt ? 8 : 14, vertical: kompakt ? 4 : 8),
                decoration: BoxDecoration(
                  color: h == secili ? AppColors.gold : Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: h == secili ? AppColors.gold : AppColors.divider),
                ),
                child: Text('${h.toInt()}x',
                    style: TextStyle(
                      fontSize: kompakt ? 11.5 : 13.5,
                      fontWeight: FontWeight.w800,
                      color: h == secili ? AppColors.onAccent : AppColors.primaryDark,
                    )),
              ),
            ),
          ),
      ],
    );
  }
}
