import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/ihram_asamalari.dart';
import '../../../core/config/magaza_config.dart';
import '../services/ihram_konum_service.dart';

/// Konum kaynağı.
enum IhramKonumKaynagi { canli, demo }

/// Konum durumu kartı: kaynak seçimi, durum şeridi, en yakın mikat ve yön.
class IhramKonumKarti extends StatelessWidget {
  const IhramKonumKarti({
    super.key,
    required this.kaynak,
    required this.onKaynak,
    required this.sonuc,
    required this.yukleniyor,
    required this.izinYok,
    required this.onIzinIste,
    required this.niyetTamam,
    required this.bildirimAcik,
    required this.onBildirim,
    required this.demoSecici,
  });

  final IhramKonumKaynagi kaynak;
  final ValueChanged<IhramKonumKaynagi> onKaynak;
  final IhramKonumSonucu? sonuc;
  final bool yukleniyor;
  final bool izinYok;
  final VoidCallback onIzinIste;
  final bool niyetTamam;
  final bool bildirimAcik;
  final ValueChanged<bool> onBildirim;

  /// Demo modunda gösterilen konum seçici.
  final Widget demoSecici;

  @override
  Widget build(BuildContext context) {
    final durum = sonuc?.durum ?? IhramKonumDurumu.bilinmiyor;
    final metin = kDurumMetinleri[durum]!;
    return InfoCardBox(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Mağaza sürümünde yalnız canlı konum: seçici gizli.
          if (kDemoKonum) SegmentedButton<IhramKonumKaynagi>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: AppColors.mint,
              selectedForegroundColor: AppColors.primaryDark,
              foregroundColor: AppColors.textMuted,
              side: const BorderSide(color: AppColors.divider),
            ),
            segments: [
              ButtonSegment(value: IhramKonumKaynagi.canli, icon: const Icon(Icons.my_location_rounded, size: 18), label: Text(context.l10n.ihramLiveLocation)),
              ButtonSegment(value: IhramKonumKaynagi.demo, icon: const Icon(Icons.slideshow_rounded, size: 18), label: Text(context.l10n.ihramDemoLocation)),
            ],
            selected: {kaynak},
            onSelectionChanged: (s) => onKaynak(s.first),
          ),
          const SizedBox(height: 12),
          if (kaynak == IhramKonumKaynagi.demo) ...[demoSecici, const SizedBox(height: 12)],
          _DurumSeridi(durum: durum, metin: metin, yukleniyor: yukleniyor && sonuc == null),
          if (kaynak == IhramKonumKaynagi.canli && izinYok) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onIzinIste,
              icon: const Icon(Icons.location_on_outlined, size: 18),
              label: Text(context.l10n.ihramGrantLocation),
            ),
          ],
          if (sonuc != null) ...[
            const SizedBox(height: 12),
            _MikatBilgisi(sonuc: sonuc!),
            if (sonuc!.ucakta) ...[const SizedBox(height: 8), InfoNote(kUcaktaUyari.of(context), warning: true, icon: Icons.flight_rounded)],
            if (durum == IhramKonumDurumu.gecti && !niyetTamam) ...[
              const SizedBox(height: 8),
              InfoNote(mikatGecmeUyarisi.of(context), warning: true),
            ],
            if (durum == IhramKonumDurumu.harem && sonuc!.mescidiHaramYakin) ...[
              const SizedBox(height: 8),
              InfoNote(kMescidiHaramYakin.of(context), icon: Icons.mosque_outlined),
            ],
          ],
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: bildirimAcik,
            onChanged: onBildirim,
            title: Text(context.l10n.ihramNotifyTitle,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text)),
            subtitle: Text(context.l10n.ihramNotifySub,
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ),
        ],
      ),
    );
  }
}

class _DurumSeridi extends StatelessWidget {
  const _DurumSeridi({required this.durum, required this.metin, required this.yukleniyor});

  final IhramKonumDurumu durum;
  final IhramDurumMetni metin;
  final bool yukleniyor;

  @override
  Widget build(BuildContext context) {
    final (Color bas, Color son, Color vurgu) = switch (durum) {
      IhramKonumDurumu.bilinmiyor => (AppColors.krem, AppColors.surface, AppColors.textMuted),
      IhramKonumDurumu.uzak => (AppColors.mint, AppColors.surface, AppColors.primary),
      IhramKonumDurumu.yaklasiyor => (AppColors.goldSoft, AppColors.surface, AppColors.goldDark),
      IhramKonumDurumu.mikatta => (AppColors.goldLight, AppColors.goldSoft, AppColors.goldDark),
      IhramKonumDurumu.gecti => (AppColors.mint, AppColors.goldSoft, AppColors.primary),
      IhramKonumDurumu.harem => (AppColors.mint, AppColors.goldSoft, AppColors.primaryDark),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [bas, son], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: vurgu.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: AppColors.surface.withValues(alpha: 0.85), shape: BoxShape.circle),
            child: yukleniyor
                ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.4))
                : Icon(metin.ikon, color: vurgu, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(yukleniyor ? context.l10n.ihramGettingLocation : metin.baslik.of(context),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: vurgu)),
                const SizedBox(height: 3),
                Text(metin.aciklama.of(context), style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MikatBilgisi extends StatelessWidget {
  const _MikatBilgisi({required this.sonuc});

  final IhramKonumSonucu sonuc;

  @override
  Widget build(BuildContext context) {
    final yonAdi = IhramKonumService.yonAdi(sonuc.yon);
    final farkli = sonuc.ilgiliMikat != sonuc.enYakin && sonuc.durum == IhramKonumDurumu.gecti;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Kutucuk(
                ust: context.l10n.ihramNearestMiqat,
                deger: sonuc.enYakin.name.of(context),
                alt: IhramKonumService.mesafeYazisi(sonuc.enYakinMesafe),
                ikon: const Icon(Icons.flag_outlined, color: AppColors.primary, size: 20),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Kutucuk(
                ust: context.l10n.ihramMiqatDirection,
                deger: yonAdi,
                alt: '${sonuc.yon.round()}°',
                ikon: AnimatedRotation(
                  turns: sonuc.yon / 360,
                  duration: const Duration(milliseconds: 400),
                  child: const Icon(Icons.navigation_rounded, color: AppColors.gold, size: 22),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          farkli
              ? context.l10n.ihramYourMiqat(sonuc.ilgiliMikat.name.of(context))
              : context.l10n.ihramKaabaDistance(IhramKonumService.mesafeYazisi(sonuc.kabeMesafe)),
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.35),
        ),
      ],
    );
  }
}

class _Kutucuk extends StatelessWidget {
  const _Kutucuk({required this.ust, required this.deger, required this.alt, required this.ikon});

  final String ust;
  final String deger;
  final String alt;
  final Widget ikon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.krem,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.mint, shape: BoxShape.circle),
            child: ikon,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ust, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                Text(deger,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text)),
                Text(alt, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.primary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Demo konumu seçici: yatay çipler ve "Sonraki durak" düğmesi.
class DemoKonumSecici extends StatelessWidget {
  const DemoKonumSecici({super.key, required this.secili, required this.onSec});

  final int secili;
  final ValueChanged<int> onSec;

  @override
  Widget build(BuildContext context) {
    final d = kDemoKonumlari[secili];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kDemoKonumlari.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final k = kDemoKonumlari[i];
              final sec = i == secili;
              return ChoiceChip(
                selected: sec,
                onSelected: (_) => onSec(i),
                showCheckmark: false,
                avatar: Icon(k.ikon, size: 18, color: sec ? AppColors.onAccent : AppColors.primary),
                label: Text(k.ad.of(context)),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: sec ? AppColors.onAccent : AppColors.primaryDark,
                ),
                selectedColor: AppColors.goldLight,
                backgroundColor: AppColors.surface,
                side: BorderSide(color: sec ? AppColors.gold : AppColors.divider),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                '${d.ad.of(context)}: ${d.aciklama.of(context)}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              ),
            ),
            TextButton.icon(
              onPressed: () => onSec((secili + 1) % kDemoKonumlari.length),
              icon: const Icon(Icons.skip_next_rounded, size: 20),
              label: Text(context.l10n.ihramNextStop),
            ),
          ],
        ),
      ],
    );
  }
}
