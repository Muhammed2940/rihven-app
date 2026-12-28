import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../dualar/widgets/dualar_widgets.dart';
import '../../ibadet/data/hicri_data.dart';
import '../../ilmihal/data/ilmihal_veri.dart';
import '../../ilmihal/screens/ilmihal_screen.dart';
import '../../ilmihal/widgets/ilmihal_bloklari.dart';
import '../../info_screen/screens/ihram_restrictions_screen.dart';
import '../../info_screen/widgets/info_widgets.dart' show InfoSectionLabel;
import '../data/hac_hazirlik.dart';
import '../data/hac_takvimi.dart';
import 'hac_hazirlik_screen.dart';

/// Hacı adayları için rehber: yılın hac takvimi, gün gün aşamalar, temel bilgiler,
/// hazırlık listesi ve ilgili ekranlar. İçerik `assets/ilmihal/hac_tr.json`.
class HacRehberiScreen extends StatelessWidget {
  const HacRehberiScreen({super.key});

  /// Zaman çizelgesinde yer almayan konular, bu sırayla "Temel Bilgiler"de.
  static const _temel = ['hac_nedir', 'hac_turleri', 'mikat_ihram', 'mekanlar', 'dualar', 'cezalar', 'dikkat'];

  static IconData ikon(String ad) => switch (ad) {
    'hac' => FlutterIslamicIcons.solidHadji,
    'tur' => Icons.alt_route_rounded,
    'ihram' => Icons.checkroom_rounded,
    'harita' => Icons.map_rounded,
    'dua' => FlutterIslamicIcons.solidPrayer,
    'uyari' => Icons.gavel_rounded,
    'kalkan' => Icons.health_and_safety_rounded,
    _ => IlmihalScreen.ikon(ad),
  };

  static void konuAc(BuildContext context, IlmihalKitap k, String id) {
    final i = k.konular.indexWhere((x) => x.id == id);
    if (i < 0) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => IlmihalKonuScreen(kitap: k, index: i)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final takvim = HacTakvimi.hesapla();
    return Scaffold(
      appBar: AppBar(title: Text(l.hacTitle)),
      body: FutureBuilder<IlmihalKitap>(
        future: IlmihalKitap.yukle('hac'),
        builder: (context, snap) {
          final k = snap.data;
          if (k == null) {
            return snap.hasError
                ? Center(child: Text('${snap.error}'))
                : const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          final temel = [
            for (final id in _temel)
              for (final x in k.konular)
                if (x.id == id) x,
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              const IlmihalTurkceNotu(),
              _TakvimKarti(takvim: takvim),
              const SizedBox(height: 10),
              Text(l.hacDateNote, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.4)),

              InfoSectionLabel(l.hacTimeline, icon: Icons.timeline_rounded),
              for (final a in HacAsama.values)
                _AsamaSatiri(
                  asama: a,
                  takvim: takvim,
                  son: a == HacAsama.values.last,
                  onTap: () => konuAc(context, k, a.konuId),
                ),

              InfoSectionLabel(l.hacBasics, icon: Icons.menu_book_rounded),
              for (var i = 0; i < temel.length; i++)
                DualarMenuRow(
                  icon: ikon(temel[i].ikon),
                  title: temel[i].baslik,
                  subtitle: temel[i].alt,
                  tone: i.isOdd ? DualarTone.gold : DualarTone.emerald,
                  onTap: () => konuAc(context, k, temel[i].id),
                ),

              InfoSectionLabel(l.hacChecklist, icon: Icons.checklist_rounded),
              const _HazirlikKarti(),

              InfoSectionLabel(l.hacRelated, icon: Icons.link_rounded),
              DualarMenuRow(
                icon: Icons.checkroom_rounded,
                title: l.ibadetEnterIhram,
                subtitle: l.ibadetEnterIhramSub,
                tone: DualarTone.gold,
                onTap: () => Navigator.pushNamed(context, '/ihrama-girme'),
              ),
              DualarMenuRow(
                icon: FlutterIslamicIcons.solidHadji,
                title: l.infoCardIhram,
                subtitle: l.ibadetIhramRulesSub,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const IhramRestrictionsScreen()),
                ),
              ),
              DualarMenuRow(
                icon: Icons.place_rounded,
                title: l.infoCardMiqat,
                subtitle: l.infoCardMiqatSub,
                tone: DualarTone.gold,
                onTap: () => Navigator.pushNamed(context, '/mikat'),
              ),
              DualarMenuRow(
                icon: FlutterIslamicIcons.solidKaaba,
                title: l.infoCardTawafSim,
                subtitle: l.infoCardTawafSimSub,
                onTap: () => Navigator.pushNamed(context, '/tavaf-simulasyonu'),
              ),
              DualarMenuRow(
                icon: Icons.route_rounded,
                title: l.infoCardRouteSim,
                subtitle: l.infoCardRouteSimSub,
                tone: DualarTone.gold,
                onTap: () => Navigator.pushNamed(context, '/rota-simulasyonu'),
              ),
              const SizedBox(height: 8),
              IlmihalKaynakKutusu(metin: k.kaynak),
            ],
          );
        },
      ),
    );
  }
}

/// Üst kart: yılın hac dönemi, Arefe tarihi ve geri sayım (ya da bugünkü aşama).
class _TakvimKarti extends StatelessWidget {
  const _TakvimKarti({required this.takvim});

  final HacTakvimi takvim;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final dil = Localizations.localeOf(context).languageCode;
    final tarihStr = DateFormat('d MMMM y, EEEE', dil).format(takvim.arefe);
    final bugun = takvim.bugunkuAsama;
    final kalan = takvim.arefeyeKalan;
    final durum = bugun != null
        ? l.hacTodayIs(_asamaAdi(context, bugun))
        : (kalan > 0 ? l.hacDaysLeft(kalan) : l.hacTodayIs(l.hacDay9));
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.hacYear('${takvim.hicriYil}'),
                  style: const TextStyle(color: AppColors.goldLight, fontSize: 13, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  durum,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, height: 1.25),
                ),
                const SizedBox(height: 6),
                Text(l.hacArafahDate(tarihStr), style: const TextStyle(color: Colors.white70, fontSize: 14)),
                const SizedBox(height: 10),
                Text(l.hacIntro, style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.45)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(FlutterIslamicIcons.solidHadji, size: 58, color: AppColors.goldLight.withValues(alpha: 0.9)),
        ],
      ),
    );
  }
}

String _asamaAdi(BuildContext context, HacAsama a) {
  final l = context.l10n;
  return switch (a) {
    HacAsama.terviye => l.hacDay8,
    HacAsama.arefe => l.hacDay9,
    HacAsama.muzdelife => l.hacNight,
    HacAsama.bayram => l.hacDay10,
    HacAsama.tesrik => l.hacDay11,
    HacAsama.veda => l.hacVeda,
  };
}

String _asamaAlt(BuildContext context, HacAsama a) {
  final l = context.l10n;
  return switch (a) {
    HacAsama.terviye => l.hacDay8Sub,
    HacAsama.arefe => l.hacDay9Sub,
    HacAsama.muzdelife => l.hacNightSub,
    HacAsama.bayram => l.hacDay10Sub,
    HacAsama.tesrik => l.hacDay11Sub,
    HacAsama.veda => l.hacVedaSub,
  };
}

/// Zaman çizelgesi satırı: solda gün rozeti ve dikey çizgi, sağda kart.
class _AsamaSatiri extends StatelessWidget {
  const _AsamaSatiri({required this.asama, required this.takvim, required this.son, required this.onTap});

  final HacAsama asama;
  final HacTakvimi takvim;
  final bool son;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final dil = Localizations.localeOf(context).languageCode;
    final ay = kHicriAylar[11].forCode(dil);
    final aralik = takvim.aralik(asama);
    final bugun = takvim.bugunkuAsama == asama;
    final z = asama.zilhicce;

    final String hicri;
    final String miladi;
    if (aralik == null || z == null) {
      hicri = '';
      miladi = l.hacVedaWhen;
    } else {
      final f = DateFormat('d MMMM', dil);
      final (a, b) = aralik;
      hicri = switch (asama) {
        HacAsama.muzdelife => '9→10 $ay',
        HacAsama.tesrik => '11–13 $ay',
        _ => '$z $ay',
      };
      miladi = a == b ? DateFormat('d MMMM, EEEE', dil).format(a) : '${f.format(a)} – ${f.format(b)}';
    }

    final renk = bugun ? AppColors.gold : AppColors.primary;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 46,
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  margin: const EdgeInsets.only(top: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [renk, renk.withValues(alpha: 0.75)]),
                    shape: BoxShape.circle,
                    boxShadow: bugun
                        ? [BoxShadow(color: AppColors.gold.withValues(alpha: 0.5), blurRadius: 12)]
                        : null,
                  ),
                  child: z == null || asama == HacAsama.muzdelife || asama == HacAsama.tesrik
                      ? Icon(_ikon(asama), color: Colors.white, size: 20)
                      : Text('$z', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                ),
                if (!son)
                  Expanded(
                    child: Container(width: 2, color: AppColors.primary.withValues(alpha: 0.25)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: bugun ? AppColors.gold : AppColors.divider, width: bugun ? 1.6 : 1),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (hicri.isNotEmpty)
                                    Text(
                                      hicri,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.goldDark,
                                      ),
                                    ),
                                  if (bugun) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.gold,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        l.hacTodayBadge,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _asamaAdi(context, asama),
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                              ),
                              Text(_asamaAlt(context, asama), style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                              const SizedBox(height: 4),
                              Text(
                                miladi,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.primary),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _ikon(HacAsama a) => switch (a) {
    HacAsama.muzdelife => Icons.nightlight_round,
    HacAsama.tesrik => Icons.scatter_plot_rounded,
    _ => FlutterIslamicIcons.solidKaaba,
  };
}

/// Hazırlık listesine giden kart; ilerleme çubuğuyla.
class _HazirlikKarti extends StatefulWidget {
  const _HazirlikKarti();

  @override
  State<_HazirlikKarti> createState() => _HazirlikKartiState();
}

class _HazirlikKartiState extends State<_HazirlikKarti> {
  final _depo = HacHazirlikDeposu.instance;

  @override
  void initState() {
    super.initState();
    _depo.yukle();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: _depo.isaretli,
      builder: (context, s, _) {
        final toplam = _depo.toplam;
        final yapilan = s.length.clamp(0, toplam);
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const HacHazirlikScreen())),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [AppColors.gold, AppColors.goldLight]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.luggage_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.hacChecklist,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: toplam == 0 ? 0 : yapilan / toplam,
                            minHeight: 7,
                            backgroundColor: AppColors.goldSoft,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.hacChecklistProgress(yapilan, toplam),
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
