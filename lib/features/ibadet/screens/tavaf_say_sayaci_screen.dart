import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../common/services/location_permission.dart';
import '../../../core/config/magaza_config.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../tavaf_takip/data/takip_metinleri.dart';
import '../../tavaf_takip/screens/takip_ayarlari_sheet.dart';
import '../../tavaf_takip/services/tavaf_takip_kontrolcu.dart';
import '../../tavaf_takip/widgets/konum_dua_karti.dart';
import '../../tavaf_takip/widgets/takip_gorunumu_3b.dart';
import '../../tavaf_takip/widgets/takip_sayac_paneli.dart';

/// Tavaf ve Sa'y sayacı (şartname §18).
///
/// Üstte Tavaf/Sa'y seçici, ortada 3B görünüm, altta sayaç ve dua kartları.
/// Üç kaynak: Elle (konum izni gerekmez), GPS (otomatik şavt sayımı) ve
/// Demo / Simülasyon (sunum için sahte konum akışı). Elle sayım her kaynakta
/// +/− ve sıfırla ile düzeltilebilir. Gerçek sayım cihazda saklanır
/// (`sayac_tavaf`, `sayac_say`); demo gerçek sayıyı değiştirmez.
class TavafSaySayaciScreen extends StatefulWidget {
  const TavafSaySayaciScreen({super.key});

  @override
  State<TavafSaySayaciScreen> createState() => _TavafSaySayaciScreenState();
}

class _TavafSaySayaciScreenState extends State<TavafSaySayaciScreen> {
  final _k = TavafTakipKontrolcu();

  @override
  void initState() {
    super.initState();
    _baslat();
  }

  Future<void> _baslat() async {
    await _k.yukle();
    if (await _k.kayitliKaynak() != TakipKaynagi.gps) return;
    // Daha önce GPS seçilmişse yalnız izin hâlâ varsa açılır (pencere göstermeden).
    final a = await LocationPermissionHelper.currentAccess();
    if (mounted && a.canTrack) await _k.kaynakSec(TakipKaynagi.gps);
  }

  @override
  void dispose() {
    _k.dispose();
    super.dispose();
  }

  /// Ön plan konum izni. Arka plan izni bu ekran için gerekmez.
  Future<bool> _izinAl() async {
    var a = await LocationPermissionHelper.currentAccess();
    if (a.canTrack) return true;
    if (a == LocationAccess.denied) {
      final p = await Geolocator.requestPermission();
      if (p == LocationPermission.whileInUse || p == LocationPermission.always) return true;
      a = await LocationPermissionHelper.currentAccess();
    }
    if (!mounted) return false;
    if (a == LocationAccess.serviceDisabled || a == LocationAccess.deniedForever) {
      a = await LocationPermissionHelper.checkLocationPermission(context);
    }
    return a.canTrack;
  }

  Future<void> _kaynakSec(TakipKaynagi k) async {
    if (k == _k.kaynak) return;
    if (k == TakipKaynagi.gps && !await _izinAl()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(TakipMetin.izinYok)));
      return;
    }
    await _k.kaynakSec(k);
  }

  Future<void> _sifirla() async {
    final t = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.sayacResetTitle),
        content: Text(t.sayacResetBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t.commonCancel)),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t.sayacReset)),
        ],
      ),
    );
    if (ok != true) return;
    _k.sifirla();
    if (_k.kaynak == TakipKaynagi.demo) _k.demoyuYenidenBaslat();
  }

  String _altYazi() {
    final t = context.l10n;
    if (_k.bitti) return t.sayacDone;
    final n = _k.mevcut + 1;
    if (_k.tur == TakipTuru.tavaf) return t.sayacNextTawaf(n);
    return t.sayacNext(n, n.isOdd ? t.sayacSafaMerve : t.sayacMerveSafa);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.sayacTitle),
        actions: [
          IconButton(
            tooltip: TakipMetin.ayarlar,
            onPressed: () => takipAyarlariniGoster(context, _k),
            icon: const Icon(Icons.tune_rounded),
          ),
          IconButton(tooltip: t.sayacReset, onPressed: _sifirla, icon: const Icon(Icons.restart_alt_rounded)),
        ],
      ),
      body: ListenableBuilder(
        listenable: _k,
        builder: (context, _) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _Secici<TakipTuru>(
                deger: _k.tur,
                secenekler: [(TakipTuru.tavaf, t.sayacTawaf, null), (TakipTuru.say, t.sayacSai, null)],
                onSec: _k.turSec,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _Secici<TakipKaynagi>(
                deger: _k.kaynak,
                kucuk: true,
                secenekler: [
                  (TakipKaynagi.elle, TakipMetin.elle, Icons.touch_app_rounded),
                  (TakipKaynagi.gps, TakipMetin.gps, Icons.gps_fixed_rounded),
                  if (kDemoKonum) (TakipKaynagi.demo, TakipMetin.demo, Icons.play_circle_rounded),
                ],
                onSec: _kaynakSec,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              flex: 10,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DecoratedBox(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: kInfoCardShadow),
                  child: TakipGorunumu3B(kontrolcu: _k, katmanlar: _katmanlar()),
                ),
              ),
            ),
            Expanded(
              flex: 11,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  TakipSayacPaneli(
                    mevcut: _k.mevcut,
                    ilerleme: _k.ilerleme,
                    altYazi: _altYazi(),
                    sifirlaMetni: t.sayacReset,
                    onArttir: _k.arttir,
                    onAzalt: _k.azalt,
                    onSifirla: _sifirla,
                  ),
                  KonumDuaKarti(dua: _k.konumDuasi),
                  SavtDuaKarti(bolum: _k.savtBolumu),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _katmanlar() {
    final (metin, ikon) = switch (_k.kaynak) {
      TakipKaynagi.elle => (TakipMetin.elleDurum, Icons.touch_app_rounded),
      TakipKaynagi.gps => (
        _k.durum ?? (_k.dogruluk != null ? TakipMetin.gpsDogruluk(_k.dogruluk!) : TakipMetin.gpsBekleniyor),
        Icons.gps_fixed_rounded,
      ),
      TakipKaynagi.demo => (_k.durum ?? TakipMetin.demoHiz(_k.demoHizi), Icons.play_circle_rounded),
    };
    return [
      Positioned(
        top: 8,
        left: 8,
        right: 8,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: TakipHap(metin: metin, ikon: ikon),
            ),
            if (_k.kaynak == TakipKaynagi.demo) ...[
              const SizedBox(width: 6),
              DemoHizSecici(secili: _k.demoHizi, onSec: _k.demoHiziAyarla, kompakt: true),
              InkWell(
                onTap: _k.demoyuYenidenBaslat,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.replay_rounded, size: 18, color: AppColors.primary),
                ),
              ),
            ],
          ],
        ),
      ),
      Positioned(
        top: 46,
        left: 8,
        right: 8,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (c, a) => SizeTransition(
            sizeFactor: a,
            alignment: Alignment.topCenter,
            child: FadeTransition(opacity: a, child: c),
          ),
          child: _k.hervele ? const _HerveleUyarisi() : const SizedBox.shrink(),
        ),
      ),
    ];
  }
}

class _HerveleUyarisi extends StatelessWidget {
  const _HerveleUyarisi();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.gold, AppColors.goldLight]),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.directions_run_rounded, color: AppColors.onAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  TakipMetin.herveleBaslik,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.onAccent),
                ),
                Text(TakipMetin.herveleMetin, style: const TextStyle(fontSize: 11.5, color: AppColors.onAccent)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Sayaç ekranının zümrüt geçişli seçicisi.
class _Secici<T> extends StatelessWidget {
  const _Secici({required this.deger, required this.secenekler, required this.onSec, this.kucuk = false});

  final T deger;
  final List<(T, String, IconData?)> secenekler;
  final ValueChanged<T> onSec;
  final bool kucuk;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: kInfoCardShadow,
      ),
      child: Row(
        children: [
          for (final (v, ad, ikon) in secenekler)
            Expanded(
              child: GestureDetector(
                onTap: () => onSec(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.symmetric(vertical: kucuk ? 7 : 11),
                  decoration: BoxDecoration(
                    gradient: deger == v ? AppColors.primaryGradient : null,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (ikon != null) ...[
                        Icon(ikon, size: 15, color: deger == v ? AppColors.goldLight : AppColors.textMuted),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          ad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: kucuk ? 12.5 : 15,
                            fontWeight: FontWeight.w700,
                            color: deger == v ? Colors.white : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
