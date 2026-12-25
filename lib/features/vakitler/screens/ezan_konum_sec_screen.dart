import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../home/widgets/quick_action_card.dart';
import '../models/vakit_konumu.dart';
import '../services/diyanet_vakit_service.dart';

/// Türkiye il → ilçe seçimi (ezan vakitleri için). Seçim yapılınca kaydedip kapanır,
/// `true` döner.
class EzanKonumSecScreen extends StatefulWidget {
  const EzanKonumSecScreen({super.key});

  @override
  State<EzanKonumSecScreen> createState() => _EzanKonumSecScreenState();
}

class _EzanKonumSecScreenState extends State<EzanKonumSecScreen> {
  final _svc = DiyanetVakitService.instance;
  final _ara = TextEditingController();

  VakitYeri? _il; // null: il listesi gösteriliyor
  List<VakitYeri> _liste = const [];
  bool _yukleniyor = true;
  bool _hata = false;
  bool _gpsAraniyor = false;

  @override
  void initState() {
    super.initState();
    _ara.addListener(() => setState(() {}));
    _yukle();
  }

  @override
  void dispose() {
    _ara.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    setState(() {
      _yukleniyor = true;
      _hata = false;
    });
    try {
      final l = _il == null ? await _svc.iller() : await _svc.ilceler(_il!.id);
      if (!mounted) return;
      setState(() {
        _liste = l;
        _yukleniyor = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yukleniyor = false;
        _hata = true;
      });
    }
  }

  void _ilSec(VakitYeri il) {
    _ara.clear();
    setState(() => _il = il);
    _yukle();
  }

  Future<void> _ilceSec(VakitYeri ilce) =>
      _kaydet(VakitKonumu(ilId: _il!.id, ilAd: _il!.ad, ilceId: ilce.id, ilceAd: ilce.ad));

  Future<void> _kaydet(VakitKonumu k) async {
    await _svc.sec(k);
    if (!mounted) return;
    GlobalSnackbar.showSuccess(context.l10n.vakitSaved(k.etiket));
    Navigator.of(context).pop(true);
  }

  Future<void> _gps() async {
    final l = context.l10n;
    setState(() => _gpsAraniyor = true);
    try {
      final k = await _svc.konumdanBul();
      await _kaydet(k);
    } on KonumBulunamadi catch (e) {
      GlobalSnackbar.showError(switch (e.neden) {
        KonumHata.servisKapali => l.vakitErrServiceOff,
        KonumHata.izinYok => l.vakitErrPermission,
        KonumHata.konumAlinamadi => l.vakitErrNoFix,
        KonumHata.yerBulunamadi => l.vakitErrNotFound,
        KonumHata.turkiyeDisi => l.vakitErrAbroad,
      });
    } catch (_) {
      GlobalSnackbar.showError(l.vakitLoadError);
    } finally {
      if (mounted) setState(() => _gpsAraniyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final q = sadelestir(_ara.text);
    final gorunen = q.isEmpty ? _liste : _liste.where((y) => sadelestir(y.ad).contains(q)).toList();

    return PopScope(
      canPop: _il == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _il != null) {
          _ara.clear();
          setState(() => _il = null);
          _yukle();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(_il == null ? l.vakitSelectTitle : l.vakitDistrictsOf(_il!.ad))),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                children: [
                  if (_il == null) ...[
                    QuickActionCard(
                      icon: _gpsAraniyor ? Icons.gps_not_fixed_rounded : Icons.my_location_rounded,
                      title: _gpsAraniyor ? l.vakitFinding : l.vakitUseMyLocation,
                      subtitle: l.vakitUseMyLocationSub,
                      onTap: _gpsAraniyor ? null : _gps,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _ara,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: _il == null ? l.vakitSearchProvince : l.vakitSearchDistrict,
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _ara.text.isEmpty
                          ? null
                          : IconButton(icon: const Icon(Icons.close_rounded), onPressed: _ara.clear),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.divider),
                      ),
                    ),
                  ),
                  if (_il != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.goldDark),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l.vakitDistrictNote,
                                style: const TextStyle(fontSize: 12.5, color: AppColors.text, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _govde(gorunen)),
          ],
        ),
      ),
    );
  }

  Widget _govde(List<VakitYeri> gorunen) {
    final l = context.l10n;
    if (_yukleniyor) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    if (_hata) {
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
              FilledButton.icon(onPressed: _yukle, icon: const Icon(Icons.refresh_rounded), label: Text(l.vakitRetry)),
            ],
          ),
        ),
      );
    }
    final secili = _svc.secili.value;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: gorunen.length,
      itemBuilder: (_, i) {
        final y = gorunen[i];
        final seciliMi = _il == null ? secili?.ilId == y.id : secili?.ilceId == y.id;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: seciliMi ? AppColors.accent : AppColors.divider),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _il == null ? Icons.location_city_rounded : Icons.place_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ),
            title: Text(
              y.ad,
              style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text),
            ),
            trailing: seciliMi
                ? const Icon(Icons.check_circle_rounded, color: AppColors.accent)
                : const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
            onTap: () => _il == null ? _ilSec(y) : _ilceSec(y),
          ),
        );
      },
    );
  }
}
