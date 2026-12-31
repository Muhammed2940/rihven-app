import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/hicri_data.dart';

/// Hicri takvim: Ümmü'l-Kurâ tablosuna göre hesaplanmış ay görünümü + yaklaşan dini günler.
/// Hesaplanmış tarih resmî hilal ilanı gibi gösterilmez (şartname §9): ±1 gün notu.
class HicriTakvimScreen extends StatefulWidget {
  const HicriTakvimScreen({super.key, this.baslik, this.showBack = true, this.ustBolum = const []});

  /// Takvim sekmesinde farklı başlık ve en üstte kişisel tarihler gösterilir.
  final String? baslik;
  final bool showBack;
  final List<Widget> ustBolum;

  @override
  State<HicriTakvimScreen> createState() => _HicriTakvimScreenState();
}

class _HicriTakvimScreenState extends State<HicriTakvimScreen> {
  late final DateTime _bugun;
  late final HijriCalendar _bugunH;
  late int _yil;
  late int _ay;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _bugun = DateTime(n.year, n.month, n.day);
    _bugunH = HijriCalendar.fromDate(_bugun);
    _yil = _bugunH.hYear;
    _ay = _bugunH.hMonth;
  }

  void _kaydir(int fark) {
    var y = _yil, m = _ay + fark;
    if (m < 1) {
      m = 12;
      y--;
    } else if (m > 12) {
      m = 1;
      y++;
    }
    if (y < 1356 || y > 1500) return;
    setState(() {
      _yil = y;
      _ay = m;
    });
  }

  String get _dil => Localizations.localeOf(context).toLanguageTag();

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final yaklasan = yaklasanDiniGunler(bugun: _bugun);
    return Scaffold(
      appBar: AppBar(title: Text(widget.baslik ?? t.hicriTitle), automaticallyImplyLeading: widget.showBack),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ...widget.ustBolum,
          _bugunKarti(),
          const SizedBox(height: 14),
          _ayKarti(),
          InfoSectionLabel(t.hicriUpcoming, icon: Icons.event_available_rounded),
          for (final (g, tarih, yil) in yaklasan) _diniGunSatiri(g, tarih, yil),
          const SizedBox(height: 8),
          InfoNote(t.hicriMethodNote, icon: Icons.info_outline_rounded),
        ],
      ),
    );
  }

  Widget _bugunKarti() {
    final t = context.l10n;
    final h = _bugunH;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: kInfoCardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.hicriToday.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.goldLight,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${h.hDay} ${kHicriAylar[h.hMonth - 1].of(context)} ${h.hYear}',
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat('d MMMM y, EEEE', _dil).format(_bugun),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13.5),
                ),
              ],
            ),
          ),
          Text(
            '${h.hDay}',
            style: TextStyle(
              color: AppColors.gold.withValues(alpha: 0.9),
              fontSize: 54,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ayKarti() {
    final cevir = HijriCalendar();
    final ilk = cevir.hijriToGregorian(_yil, _ay, 1);
    final uzunluk = HijriCalendar.fromDate(ilk).lengthOfMonth;
    final bosluk = (ilk.weekday - DateTime.monday) % 7; // Pazartesi başlangıç
    final ozel = {
      for (final g in kDiniGunler)
        if (g.ay == _ay) g.gun: g,
    };
    // Hafta günü başlıkları: 2024-01-01 Pazartesi.
    final gunAdlari = [for (var i = 0; i < 7; i++) DateFormat.E(_dil).format(DateTime(2024, 1, 1 + i))];
    final miladiAralik =
        '${DateFormat('d MMM', _dil).format(ilk)} – '
        '${DateFormat('d MMM y', _dil).format(ilk.add(Duration(days: uzunluk - 1)))}';

    return InfoCardBox(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(onPressed: () => _kaydir(-1), icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${kHicriAylar[_ay - 1].of(context)} $_yil',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    Text(miladiAralik, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ],
                ),
              ),
              IconButton(onPressed: () => _kaydir(1), icon: const Icon(Icons.chevron_right_rounded)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final g in gunAdlari)
                Expanded(
                  child: Text(
                    g,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.82,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (var i = 0; i < bosluk; i++) const SizedBox.shrink(),
              for (var d = 1; d <= uzunluk; d++) _gunHucresi(d, ilk.add(Duration(days: d - 1)), ozel[d]),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gunHucresi(int hGun, DateTime miladi, DiniGun? ozel) {
    final bugun = miladi == _bugun;
    final cuma = miladi.weekday == DateTime.friday;
    return Tooltip(
      message: ozel?.ad.of(context) ?? '',
      child: Container(
        decoration: BoxDecoration(
          color: bugun ? AppColors.primary : (ozel != null ? AppColors.goldSoft : null),
          borderRadius: BorderRadius.circular(10),
          border: ozel != null && !bugun ? Border.all(color: AppColors.gold.withValues(alpha: 0.6)) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$hGun',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: bugun ? Colors.white : (cuma ? AppColors.primary : AppColors.text),
              ),
            ),
            Text(
              '${miladi.day}',
              style: TextStyle(fontSize: 10.5, color: bugun ? Colors.white70 : AppColors.textMuted),
            ),
            if (ozel != null)
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: bugun ? Colors.white : AppColors.gold, shape: BoxShape.circle),
              ),
          ],
        ),
      ),
    );
  }

  Widget _diniGunSatiri(DiniGun g, DateTime tarih, int yil) {
    final t = context.l10n;
    final kalan = tarih.difference(_bugun).inDays;
    return InfoCardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          Container(
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(10)),
            child: Column(
              children: [
                Text(
                  '${g.gun}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.goldDark),
                ),
                Text(
                  kHicriAylar[g.ay - 1].of(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9.5, color: AppColors.goldDark),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  g.ad.of(context),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                Text(
                  '${DateFormat('d MMMM y, EEEE', _dil).format(tarih)}${g.geceOnce ? ' · ${t.hicriEveBefore}' : ''}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Text(
            kalan == 0 ? t.hicriTodayShort : t.hicriDaysLeft(kalan),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}
