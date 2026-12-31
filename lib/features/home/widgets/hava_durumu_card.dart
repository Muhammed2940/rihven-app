import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../services/hava_durumu_service.dart';

/// Ana sayfa: Mekke ve Medine'nin anlık hava durumu. Dokununca 5 günlük tahmin.
/// Görünüm döviz kartıyla aynı (beyaz, 20 köşe, hafif gölge).
class HavaDurumuCard extends StatefulWidget {
  const HavaDurumuCard({super.key});

  @override
  State<HavaDurumuCard> createState() => _HavaDurumuCardState();
}

class _HavaDurumuCardState extends State<HavaDurumuCard> {
  HavaDurumu? _hava;
  bool _yukleniyor = true;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    if (_hava == null) {
      final ob = await HavaDurumuService.onbellek();
      if (mounted && ob != null) setState(() => _hava = ob);
    }
    setState(() => _yukleniyor = true);
    final h = await HavaDurumuService.getir();
    if (!mounted) return;
    setState(() {
      _hava = h ?? _hava;
      _yukleniyor = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final h = _hava;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: h == null ? null : () => _tahminGoster(context, h),
          child: Ink(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (h == null)
                  SizedBox(
                    height: 96,
                    child: Center(
                      child: _yukleniyor
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(t.weatherUnavailable, style: const TextStyle(color: AppColors.textMuted)),
                    ),
                  )
                else
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _SehirHucresi(ad: t.commonMecca, hava: h.mekke),
                        ),
                        const VerticalDivider(width: 20, thickness: 1, color: AppColors.divider),
                        Expanded(
                          child: _SehirHucresi(ad: t.commonMedina, hava: h.medine),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        h == null ? '' : '${t.weatherSource} · ${t.weatherUpdated(_saat(context, h.cekildi))}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: t.homeRefresh,
                      onPressed: _yukleniyor ? null : _yukle,
                      icon: const Icon(Icons.refresh_rounded, size: 20, color: AppColors.textMuted),
                    ),
                    if (h != null)
                      TextButton(onPressed: () => _tahminGoster(context, h), child: Text(t.weatherForecast)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Bugünse yalnız saat; eski (çevrimdışı) veride gün de gösterilir.
  String _saat(BuildContext context, DateTime t) {
    final bugun = DateUtils.isSameDay(t, DateTime.now());
    return DateFormat(bugun ? 'HH:mm' : 'd MMM HH:mm', Localizations.localeOf(context).toLanguageTag()).format(t);
  }

  void _tahminGoster(BuildContext context, HavaDurumu h) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _TahminSayfasi(hava: h),
    );
  }
}

class _SehirHucresi extends StatelessWidget {
  const _SehirHucresi({required this.ad, required this.hava});

  final String ad;
  final SehirHavasi hava;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final d = havaGorunumu(context, hava.kod, gunduz: hava.gunduz);
    final b = hava.bugun;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ad,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(d.ikon, size: 34, color: d.renk),
            const SizedBox(width: 8),
            Text(
              '${hava.sicaklik.round()}°',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.1),
            ),
          ],
        ),
        Text(
          d.ad,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.text),
        ),
        if (b != null)
          Text(
            '↑${b.max.round()}°  ↓${b.min.round()}°',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.goldDark),
          ),
        const SizedBox(height: 2),
        Text(
          '${t.weatherFeels('${hava.hissedilen.round()}')} · ${t.weatherHumidity('${hava.nem}')}',
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

/// Alttan açılan 5 günlük tahmin + sağlık ipuçları.
class _TahminSayfasi extends StatelessWidget {
  const _TahminSayfasi({required this.hava});

  final HavaDurumu hava;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final ipuclari = _ipuclari(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              t.weatherForecast,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.text),
            ),
            const SizedBox(height: 10),
            _sehir(context, t.commonMecca, hava.mekke),
            const SizedBox(height: 12),
            _sehir(context, t.commonMedina, hava.medine),
            for (final ip in ipuclari)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(ip.$1, size: 20, color: AppColors.goldDark),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(ip.$2, style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.text)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<(IconData, String)> _ipuclari(BuildContext context) {
    final t = context.l10n;
    final gunler = [...hava.mekke.gunler, ...hava.medine.gunler];
    if (gunler.isEmpty) return const [];
    final enSicak = gunler.map((g) => g.max).reduce((a, b) => a > b ? a : b);
    final enSoguk = gunler.map((g) => g.min).reduce((a, b) => a < b ? a : b);
    final enUv = gunler.map((g) => g.uv ?? 0).reduce((a, b) => a > b ? a : b);
    return [
      if (enSicak >= 38) (Icons.local_drink_rounded, t.weatherHeatTip),
      if (enUv >= 8) (Icons.wb_sunny_rounded, t.weatherUvTip),
      if (enSoguk <= 14) (Icons.nights_stay_rounded, t.weatherColdTip),
    ];
  }

  Widget _sehir(BuildContext context, String ad, SehirHavasi s) {
    final t = context.l10n;
    final dil = Localizations.localeOf(context).toLanguageTag();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  ad,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ),
              Text(
                t.weatherWind(s.ruzgar.round().toString()),
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < s.gunler.length; i++)
            Builder(
              builder: (context) {
                final g = s.gunler[i];
                final d = havaGorunumu(context, g.kod);
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    border: i == s.gunler.length - 1
                        ? null
                        : const Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 92,
                        child: Text(
                          i == 0 ? t.weatherToday : DateFormat('EEEE', dil).format(g.tarih),
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.text),
                        ),
                      ),
                      Icon(d.ikon, size: 22, color: d.renk),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          d.ad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                        ),
                      ),
                      Text(
                        g.uv == null ? '' : t.weatherUv(g.uv!.round().toString()),
                        style: const TextStyle(fontSize: 11.5, color: AppColors.goldDark, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${g.max.round()}° / ${g.min.round()}°',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.text),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// WMO hava kodu → ikon, renk ve çevrilmiş ad.
({IconData ikon, Color renk, String ad}) havaGorunumu(BuildContext context, int kod, {bool gunduz = true}) {
  final t = context.l10n;
  if (kod == 0) {
    return gunduz
        ? (ikon: Icons.wb_sunny_rounded, renk: AppColors.gold, ad: t.weatherClear)
        : (ikon: Icons.nightlight_round, renk: AppColors.goldDark, ad: t.weatherClear);
  }
  if (kod <= 2) {
    return (
      ikon: gunduz ? Icons.wb_cloudy_rounded : Icons.nights_stay_rounded,
      renk: AppColors.gold,
      ad: t.weatherPartlyCloudy,
    );
  }
  if (kod == 3) return (ikon: Icons.cloud_rounded, renk: AppColors.textMuted, ad: t.weatherCloudy);
  if (kod == 45 || kod == 48) return (ikon: Icons.foggy, renk: AppColors.textMuted, ad: t.weatherFog);
  if (kod >= 51 && kod <= 57) return (ikon: Icons.grain_rounded, renk: AppColors.emerald700, ad: t.weatherDrizzle);
  if ((kod >= 61 && kod <= 67) || (kod >= 80 && kod <= 82)) {
    return (ikon: Icons.water_drop_rounded, renk: AppColors.emerald700, ad: t.weatherRain);
  }
  if ((kod >= 71 && kod <= 77) || kod == 85 || kod == 86) {
    return (ikon: Icons.ac_unit_rounded, renk: AppColors.emerald700, ad: t.weatherSnow);
  }
  if (kod >= 95) return (ikon: Icons.thunderstorm_rounded, renk: AppColors.bordo, ad: t.weatherThunder);
  return (ikon: Icons.cloud_rounded, renk: AppColors.textMuted, ad: t.weatherCloudy);
}
