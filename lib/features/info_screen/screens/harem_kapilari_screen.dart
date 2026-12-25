import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/harem_kapilari_data.dart';
import '../data/l10n_text.dart';
import '../widgets/info_widgets.dart';
import '../widgets/kapak_widgets.dart';

/// Mescid-i Haram ve Mescid-i Nebevî kapıları: üstte harita, altta aranabilir liste.
/// Haritadaki işarete dokununca ilgili kapı kartı açılır ve listede görünür hale gelir.
class HaremKapilariScreen extends StatefulWidget {
  const HaremKapilariScreen({super.key});

  @override
  State<HaremKapilariScreen> createState() => _HaremKapilariScreenState();
}

class _HaremKapilariScreenState extends State<HaremKapilariScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(KapiMetin.baslik.of(context)),
          bottom: hapSekmeler([
            for (final (m, ad) in [(KapiMescid.haram, KapiMetin.tabHaram), (KapiMescid.nebevi, KapiMetin.tabNebevi)])
              '${ad.of(context)} (${kapilarOf(m).length})',
          ]),
        ),
        body: const TabBarView(
          // Harita kaydırması sekme değiştirmesin.
          physics: NeverScrollableScrollPhysics(),
          children: [_MescitSekmesi(KapiMescid.haram), _MescitSekmesi(KapiMescid.nebevi)],
        ),
      ),
    );
  }
}

class _MescitSekmesi extends StatefulWidget {
  const _MescitSekmesi(this.mescid);

  final KapiMescid mescid;

  @override
  State<_MescitSekmesi> createState() => _MescitSekmesiState();
}

class _MescitSekmesiState extends State<_MescitSekmesi> with AutomaticKeepAliveClientMixin {
  final _map = MapController();
  final _ara = TextEditingController();
  final _scroll = ScrollController();
  late final List<HaremKapisi> _tumu = [...kapilarOf(widget.mescid)]..sort((a, b) => a.siraNo.compareTo(b.siraNo));
  late final Map<String, GlobalKey> _keys = {for (final k in _tumu) k.id: GlobalKey()};
  String _q = '';
  String? _acik;

  @override
  bool get wantKeepAlive => true;

  bool get _haram => widget.mescid == KapiMescid.haram;
  LatLng get _merkez => _haram ? kKapiKabe : kKapiRavza;

  CameraFit get _hepsi => CameraFit.coordinates(
    coordinates: [_merkez, for (final k in _tumu) k.point],
    padding: const EdgeInsets.fromLTRB(36, 44, 36, 36),
  );

  @override
  void dispose() {
    _ara.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Türkçe harfleri ve şapkalı/kesme işaretli yazımları aramada eşitler.
  static String _norm(String s) {
    final b = StringBuffer();
    for (final r in s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().runes) {
      final c = String.fromCharCode(r);
      b.write(switch (c) {
        'â' => 'a',
        'î' => 'i',
        'û' => 'u',
        'ı' => 'i',
        'ş' => 's',
        'ğ' => 'g',
        'ç' => 'c',
        'ö' => 'o',
        'ü' => 'u',
        '’' || '‘' || '\'' || '-' || '–' || '(' || ')' => '',
        _ => c,
      });
    }
    return b.toString();
  }

  List<HaremKapisi> get _liste {
    final q = _norm(_q.trim());
    if (q.isEmpty) return _tumu;
    final sayi = int.tryParse(q);
    return _tumu.where((k) {
      if (sayi != null && k.no != null) {
        // "7–9" gibi aralıkları da yakala.
        final p = RegExp(r'\d+').allMatches(k.no!).map((m) => int.parse(m.group(0)!)).toList();
        if (p.length == 2 && sayi >= p[0] && sayi <= p[1]) return true;
        if (p.contains(sayi)) return true;
      }
      final metin = _norm([k.ad.tr, k.ad.en ?? '', k.ad.ar ?? '', k.no ?? ''].join(' '));
      return metin.contains(q);
    }).toList();
  }

  void _haritadaGoster(HaremKapisi k) {
    setState(() => _acik = k.id);
    _map.move(k.point, 18);
  }

  /// Haritadaki işarete dokunulunca: kartı aç ve listede görünür yap.
  void _isaretSecildi(HaremKapisi k) {
    setState(() {
      _acik = k.id;
      if (!_liste.contains(k)) {
        _ara.clear();
        _q = '';
      }
    });
    _map.move(k.point, 18);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _keys[k.id]?.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          alignment: 0.05,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final liste = _liste;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 240,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCameraFit: _hepsi,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                    ),
                    children: [
                      OsmMap.tileLayer(),
                      MarkerLayer(
                        markers: [
                          placeMarker(
                            point: _merkez,
                            label: (_haram ? KapiMetin.kabe : KapiMetin.ravza).of(context),
                            icon: _haram ? FlutterIslamicIcons.solidKaaba : FlutterIslamicIcons.solidMosque,
                            main: true,
                          ),
                          for (final k in _tumu)
                            if (k.id != _acik) _isaret(k),
                          // Seçili işaret en üstte çizilsin.
                          for (final k in _tumu)
                            if (k.id == _acik) _isaret(k),
                        ],
                      ),
                      OsmMap.attribution(),
                    ],
                  ),
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: Material(
                      color: AppColors.surface,
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: IconButton(
                        tooltip: context.l10n.infoShowAll,
                        onPressed: () => _map.fitCamera(_hepsi),
                        icon: const Icon(Icons.zoom_out_map_rounded, color: AppColors.primary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: TextField(
            controller: _ara,
            onChanged: (v) => setState(() => _q = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: KapiMetin.ara.of(context),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _ara.clear();
                        _q = '';
                      }),
                    ),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          // Listede az sayıda kart var; ensureVisible için hepsi çizili kalsın diye SingleChildScrollView.
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MescitAfisi(
                  yerId: _haram ? 'mescid_i_haram' : 'mescid_i_nebevi',
                  baslik: (_haram ? KapiMetin.tabHaram : KapiMetin.tabNebevi).of(context),
                  arapca: _haram ? 'المسجد الحرام' : 'المسجد النبوي',
                  rozetler: [
                    CamRozet(
                      icon: Icons.door_front_door_rounded,
                      text: KapiMetin.kapiSayisi.of(context).replaceAll('{n}', '${_tumu.length}'),
                    ),
                    if (_haram)
                      CamRozet(
                        icon: Icons.star_rounded,
                        text: KapiMetin.anaKapiSayisi.of(context).replaceAll('{n}', '${kAnaKapilar.length}'),
                      ),
                  ],
                ),
                InfoNote(KapiMetin.not.of(context), icon: Icons.info_outline_rounded),
                const SizedBox(height: 4),
                InfoSectionLabel(
                  KapiMetin.kapiSayisi.of(context).replaceAll('{n}', '${liste.length}'),
                  icon: Icons.door_front_door_rounded,
                ),
                if (liste.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      KapiMetin.sonucYok.of(context),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                for (final k in liste)
                  _KapiKart(
                    key: _keys[k.id],
                    kapi: k,
                    acik: k.id == _acik,
                    onTap: () => setState(() => _acik = _acik == k.id ? null : k.id),
                    onShowOnMap: () => _haritadaGoster(k),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Marker _isaret(HaremKapisi k) => placeMarker(
    point: k.point,
    label: k.no ?? k.ad.of(context),
    icon: Icons.door_front_door_rounded,
    selected: k.id == _acik,
    onTap: () => _isaretSecildi(k),
  );
}

class _KapiKart extends StatelessWidget {
  const _KapiKart({super.key, required this.kapi, required this.acik, required this.onTap, required this.onShowOnMap});

  final HaremKapisi kapi;
  final bool acik;
  final VoidCallback onTap;
  final VoidCallback onShowOnMap;

  @override
  Widget build(BuildContext context) {
    final k = kapi;
    final ana = kAnaKapilar.contains(k.id);
    final dil = Localizations.localeOf(context).languageCode;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: acik ? AppColors.primary : (ana ? AppColors.goldLight : AppColors.surface),
          width: 1.5,
        ),
        boxShadow: kInfoCardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                child: Row(
                  children: [
                    KemerRozet(no: k.no, vurgu: ana),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (ana) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.goldSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.star_rounded, size: 12, color: AppColors.goldDark),
                                  const SizedBox(width: 3),
                                  Text(
                                    KapiMetin.anaKapi.of(context),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.goldDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          Text(
                            k.ad.of(context),
                            style: const TextStyle(
                              fontSize: 16.5,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: AppColors.text,
                            ),
                          ),
                          if (dil != 'ar')
                            Directionality(
                              textDirection: TextDirection.rtl,
                              child: Text(
                                k.arapca,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 15,
                                  height: 1.45,
                                  color: AppColors.goldDark,
                                ),
                              ),
                            ),
                          const SizedBox(height: 3),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(Icons.place_outlined, size: 14, color: AppColors.textMuted),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  k.yakin.of(context),
                                  style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textMuted),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: acik ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: acik ? AppColors.primary : AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.expand_more_rounded,
                          color: acik ? Colors.white : AppColors.primary,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: acik ? _ayrinti(context) : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ayrinti(BuildContext context) {
    final k = kapi;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 2,
            width: 44,
            decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 14),
          if (k.no == null) ...[
            InfoChip(KapiMetin.numarasiz.of(context), icon: Icons.signpost_rounded),
            const SizedBox(height: 12),
          ],
          _Bolum(baslik: KapiMetin.anlam, icon: Icons.translate_rounded, metin: k.anlam),
          _Bolum(baslik: KapiMetin.konum, icon: Icons.place_rounded, metin: k.konum),
          if (k.tarih != null) _Bolum(baslik: KapiMetin.tarih, icon: Icons.history_edu_rounded, metin: k.tarih!),
          if (k.ipucu != null) ...[
            const SizedBox(height: 2),
            InfoNote(k.ipucu!.of(context), icon: Icons.lightbulb_outline_rounded),
          ],
          const SizedBox(height: 12),
          PlaceActions(point: k.point, onShowOnMap: onShowOnMap),
        ],
      ),
    );
  }
}

/// Ayrıntıdaki küçük başlıklı paragraf.
class _Bolum extends StatelessWidget {
  const _Bolum({required this.baslik, required this.icon, required this.metin});

  final L10nText baslik;
  final IconData icon;
  final L10nText metin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 15, color: AppColors.primary),
              ),
              const SizedBox(width: 8),
              Text(
                baslik.of(context),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(metin.of(context), style: const TextStyle(fontSize: 14.5, height: 1.6, color: kOkumaRengi)),
        ],
      ),
    );
  }
}
