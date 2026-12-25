import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../home/widgets/ezan_vakitleri.dart';
import '../services/diyanet_vakit_service.dart';

/// Ana sayfa ezan kaydırıcısındaki Türkiye kartı: seçili il/ilçenin bugünkü vakitleri,
/// seçim yoksa "Konum seç" çağrısı. Dokununca Namaz Vakitleri ekranı açılır.
class TurkiyeVakitKarti extends StatelessWidget {
  const TurkiyeVakitKarti({super.key, this.bare = false});

  /// Ana sayfa üst alanında zeminsiz çizim (bkz. [PrayerTimesCard.bare]).
  final bool bare;

  static const _bos = [
    MapEntry('İmsak', ''),
    MapEntry('Güneş', ''),
    MapEntry('Öğle', ''),
    MapEntry('İkindi', ''),
    MapEntry('Akşam', ''),
    MapEntry('Yatsı', ''),
  ];

  @override
  Widget build(BuildContext context) {
    final svc = DiyanetVakitService.instance;
    void ac() => Navigator.of(context).pushNamed('/namaz-vakitleri');
    return ListenableBuilder(
      listenable: Listenable.merge([svc.secili, svc.bugun]),
      builder: (context, _) {
        final k = svc.secili.value;
        if (k == null) return _SecimKarti(onTap: ac, bare: bare);
        final b = svc.bugun.value;
        return PrayerTimesCard(
          city: k.etiket,
          title: k.etiket,
          times: b?.entries ?? _bos,
          hicri: b?.hicri,
          day: b?.day,
          onTap: ac,
          bare: bare,
        );
      },
    );
  }
}

class _SecimKarti extends StatelessWidget {
  const _SecimKarti({required this.onTap, this.bare = false});
  final VoidCallback onTap;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (bare) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 26), child: _icerik(l)),
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.55), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        padding: const EdgeInsets.all(18),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -6,
              top: 0,
              child: Icon(FlutterIslamicIcons.solidMosque, size: 110, color: Colors.white.withValues(alpha: 0.10)),
            ),
            _icerik(l),
          ],
        ),
      ),
    );
  }

  Widget _icerik(AppLocalizations l) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.location_on_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                l.vakitCardEmptyTitle,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l.vakitCardEmptyBody,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13.5, height: 1.35),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(14)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.edit_location_alt_rounded, size: 18, color: AppColors.onAccent),
              const SizedBox(width: 6),
              Text(
                l.vakitCardChoose,
                style: const TextStyle(color: AppColors.onAccent, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
