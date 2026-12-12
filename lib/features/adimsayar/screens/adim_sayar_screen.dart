import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../services/adim_servisi.dart';

/// Adım Sayar: günlük adım (hedef halkası), mesafe, kalori, yürüme süresi, son 7 gün.
class AdimSayarScreen extends StatefulWidget {
  const AdimSayarScreen({super.key});

  @override
  State<AdimSayarScreen> createState() => _AdimSayarScreenState();
}

class _AdimSayarScreenState extends State<AdimSayarScreen> {
  final _s = AdimServisi.instance;

  @override
  void initState() {
    super.initState();
    _s.baslat();
  }

  String get _dil => Localizations.localeOf(context).toLanguageTag();

  String _sure(int sn) {
    final t = context.l10n;
    final s = sn ~/ 3600, d = (sn % 3600) ~/ 60;
    return s > 0 ? t.adimHourMin(s, d) : t.adimMin(d);
  }

  Future<void> _hedefSec() async {
    final t = context.l10n;
    final secim = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Text(t.adimGoalTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.text)),
            const SizedBox(height: 8),
            for (final h in const [5000, 8000, 10000, 15000, 20000])
              ListTile(
                leading: Icon(h == _s.hedef ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: AppColors.primary),
                title: Text(t.adimSteps(NumberFormat.decimalPattern(_dil).format(h))),
                onTap: () => Navigator.pop(ctx, h),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (secim != null) await _s.hedefAyarla(secim);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.infoCardPedometer),
        actions: [IconButton(tooltip: t.adimGoalTitle, onPressed: _hedefSec, icon: const Icon(Icons.flag_rounded))],
      ),
      body: ListenableBuilder(
        listenable: _s,
        builder: (context, _) {
          if (_s.durum == AdimDurum.izinYok) return _bilgi(Icons.directions_walk_rounded, t.adimNoPermission, t.adimOpenSettings, _s.izinAyarlariniAc);
          if (_s.durum == AdimDurum.sensorYok) return _bilgi(Icons.sensors_off_rounded, t.adimNoSensor, null, null);
          final sayi = NumberFormat.decimalPattern(_dil);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
            children: [
              _halka(sayi),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: _kutu(Icons.straighten_rounded, t.adimDistance, NumberFormat('0.00', _dil).format(_s.mesafeKm), 'km')),
                  const SizedBox(width: 10),
                  Expanded(child: _kutu(Icons.local_fire_department_rounded, t.adimCalories, sayi.format(_s.kalori.round()), 'kcal')),
                  const SizedBox(width: 10),
                  Expanded(child: _kutu(Icons.timer_rounded, t.adimDuration, _sure(_s.yurumeSaniye), '')),
                ],
              ),
              InfoSectionLabel(t.adimLast7, icon: Icons.bar_chart_rounded),
              InfoCardBox(padding: const EdgeInsets.fromLTRB(10, 18, 10, 8), child: SizedBox(height: 190, child: _grafik(sayi))),
              const SizedBox(height: 10),
              InfoCardBox(
                child: Row(
                  children: [
                    const InfoIconBadge(Icons.insights_rounded),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t.adimDailyAvg, style: const TextStyle(fontSize: 14.5, color: AppColors.text))),
                    Text(t.adimSteps(sayi.format(_s.gunlukOrtalama)),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              InfoNote(t.adimNote, icon: Icons.info_outline_rounded),
            ],
          );
        },
      ),
    );
  }

  Widget _halka(NumberFormat sayi) {
    final t = context.l10n;
    final oran = (_s.bugun / math.max(1, _s.hedef)).clamp(0.0, 1.0);
    return Center(
      child: SizedBox(
        width: 220,
        height: 220,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: 1,
              strokeWidth: 16,
              valueColor: const AlwaysStoppedAnimation(AppColors.primaryLight),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: oran),
              duration: const Duration(milliseconds: 700),
              builder: (_, v, _) => CircularProgressIndicator(
                value: v,
                strokeWidth: 16,
                strokeCap: StrokeCap.round,
                valueColor: AlwaysStoppedAnimation(oran >= 1 ? AppColors.gold : AppColors.primary),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_s.yuruyor ? Icons.directions_walk_rounded : Icons.accessibility_new_rounded,
                      color: AppColors.goldDark, size: 28),
                  Text(sayi.format(_s.bugun),
                      style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.1)),
                  Text(t.adimStepsWord, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  Text(t.adimGoalOf(sayi.format(_s.hedef)),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.goldDark)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kutu(IconData icon, String baslik, String deger, String birim) {
    return InfoCardBox(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 24),
          const SizedBox(height: 6),
          FittedBox(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: deger, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text)),
                if (birim.isNotEmpty)
                  TextSpan(text: ' $birim', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ]),
            ),
          ),
          const SizedBox(height: 2),
          Text(baslik, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _grafik(NumberFormat sayi) {
    final gunler = _s.son7Gun;
    final enCok = gunler.fold<int>(_s.hedef, (m, e) => math.max(m, e.$2)).toDouble();
    return BarChart(
      BarChartData(
        maxY: enCok * 1.1,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.emerald800,
            getTooltipItem: (g, _, rod, _) =>
                BarTooltipItem(sayi.format(rod.toY.round()), const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= gunler.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(DateFormat.E(_dil).format(gunler[i].$1),
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: i == gunler.length - 1 ? FontWeight.w800 : FontWeight.w500,
                          color: i == gunler.length - 1 ? AppColors.primary : AppColors.textMuted)),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < gunler.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: gunler[i].$2.toDouble(),
                width: 18,
                borderRadius: BorderRadius.circular(6),
                color: gunler[i].$2 >= _s.hedef ? AppColors.gold : (i == gunler.length - 1 ? AppColors.primary : AppColors.sage),
              ),
            ]),
        ],
      ),
    );
  }

  Widget _bilgi(IconData icon, String metin, String? dugme, VoidCallback? onTap) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: AppColors.primary),
              const SizedBox(height: 14),
              Text(metin, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.4, color: AppColors.text)),
              if (dugme != null) ...[
                const SizedBox(height: 16),
                ElevatedButton(onPressed: onTap, child: Text(dugme)),
              ],
            ],
          ),
        ),
      );
}
