import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:latlong2/latlong.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/data/gezilecek_yerler_data.dart';
import '../../info_screen/screens/gezi_detay_screen.dart';
import '../../info_screen/widgets/gezi_widgets.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../models/cuma_bilgisi.dart';
import '../models/haremeyn_program.dart';
import '../services/cuma_service.dart';
import '../services/haremeyn_service.dart';
import 'hutbe_okuyucu_screen.dart';

/// Cuma namazı: bu Cuma'nın hatibi, haftanın hutbesi, haftalık imam programı ve yakındaki camiler.
///
/// Veri iki kaynaktan birleşir:
/// - Otomatik: thegatetoharamain.com (haftalık imam tablosu + Cuma hutbesi yazıları).
/// - Elle: süper adminin `content/cuma`'ya girdiği bilgi (o haftaya aitse önceliklidir).
/// Mekke / Medine sekmeleri; ekran her zaman Mekke ile açılır.
class CumaScreen extends StatefulWidget {
  const CumaScreen({super.key});

  @override
  State<CumaScreen> createState() => _CumaScreenState();
}

class _CumaScreenState extends State<CumaScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  LatLng? _konum;
  bool _konumBitti = false;
  HaremeynProgram? _program;
  bool _programYukleniyor = true;

  @override
  void initState() {
    super.initState();
    GeziKonum.al().then((k) {
      if (!mounted) return;
      setState(() {
        _konum = k;
        _konumBitti = true;
      });
    });
    _programYukle();
  }

  Future<void> _programYukle({bool zorla = false}) async {
    // Önce önbellek: ekran hemen dolsun; sonra gerekiyorsa ağ.
    if (_program == null) {
      final ob = await HaremeynService.onbellek();
      if (mounted && ob != null) setState(() => _program = ob);
    }
    final p = await HaremeynService.getir(zorla: zorla);
    if (!mounted) return;
    setState(() {
      _program = p ?? _program;
      _programYukleniyor = false;
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.cumaTitle),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.surface,
          unselectedLabelColor: AppColors.mint,
          indicatorColor: AppColors.accent,
          indicatorWeight: 3,
          dividerColor: Colors.transparent,
          tabs: [Tab(text: t.commonMecca), Tab(text: t.commonMedina)],
        ),
      ),
      body: StreamBuilder<CumaBilgisi>(
        stream: CumaService.izle(),
        initialData: const CumaBilgisi(),
        builder: (context, snap) {
          final bilgi = snap.data ?? const CumaBilgisi();
          return TabBarView(
            controller: _tabs,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final s in CumaSehir.values)
                RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => _programYukle(zorla: true),
                  child: _SehirSekmesi(
                    sehir: s,
                    elle: bilgi.of(s),
                    program: _program,
                    programYukleniyor: _programYukleniyor,
                    konum: _konum,
                    konumBitti: _konumBitti,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SehirSekmesi extends StatelessWidget {
  const _SehirSekmesi({
    required this.sehir,
    required this.elle,
    required this.program,
    required this.programYukleniyor,
    required this.konum,
    required this.konumBitti,
  });

  final CumaSehir sehir;
  final CumaSehirBilgisi elle;
  final HaremeynProgram? program;
  final bool programYukleniyor;
  final LatLng? konum;
  final bool konumBitti;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final otoHutbe = program?.sonHutbe(sehir);
    final elleGecerli = !elle.eski;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        _ImamKarti(sehir: sehir, elle: elle, otoHutbe: otoHutbe),
        if (elle.eski && otoHutbe?.buHafta != true && !elle.bos)
          InfoNote(t.cumaStaleNote(_tarihYazisi(context, cumaTarihi(elle.tarih)!)), warning: true),
        // Hutbe: o haftaya ait elle girilmiş bilgi varsa o, yoksa sitedeki son hutbe.
        if (elleGecerli && elle.hutbeVar) ...[
          InfoSectionLabel(t.cumaSermonLabel, icon: Icons.menu_book_rounded),
          _HutbeKarti(baslik: elle.hutbeBaslik, ozet: elle.hutbeOzet),
        ] else if (otoHutbe != null) ...[
          InfoSectionLabel(
            otoHutbe.buHafta ? t.cumaSermonLabel : t.cumaLastSermon(_kisaTarih(context, otoHutbe.tarih)),
            icon: Icons.menu_book_rounded,
          ),
          _HutbeKarti(
            baslik: otoHutbe.baslik,
            hatip: otoHutbe.hatip,
            ozet: otoHutbe.ozet,
            oku: otoHutbe.bloklar.isEmpty ? null : () => HutbeOkuyucuScreen.ac(context, otoHutbe),
          ),
        ] else ...[
          InfoSectionLabel(t.cumaSermonLabel, icon: Icons.menu_book_rounded),
          _HutbeKarti(bos: !programYukleniyor),
        ],
        // Hutbe arşivi: aynı şehrin önceki hutbeleri (uygulama içinde, çevirisiyle okunur).
        ...() {
          final onceki = [
            for (final h in program?.hutbeler ?? const <CumaHutbesi>[])
              if (h.sehir == sehir && !identical(h, otoHutbe) && h.bloklar.isNotEmpty) h,
          ];
          if (onceki.isEmpty) return const <Widget>[];
          return <Widget>[
            InfoSectionLabel(t.cumaArchive, icon: Icons.history_rounded),
            InfoCardBox(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final h in onceki)
                    ListTile(
                      leading: const Icon(Icons.menu_book_rounded, color: AppColors.primary),
                      title: Text(_tarihYazisi(context, h.tarih),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text)),
                      subtitle: h.hatip.isEmpty
                          ? null
                          : Text(h.hatip, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => HutbeOkuyucuScreen.ac(context, h),
                    ),
                ],
              ),
            ),
          ];
        }(),
        InfoSectionLabel(t.cumaScheduleTitle, icon: Icons.event_note_rounded),
        _ProgramKarti(sehir: sehir, program: program, yukleniyor: programYukleniyor),
        const SizedBox(height: 4),
        InfoNote(t.cumaCrowdNote, icon: Icons.groups_rounded),
        InfoSectionLabel(t.cumaNearbyTitle, icon: FlutterIslamicIcons.solidMosque),
        if (konumBitti && konum == null) InfoNote(t.cumaNearbyNoLocation, icon: Icons.location_off_rounded),
        for (final c in _camiler()) _CamiSatiri(yer: c.$1, mesafe: c.$2),
      ],
    );
  }

  /// Şehrin camileri; konum varsa yakından uzağa.
  List<(GeziYeri, double?)> _camiler() {
    final bolge = sehir == CumaSehir.mekke ? GeziBolge.mekke : GeziBolge.medine;
    final list = [
      for (final y in geziYerleriOf(bolge))
        if (y.tur == GeziTur.mescid || y.tur == GeziTur.kabe) (y, konum == null ? null : distanceMeters(konum!, y.konum)),
    ];
    if (konum != null) list.sort((a, b) => a.$2!.compareTo(b.$2!));
    return list;
  }
}

String _dil(BuildContext context) => Localizations.localeOf(context).toLanguageTag();

String _tarihYazisi(BuildContext context, DateTime d) => DateFormat('d MMMM y, EEEE', _dil(context)).format(d);

String _kisaTarih(BuildContext context, DateTime d) => DateFormat('d MMMM', _dil(context)).format(d);

/// Üstteki zümrüt kart: tarih, mescit ve imam/hatip.
class _ImamKarti extends StatelessWidget {
  const _ImamKarti({required this.sehir, required this.elle, required this.otoHutbe});

  final CumaSehir sehir;
  final CumaSehirBilgisi elle;
  final CumaHutbesi? otoHutbe;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final elleImam = !elle.eski && (elle.imam.isNotEmpty || elle.imamAr.isNotEmpty);
    final otoHatip = otoHutbe != null && otoHutbe!.buHafta && otoHutbe!.hatip.isNotEmpty;
    final tarih = (elle.tarih.isNotEmpty && !elle.eski) ? cumaTarihi(elle.tarih)! : buCuma();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: kInfoCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(FlutterIslamicIcons.solidMosque, color: AppColors.gold, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sehir == CumaSehir.mekke ? t.cumaMosqueMecca : t.cumaMosqueMedina,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.cumaThisFriday(_tarihYazisi(context, tarih)),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.gold.withValues(alpha: 0.45)),
          const SizedBox(height: 14),
          Text(
            (elleImam || !otoHatip ? t.cumaImamLabel : t.cumaKhatibLabel).toUpperCase(),
            style: const TextStyle(color: AppColors.goldLight, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          if (elleImam) ...[
            if (elle.imam.isNotEmpty)
              Text(elle.imam, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            if (elle.imamAr.isNotEmpty)
              Text(
                elle.imamAr,
                textDirection: TextDirection.rtl,
                style: const TextStyle(fontFamily: 'Amiri', color: AppColors.goldLight, fontSize: 20, height: 1.6),
              ),
          ] else if (otoHatip)
            Text(otoHutbe!.hatip, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold))
          else ...[
            Text(t.cumaImamUnknown, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14.5)),
            const SizedBox(height: 6),
            Text(t.cumaImamNotYet,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

class _HutbeKarti extends StatelessWidget {
  const _HutbeKarti({
    this.baslik = '',
    this.ozet = '',
    this.hatip = '',
    this.oku,
    this.bos = false,
  });

  final String baslik;
  final String ozet;
  final String hatip;

  /// Tam metni uygulama içinde (çevirisiyle) açar.
  final VoidCallback? oku;

  /// true: "henüz eklenmedi"; false ve içerik boş: yükleniyor.
  final bool bos;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    if (baslik.isEmpty && ozet.isEmpty) {
      return InfoCardBox(
        child: bos
            ? Text(t.cumaSermonEmpty, style: const TextStyle(fontSize: 14, color: AppColors.textMuted))
            : const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (baslik.isNotEmpty)
            Text(baslik, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: AppColors.text, height: 1.3)),
          if (hatip.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.record_voice_over_rounded, size: 16, color: AppColors.goldDark),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(t.cumaKhatib(hatip),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.goldDark)),
                ),
              ],
            ),
          ],
          if (ozet.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(ozet, style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.text)),
          ],
          if (oku != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ElevatedButton.icon(
                onPressed: oku,
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: Text(t.cumaSermonOpen),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Haftalık beş vakit imam tablosu (imam + yedek imam).
class _ProgramKarti extends StatelessWidget {
  const _ProgramKarti({required this.sehir, required this.program, required this.yukleniyor});

  final CumaSehir sehir;
  final HaremeynProgram? program;
  final bool yukleniyor;

  String _vakitAdi(BuildContext context, Vakit v) {
    final t = context.l10n;
    return switch (v) {
      Vakit.sabah => t.cumaPrayerSabah,
      Vakit.ogle => t.cumaPrayerOgle,
      Vakit.ikindi => t.cumaPrayerIkindi,
      Vakit.aksam => t.cumaPrayerAksam,
      Vakit.yatsi => t.cumaPrayerYatsi,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final p = program;
    final satirlar = p?.of(sehir) ?? const <VakitImami>[];
    if (satirlar.isEmpty) {
      return InfoCardBox(
        child: yukleniyor
            ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
            : Text(t.cumaScheduleEmpty, style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textMuted)),
      );
    }
    final kisa = DateFormat('d MMMM', _dil(context));
    return InfoCardBox(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p!.baslangic != null && p.bitis != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(Icons.date_range_rounded, size: 16, color: AppColors.goldDark),
                  const SizedBox(width: 6),
                  Text(t.cumaScheduleRange(kisa.format(p.baslangic!), kisa.format(p.bitis!)),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.goldDark)),
                ],
              ),
            ),
          for (var i = 0; i < satirlar.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: i == satirlar.length - 1 ? null : const Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 64,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
                    child: Text(_vakitAdi(context, satirlar[i].vakit),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(satirlar[i].imam,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text)),
                        if (satirlar[i].yedek.isNotEmpty)
                          Text(t.cumaBackup(satirlar[i].yedek),
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(
            t.cumaSource(DateFormat('d MMMM, HH:mm', _dil(context)).format((p.guncellendi ?? p.cekildi).toLocal())),
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Cami satırı: dokununca gezi detayı, sağda yol tarifi.
class _CamiSatiri extends StatelessWidget {
  const _CamiSatiri({required this.yer, required this.mesafe});

  final GeziYeri yer;
  final double? mesafe;

  @override
  Widget build(BuildContext context) {
    final m = mesafe;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GeziDetayScreen(yerId: yer.id))),
          child: InfoCardBox(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              children: [
                InfoIconBadge(yer.tur == GeziTur.kabe ? FlutterIslamicIcons.solidKaaba : FlutterIslamicIcons.solidMosque),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(yer.ad.of(context),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
                      const SizedBox(height: 2),
                      Text(yer.altBaslik.of(context),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                      if (m != null) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            InfoChip(formatDistance(m), icon: Icons.near_me_rounded, strong: true),
                            if (m < 5000) InfoChip(walkMinutes(m), icon: Icons.directions_walk_rounded),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.infoDirections,
                  color: AppColors.primary,
                  icon: const Icon(Icons.directions_rounded),
                  onPressed: () => openDirections(context, yer.konum.latitude, yer.konum.longitude),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
