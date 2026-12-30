import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/models/prayer_time_model.dart';
import '../../home/widgets/ezan_vakitleri.dart';
import '../models/vakit_konumu.dart';
import '../services/diyanet_vakit_service.dart';
import 'ezan_konum_sec_screen.dart';

/// Seçili il/ilçenin bugünkü ve önümüzdeki günlerin namaz vakitleri (Diyanet).
/// Konum seçilmemişse önce seçim ekranını açar.
class NamazVakitleriScreen extends StatefulWidget {
  const NamazVakitleriScreen({super.key});

  @override
  State<NamazVakitleriScreen> createState() => _NamazVakitleriScreenState();
}

class _NamazVakitleriScreenState extends State<NamazVakitleriScreen> {
  final _svc = DiyanetVakitService.instance;
  List<PrayerTimeModel> _gunler = const [];
  bool _yukleniyor = true;
  bool _hata = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _svc.baslat();
      if (!mounted) return;
      if (_svc.secili.value == null) {
        final ok = await _konumSec();
        if (!ok && mounted) Navigator.of(context).pop();
        return;
      }
      _yukle();
    });
  }

  Future<bool> _konumSec() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EzanKonumSecScreen()));
    if (ok == true && mounted) _yukle();
    return ok == true;
  }

  Future<void> _yukle({bool zorla = false}) async {
    final k = _svc.secili.value;
    if (k == null) return;
    setState(() {
      _yukleniyor = true;
      _hata = false;
    });
    try {
      final g = await _svc.vakitler(k.ilceId, zorla: zorla);
      if (!mounted) return;
      final bugun = DateTime.now();
      final s = '${bugun.year}-${bugun.month.toString().padLeft(2, '0')}-${bugun.day.toString().padLeft(2, '0')}';
      setState(() {
        _gunler = g.where((x) => x.date.compareTo(s) >= 0).toList();
        _yukleniyor = false;
      });
      await _svc.yenile();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yukleniyor = false;
        _hata = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l.vakitTitle),
        actions: [
          IconButton(
            tooltip: l.ezanAlarmTitle,
            icon: const Icon(Icons.alarm_rounded),
            onPressed: () => Navigator.of(context).pushNamed('/ezan-alarmi'),
          ),
          IconButton(tooltip: l.vakitChange, icon: const Icon(Icons.edit_location_alt_rounded), onPressed: _konumSec),
        ],
      ),
      body: ValueListenableBuilder<VakitKonumu?>(
        valueListenable: _svc.secili,
        builder: (context, k, _) {
          if (k == null || (_yukleniyor && _gunler.isEmpty)) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          if (_hata && _gunler.isEmpty) return _hataGovde();
          final bugun = _gunler.isEmpty ? null : _gunler.first;
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => _yukle(zorla: true),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                if (bugun != null)
                  SizedBox(
                    height: 200,
                    child: PrayerTimesCard(
                      city: k.etiket,
                      title: k.etiket,
                      times: bugun.entries,
                      hicri: bugun.hicri,
                      day: bugun.day,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_rounded, size: 15, color: AppColors.goldDark),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(l.vakitSource, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                _tablo(context),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _hataGovde() {
    final l = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(
              l.vakitLoadError,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _yukle(zorla: true),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l.vakitRetry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tablo(BuildContext context) {
    final l = context.l10n;
    final basliklar = ['', 'İmsak', 'Güneş', 'Öğle', 'İkindi', 'Akşam', 'Yatsı'];
    const hucre = TextStyle(fontSize: 12.5, color: AppColors.text, fontFeatures: [FontFeature.tabularFigures()]);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Row(
              children: [
                for (var i = 0; i < basliklar.length; i++)
                  Expanded(
                    flex: i == 0 ? 3 : 2,
                    child: Text(
                      i == 0 ? l.vakitDate : localizedPrayerName(context, basliklar[i]),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
          for (var r = 0; r < _gunler.length; r++)
            Container(
              color: r == 0
                  ? AppColors.mint
                  : _gunler[r].day == 'Cuma'
                  ? AppColors.goldSoft
                  : (r.isOdd ? AppColors.background : Colors.white),
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      _kisaTarih(_gunler[r]),
                      textAlign: TextAlign.center,
                      style: hucre.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  for (final e in _gunler[r].entries)
                    Expanded(
                      flex: 2,
                      child: Text(e.value, textAlign: TextAlign.center, style: hucre),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _kisaTarih(PrayerTimeModel g) {
    final t = DateTime.tryParse(g.date);
    if (t == null) return g.date;
    return DateFormat('d MMM', localeProvider.locale.languageCode).format(t);
  }
}
