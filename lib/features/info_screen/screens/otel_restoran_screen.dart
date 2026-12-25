import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/otel_restoran_data.dart';
import '../widgets/info_widgets.dart';
import '../widgets/kapak_widgets.dart';

/// Mekke ve Medine'de Harem çevresindeki oteller ve yeme-içme yerleri (OSM ile doğrulanmış).
class OtelRestoranScreen extends StatelessWidget {
  const OtelRestoranScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: Text(t.infoCardHotels), bottom: hapSekmeler([t.commonMecca, t.commonMedina])),
        body: const TabBarView(
          physics: NeverScrollableScrollPhysics(),
          children: [_SehirSekmesi(PlaceCity.mekke), _SehirSekmesi(PlaceCity.medine)],
        ),
      ),
    );
  }
}

enum _Filtre { tumu, otel, restoran }

class _SehirSekmesi extends StatefulWidget {
  const _SehirSekmesi(this.city);

  final PlaceCity city;

  @override
  State<_SehirSekmesi> createState() => _SehirSekmesiState();
}

class _SehirSekmesiState extends State<_SehirSekmesi> with AutomaticKeepAliveClientMixin {
  final _map = MapController();
  _Filtre _filtre = _Filtre.tumu;
  CityPlace? _secili;

  @override
  bool get wantKeepAlive => true;

  String get _haremAdi => widget.city == PlaceCity.mekke ? context.l10n.infoKaaba : context.l10n.infoProphetsMosque;

  List<CityPlace> get _yerler {
    final harem = haremOf(widget.city);
    final l = kCityPlaces.where((p) {
      if (p.city != widget.city) return false;
      return switch (_filtre) {
        _Filtre.tumu => true,
        _Filtre.otel => p.kind == PlaceKind.otel,
        _Filtre.restoran => p.kind == PlaceKind.restoran,
      };
    }).toList()..sort((a, b) => distanceMeters(a.point, harem).compareTo(distanceMeters(b.point, harem)));
    return l;
  }

  int _sayi(_Filtre f) => kCityPlaces.where((p) {
    if (p.city != widget.city) return false;
    return switch (f) {
      _Filtre.tumu => true,
      _Filtre.otel => p.kind == PlaceKind.otel,
      _Filtre.restoran => p.kind == PlaceKind.restoran,
    };
  }).length;

  void _odakla(CityPlace p) {
    setState(() => _secili = p);
    _map.move(p.point, 18);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final harem = haremOf(widget.city);
    final yerler = _yerler;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 250,
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: harem,
                  initialZoom: 16,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                ),
                children: [
                  OsmMap.tileLayer(),
                  MarkerLayer(
                    markers: [
                      for (final p in yerler)
                        placeMarker(
                          point: p.point,
                          label: p.name.of(context),
                          icon: p.kind == PlaceKind.otel ? Icons.hotel_rounded : Icons.restaurant_rounded,
                          selected: identical(p, _secili),
                          onTap: () => _odakla(p),
                        ),
                      placeMarker(
                        point: harem,
                        label: _haremAdi,
                        icon: widget.city == PlaceCity.mekke
                            ? FlutterIslamicIcons.solidKaaba
                            : FlutterIslamicIcons.solidMosque,
                        main: true,
                      ),
                    ],
                  ),
                  OsmMap.attribution(),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: kInfoCardShadow,
            ),
            child: Row(
              children: [
                for (final f in _Filtre.values)
                  Expanded(
                    child: _FiltreHap(
                      secili: _filtre == f,
                      icon: switch (f) {
                        _Filtre.tumu => Icons.apps_rounded,
                        _Filtre.otel => Icons.hotel_rounded,
                        _Filtre.restoran => Icons.restaurant_rounded,
                      },
                      text: switch (f) {
                        _Filtre.tumu => context.l10n.infoFilterAll,
                        _Filtre.otel => context.l10n.infoFilterHotels,
                        _Filtre.restoran => context.l10n.infoFilterFood,
                      },
                      sayi: _sayi(f),
                      onTap: () => setState(() => _filtre = f),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              MescitAfisi(
                yerId: widget.city == PlaceCity.mekke ? 'mescid_i_haram' : 'mescid_i_nebevi',
                baslik: widget.city == PlaceCity.mekke ? context.l10n.commonMecca : context.l10n.commonMedina,
                arapca: widget.city == PlaceCity.mekke ? 'مكة المكرمة' : 'المدينة المنورة',
                rozetler: [
                  CamRozet(
                    icon: Icons.hotel_rounded,
                    text: '${context.l10n.infoFilterHotels} · ${_sayi(_Filtre.otel)}',
                  ),
                  CamRozet(
                    icon: Icons.restaurant_rounded,
                    text: '${context.l10n.infoFilterFood} · ${_sayi(_Filtre.restoran)}',
                  ),
                ],
              ),
              for (final p in yerler) _kart(p, harem),
              const SizedBox(height: 4),
              Text(
                widget.city == PlaceCity.mekke
                    ? context.l10n.infoHotelsFootnoteMecca
                    : context.l10n.infoHotelsFootnoteMedina,
                style: const TextStyle(fontSize: 12, height: 1.5, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kart(CityPlace p, LatLng harem) {
    final d = distanceMeters(p.point, harem);
    final secili = identical(p, _secili);
    final otel = p.kind == PlaceKind.otel;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: secili ? AppColors.primary : AppColors.surface, width: 1.5),
        boxShadow: kInfoCardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Üst şerit: türe göre gradyan, soluk büyük ikon, ad ve tür.
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: otel
                    ? const [AppColors.emerald800, AppColors.emerald600]
                    : const [AppColors.goldDark, AppColors.gold],
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                PositionedDirectional(
                  end: -18,
                  top: -26,
                  child: Icon(
                    otel ? Icons.hotel_rounded : Icons.restaurant_rounded,
                    size: 96,
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      child: Icon(
                        otel ? Icons.hotel_rounded : Icons.restaurant_rounded,
                        color: otel ? AppColors.goldLight : Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name.of(context),
                            style: const TextStyle(
                              fontSize: 16.5,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            p.type.of(context),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: otel ? AppColors.goldLight : AppColors.emerald900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.note != null) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.location_city_rounded, size: 16, color: AppColors.textMuted),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          p.note!.of(context),
                          style: const TextStyle(fontSize: 14, height: 1.45, color: kOkumaRengi),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                // Mesafe kutuları: Harem'e uzaklık ve yürüme süresi.
                Row(
                  children: [
                    Expanded(
                      child: _OlcuKutusu(
                        icon: widget.city == PlaceCity.mekke
                            ? FlutterIslamicIcons.solidKaaba
                            : FlutterIslamicIcons.solidMosque,
                        deger: formatDistance(d),
                        etiket: _haremAdi,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _OlcuKutusu(
                        icon: Icons.directions_walk_rounded,
                        deger: walkMinutes(d),
                        etiket: '',
                        altin: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                PlaceActions(point: p.point, onShowOnMap: () => _odakla(p)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtre satırındaki hap düğme (sayıyla).
class _FiltreHap extends StatelessWidget {
  const _FiltreHap({
    required this.secili,
    required this.icon,
    required this.text,
    required this.sayi,
    required this.onTap,
  });

  final bool secili;
  final IconData icon;
  final String text;
  final int sayi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
          decoration: BoxDecoration(
            gradient: secili ? AppColors.primaryGradient : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: secili ? AppColors.goldLight : AppColors.textMuted),
                const SizedBox(width: 5),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: secili ? FontWeight.w800 : FontWeight.w600,
                    color: secili ? Colors.white : AppColors.text,
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: secili ? Colors.white.withValues(alpha: 0.2) : AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$sayi',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: secili ? Colors.white : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartın altındaki büyük değerli küçük kutu (mesafe / yürüme süresi).
class _OlcuKutusu extends StatelessWidget {
  const _OlcuKutusu({required this.icon, required this.deger, required this.etiket, this.altin = false});

  final IconData icon;
  final String deger;
  final String etiket;
  final bool altin;

  @override
  Widget build(BuildContext context) {
    final renk = altin ? AppColors.goldDark : AppColors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: altin ? AppColors.goldSoft : AppColors.primaryLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: renk),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  deger,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: renk),
                ),
                if (etiket.isNotEmpty)
                  Text(
                    etiket,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
