import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../common/widgets/osm_map.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';

/// Haritada otel konumu seçimi: harita kaydırılır, ortadaki iğne oteli gösterir.
class KonumSecici extends StatefulWidget {
  const KonumSecici({super.key, required this.mekke, this.baslangic});

  /// Konum yoksa harita Mescid-i Haram ya da Mescid-i Nebevi çevresinde açılır.
  final bool mekke;
  final LatLng? baslangic;

  @override
  State<KonumSecici> createState() => _KonumSeciciState();
}

class _KonumSeciciState extends State<KonumSecici> {
  late LatLng _merkez = widget.baslangic ?? (widget.mekke ? OsmMap.mekke : const LatLng(24.467224, 39.611146));

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(t.konaklamaPickOnMap)),
      body: Stack(
        alignment: Alignment.center,
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: _merkez,
              initialZoom: 16,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              onPositionChanged: (kamera, _) => _merkez = kamera.center,
            ),
            children: [OsmMap.tileLayer(), OsmMap.attribution()],
          ),
          // İğnenin ucu haritanın tam ortasında olsun diye ikon yukarı kaydırılır.
          const IgnorePointer(
            child: Padding(
              padding: EdgeInsets.only(bottom: 44),
              child: Icon(Icons.location_on, size: 48, color: AppColors.error),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.konaklamaPickHint, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(_merkez),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(t.konaklamaPickConfirm),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
