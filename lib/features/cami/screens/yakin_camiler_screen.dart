import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../models/cami.dart';
import '../services/cami_service.dart';
import 'cami_detay_screen.dart';

/// GPS konumuna en yakın camiler: üstte harita, altta uzaklığa göre liste.
class YakinCamilerScreen extends StatefulWidget {
  const YakinCamilerScreen({super.key});

  @override
  State<YakinCamilerScreen> createState() => _YakinCamilerScreenState();
}

enum _Durum { yukleniyor, hazir, konumKapali, izinYok, hata }

class _YakinCamilerScreenState extends State<YakinCamilerScreen> {
  final _svc = CamiService.instance;
  final _map = MapController();
  _Durum _durum = _Durum.yukleniyor;
  LatLng? _ben;
  List<Cami> _camiler = const [];

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() => _durum = _Durum.yukleniyor);
    try {
      final p = await _svc.konum();
      _ben = LatLng(p.latitude, p.longitude);
      final c = await _svc.yakinCamiler(p.latitude, p.longitude);
      if (!mounted) return;
      setState(() {
        _camiler = c;
        _durum = _Durum.hazir;
      });
      _sigdir();
    } on CamiKonumHatasi catch (e) {
      if (mounted) setState(() => _durum = e.servisKapali ? _Durum.konumKapali : _Durum.izinYok);
    } catch (_) {
      if (mounted) setState(() => _durum = _Durum.hata);
    }
  }

  void _sigdir() {
    final ben = _ben;
    if (ben == null) return;
    final noktalar = [ben, for (final c in _camiler.take(8)) LatLng(c.lat, c.lng)];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        if (noktalar.length < 2) {
          _map.move(ben, 15);
        } else {
          _map.fitCamera(
            CameraFit.coordinates(coordinates: noktalar, padding: const EdgeInsets.all(36), maxZoom: 16.5),
          );
        }
      } catch (_) {}
    });
  }

  void _ac(Cami c) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CamiDetayScreen(cami: c)));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l.camiNearestTitle),
        actions: [
          IconButton(
            tooltip: l.vakitRetry,
            icon: const Icon(Icons.my_location_rounded),
            onPressed: _durum == _Durum.yukleniyor ? null : _yukle,
          ),
        ],
      ),
      body: switch (_durum) {
        _Durum.yukleniyor => _bilgi(Icons.travel_explore_rounded, l.camiSearching, yukleniyor: true),
        _Durum.konumKapali => _bilgi(
          Icons.location_off_rounded,
          l.vakitErrServiceOff,
          buton: (
            l.camiOpenLocationSettings,
            () async {
              await Geolocator.openLocationSettings();
              _yukle();
            },
          ),
        ),
        _Durum.izinYok => _bilgi(
          Icons.location_disabled_rounded,
          l.vakitErrPermission,
          buton: (
            l.camiOpenAppSettings,
            () async {
              await Geolocator.openAppSettings();
              _yukle();
            },
          ),
        ),
        _Durum.hata => _bilgi(Icons.wifi_off_rounded, l.camiLoadError, buton: (l.vakitRetry, _yukle)),
        _Durum.hazir => _hazir(),
      },
    );
  }

  Widget _bilgi(IconData icon, String metin, {bool yukleniyor = false, (String, VoidCallback)? buton}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (yukleniyor)
              const CircularProgressIndicator(color: AppColors.primary)
            else
              Icon(icon, size: 44, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(
              metin,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
            if (buton != null) ...[
              const SizedBox(height: 14),
              FilledButton(onPressed: buton.$2, child: Text(buton.$1)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hazir() {
    final l = context.l10n;
    final ben = _ben!;
    return Column(
      children: [
        SizedBox(
          height: 280,
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(initialCenter: ben, initialZoom: 15),
            children: [
              OsmMap.tileLayer(),
              MarkerLayer(
                markers: [
                  for (final (i, c) in _camiler.indexed)
                    Marker(
                      point: LatLng(c.lat, c.lng),
                      width: 38,
                      height: 38,
                      child: GestureDetector(
                        onTap: () => _ac(c),
                        child: Container(
                          decoration: BoxDecoration(
                            color: i == 0 ? AppColors.gold : AppColors.petrol700,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
                          ),
                          child: const Icon(FlutterIslamicIcons.solidMosque, color: Colors.white, size: 19),
                        ),
                      ),
                    ),
                  Marker(
                    point: ben,
                    width: 22,
                    height: 22,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 4)],
                      ),
                    ),
                  ),
                ],
              ),
              OsmMap.attribution(),
            ],
          ),
        ),
        Expanded(
          child: _camiler.isEmpty
              ? _bilgi(FlutterIslamicIcons.mosque, l.camiNoneFound)
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                  itemCount: _camiler.length,
                  itemBuilder: (_, i) => _CamiSatiri(cami: _camiler[i], sira: i, onTap: () => _ac(_camiler[i])),
                ),
        ),
      ],
    );
  }
}

String mesafeMetni(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

class _CamiSatiri extends StatelessWidget {
  const _CamiSatiri({required this.cami, required this.onTap, required this.sira});
  final Cami cami;
  final VoidCallback onTap;

  /// 0 = en yakın (altın vurgulu kart).
  final int sira;

  Future<void> _yolTarifi() async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${cami.lat},${cami.lng}&travelmode=walking',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      await launchUrl(Uri.parse('geo:${cami.lat},${cami.lng}?q=${cami.lat},${cami.lng}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final adres = cami.adres;
    final enYakin = sira == 0;
    // Yürüyüş: ~75 m/dk (yaşlı ve kalabalık için ılımlı hız).
    final dk = (cami.mesafe / 75).ceil().clamp(1, 999);
    final ozellikler = <(IconData, String)>[
      if (cami.evetMi('female') == true || cami.evetMi('women') == true) (Icons.woman_rounded, l.camiFeatWomen),
      if (cami.evetMi('wheelchair') == true) (Icons.accessible_rounded, l.camiFeatAccessible),
      if (cami.evetMi('toilets') == true) (Icons.wc_rounded, l.camiToilets),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: enYakin ? AppColors.gold : const Color(0x14000000), width: enYakin ? 1.6 : 1),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 5))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Petrol zeminli simge + sıra numarası
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            gradient: AppColors.petrolGradient,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(FlutterIslamicIcons.solidMosque, color: AppColors.goldLight, size: 30),
                        ),
                        PositionedDirectional(
                          top: -6,
                          start: -6,
                          child: Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: enYakin ? AppColors.gold : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: enYakin ? Colors.white : AppColors.divider, width: 2),
                            ),
                            child: Text(
                              '${sira + 1}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: enYakin ? Colors.white : AppColors.petrol700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (enYakin)
                            Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                l.camiClosest,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.goldDark,
                                ),
                              ),
                            ),
                          Text(
                            cami.ad.isEmpty ? l.camiUnnamed : cami.ad,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.text,
                              height: 1.25,
                            ),
                          ),
                          if (adres != null) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.place_outlined, size: 15, color: AppColors.textMuted),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    adres,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (ozellikler.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final (ikon, ad) in ozellikler)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.mint,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(ikon, size: 14, color: AppColors.emerald800),
                                        const SizedBox(width: 3),
                                        Text(
                                          ad,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.emerald800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Alt şerit: mesafe, yürüme süresi, yol tarifi
              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                decoration: BoxDecoration(
                  color: enYakin ? const Color(0xFFFFF8E7) : AppColors.background,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(21)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.straighten_rounded, size: 18, color: AppColors.petrol500),
                    const SizedBox(width: 5),
                    Text(
                      mesafeMetni(cami.mesafe),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.petrol700),
                    ),
                    const SizedBox(width: 14),
                    const Icon(Icons.directions_walk_rounded, size: 18, color: AppColors.petrol500),
                    const SizedBox(width: 3),
                    Text(
                      l.camiWalkMinutes(dk),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.petrol700),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.petrol700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _yolTarifi,
                      icon: const Icon(Icons.navigation_rounded, size: 18),
                      label: Text(l.camiGo, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
