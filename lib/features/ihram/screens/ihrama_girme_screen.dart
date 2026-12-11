import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../common/services/local_notification_service.dart';
import '../../../common/services/location_permission.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../data/ihram_asamalari.dart';
import '../services/ihram_ilerleme_service.dart';
import '../services/ihram_konum_service.dart';
import '../widgets/ihram_asama_karti.dart';
import '../widgets/ihram_konum_karti.dart';

/// İhrama girme rehberi: aşama aşama akış + konuma göre mikat durumu + demo modu.
class IhramaGirmeScreen extends StatefulWidget {
  const IhramaGirmeScreen({super.key});

  static const routeName = '/ihrama-girme';

  @override
  State<IhramaGirmeScreen> createState() => _IhramaGirmeScreenState();
}

class _IhramaGirmeScreenState extends State<IhramaGirmeScreen> {
  final List<IhramAsamasi> _asamalar = ihramAsamalari;
  final Map<String, GlobalKey> _anahtarlar = {};

  Set<String> _tamamlanan = {};
  final Set<String> _acik = {};

  IhramKonumKaynagi _kaynak = IhramKonumKaynagi.canli;
  int _demoSecili = 0;
  IhramKonumSonucu? _sonuc;
  bool _yukleniyor = false;
  bool _izinYok = false;
  bool _bildirimAcik = false;
  StreamSubscription<Position>? _konumAkisi;

  /// Aynı durum için tekrar bildirim gönderilmesin.
  IhramKonumDurumu? _sonBildirilen;

  @override
  void initState() {
    super.initState();
    for (final a in _asamalar) {
      _anahtarlar[a.id] = GlobalKey();
    }
    _baslat();
  }

  @override
  void dispose() {
    _konumAkisi?.cancel();
    super.dispose();
  }

  Future<void> _baslat() async {
    final tamamlanan = await IhramIlerlemeService.yukle();
    final bildirim = await IhramIlerlemeService.bildirimAcikMi();
    if (!mounted) return;
    setState(() {
      _tamamlanan = tamamlanan;
      _bildirimAcik = bildirim;
      _acik.add(_oneCikanId);
    });
    // Pencere açmadan mevcut izne bak; izin varsa canlı konumu başlat.
    final erisim = await LocationPermissionHelper.currentAccess();
    if (!mounted) return;
    if (erisim.canTrack) {
      _canliBaslat();
    } else {
      setState(() => _izinYok = true);
    }
  }

  // ---- Konum -------------------------------------------------------------

  Future<void> _izinIste() async {
    final erisim = await LocationPermissionHelper.checkLocationPermission(context);
    if (!mounted) return;
    if (erisim.canTrack) {
      setState(() => _izinYok = false);
      _canliBaslat();
    } else {
      setState(() => _izinYok = true);
    }
  }

  void _canliBaslat() {
    _konumAkisi?.cancel();
    setState(() {
      _yukleniyor = true;
      _izinYok = false;
    });
    _konumAkisi = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, distanceFilter: 100),
    ).listen(
      (p) {
        if (_kaynak != IhramKonumKaynagi.canli) return;
        _sonucUygula(IhramKonumService.degerlendir(
          LatLng(p.latitude, p.longitude),
          ucakta: IhramKonumService.ucaktaMi(p),
        ));
      },
      onError: (Object e) {
        debugPrint('IhramaGirme konum akışı: $e');
        if (mounted) setState(() => _yukleniyor = false);
      },
    );
  }

  void _kaynakDegistir(IhramKonumKaynagi k) {
    if (k == _kaynak) return;
    setState(() {
      _kaynak = k;
      _sonuc = null;
      _sonBildirilen = null;
    });
    if (k == IhramKonumKaynagi.demo) {
      _konumAkisi?.cancel();
      _konumAkisi = null;
      _demoSec(_demoSecili);
    } else if (!_izinYok) {
      _canliBaslat();
    }
  }

  void _demoSec(int i) {
    final d = kDemoKonumlari[i];
    setState(() => _demoSecili = i);
    _sonucUygula(IhramKonumService.degerlendir(d.konum, ucakta: d.ucakta));
  }

  void _sonucUygula(IhramKonumSonucu s) {
    if (!mounted) return;
    final oncekiOneCikan = _oneCikanId;
    setState(() {
      _sonuc = s;
      _yukleniyor = false;
    });
    final yeni = _oneCikanId;
    if (yeni != oncekiOneCikan) {
      setState(() => _acik.add(yeni));
      _gorunurYap(yeni);
    }
    _bildirimGonder(s.durum);
  }

  void _bildirimGonder(IhramKonumDurumu d) {
    if (!_bildirimAcik || d == _sonBildirilen) return;
    if (d == IhramKonumDurumu.yaklasiyor) {
      LocalNotificationService.show(kBildirimBaslik, kBildirimMetin, key: 'ihram_mikat_yaklasma');
    } else if (d == IhramKonumDurumu.mikatta) {
      LocalNotificationService.show(kBildirimMikattaBaslik, kBildirimMikattaMetin, key: 'ihram_mikat_yaklasma');
    }
    _sonBildirilen = d;
  }

  Future<void> _bildirimAyarla(bool acik) async {
    if (acik) await LocationPermissionHelper.requestNotificationPermission();
    await IhramIlerlemeService.bildirimAyarla(acik);
    if (!mounted) return;
    setState(() {
      _bildirimAcik = acik;
      _sonBildirilen = null;
    });
    if (acik && _sonuc != null) _bildirimGonder(_sonuc!.durum);
  }

  // ---- Aşamalar ----------------------------------------------------------

  /// Konum varsa konumun öne çıkardığı aşama; yoksa ilk tamamlanmamış aşama.
  String get _oneCikanId {
    final s = _sonuc;
    if (s != null) return kDurumMetinleri[s.durum]!.oneCikan;
    for (final a in _asamalar) {
      if (!_tamamlanan.contains(a.id)) return a.id;
    }
    return _asamalar.last.id;
  }

  void _gorunurYap(String id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _anahtarlar[id]?.currentContext;
      if (ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut, alignment: 0.15);
    });
  }

  void _tamamla(IhramAsamasi a) {
    final i = _asamalar.indexOf(a);
    setState(() {
      if (_tamamlanan.contains(a.id)) {
        _tamamlanan.remove(a.id);
      } else {
        _tamamlanan.add(a.id);
        _acik.remove(a.id);
        // Konum kullanılmıyorsa sıradaki aşamayı aç.
        if (_sonuc == null && i + 1 < _asamalar.length) {
          final sonraki = _asamalar[i + 1].id;
          _acik.add(sonraki);
          _gorunurYap(sonraki);
        }
      }
    });
    IhramIlerlemeService.kaydet(_tamamlanan);
  }

  Future<void> _sifirla() async {
    final evet = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İlerlemeyi sıfırla'),
        content: const Text('Tüm "Tamamlandım" işaretleri kaldırılacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sıfırla')),
        ],
      ),
    );
    if (evet != true || !mounted) return;
    setState(() {
      _tamamlanan = {};
      _acik
        ..clear()
        ..add(_oneCikanId);
    });
    IhramIlerlemeService.kaydet(_tamamlanan);
  }

  // ---- Arayüz ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final oneCikan = _oneCikanId;
    return Scaffold(
      appBar: AppBar(
        title: const Text('İhrama Girme'),
        actions: [
          IconButton(
            tooltip: 'İlerlemeyi sıfırla',
            onPressed: _tamamlanan.isEmpty ? null : _sifirla,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _IlerlemeBasligi(tamam: _tamamlanan.length, toplam: _asamalar.length),
          const SizedBox(height: 12),
          IhramKonumKarti(
            kaynak: _kaynak,
            onKaynak: _kaynakDegistir,
            sonuc: _sonuc,
            yukleniyor: _yukleniyor,
            izinYok: _izinYok,
            onIzinIste: _izinIste,
            niyetTamam: _tamamlanan.contains(IhramAsamaId.niyet),
            bildirimAcik: _bildirimAcik,
            onBildirim: _bildirimAyarla,
            demoSecici: DemoKonumSecici(secili: _demoSecili, onSec: _demoSec),
          ),
          const InfoNote(kUcakNotu, icon: Icons.flight_takeoff_rounded),
          const InfoSectionLabel('Aşamalar', icon: Icons.timeline_rounded),
          for (var i = 0; i < _asamalar.length; i++)
            KeyedSubtree(
              key: _anahtarlar[_asamalar[i].id],
              child: IhramAsamaKarti(
                asama: _asamalar[i],
                sira: i + 1,
                tamamlandi: _tamamlanan.contains(_asamalar[i].id),
                oncekiTamam: i > 0 && _tamamlanan.contains(_asamalar[i - 1].id),
                oneCikan: _asamalar[i].id == oneCikan,
                acik: _acik.contains(_asamalar[i].id),
                sonMu: i == _asamalar.length - 1,
                onAcKapa: () => setState(() {
                  final id = _asamalar[i].id;
                  _acik.contains(id) ? _acik.remove(id) : _acik.add(id);
                }),
                onTamamla: () => _tamamla(_asamalar[i]),
              ),
            ),
          const SizedBox(height: 4),
          const Text(
            'Bilgiler Diyanet İşleri Başkanlığı Hac ve Umre rehberi esas alınarak hazırlanmıştır. '
            'Tereddüt ettiğiniz konuda kafile rehberinize danışın.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// Üstteki ferah ilerleme kartı (nane → altın geçişi).
class _IlerlemeBasligi extends StatelessWidget {
  const _IlerlemeBasligi({required this.tamam, required this.toplam});

  final int tamam;
  final int toplam;

  @override
  Widget build(BuildContext context) {
    final oran = toplam == 0 ? 0.0 : tamam / toplam;
    final bitti = tamam >= toplam;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.mint, AppColors.goldSoft],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: kInfoCardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldLight, width: 2),
            ),
            child: Icon(bitti ? Icons.verified_rounded : Icons.mosque_outlined, color: AppColors.primary, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bitti ? 'Hayırlı umreler!' : 'Adım adım ihrama girin',
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
                const SizedBox(height: 2),
                Text(
                  '$tamam / $toplam aşama tamamlandı',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: oran,
                    minHeight: 8,
                    backgroundColor: AppColors.surface,
                    color: bitti ? AppColors.gold : AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
