import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Adım sayar (orijinaldeki StepController'ın yeniden yazımı).
///
/// Telefonun adım sensörü açılıştan beri toplam adımı verir (`stepCountStream`). Günlük adım =
/// bugünkü okuma − günün tabanı. Taban, bir önceki günün son okumasından alınır; telefon yeniden
/// başlarsa (sayaç küçülürse) o güne kadarki adımlar korunur. Yürüme süresi `pedestrianStatusStream`
/// "walking" iken sayılır. Veriler yalnız cihazda (SharedPreferences) tutulur.
enum AdimDurum { hazirlaniyor, izinYok, sensorYok, calisiyor }

class AdimServisi extends ChangeNotifier {
  AdimServisi._();

  static final AdimServisi instance = AdimServisi._();

  /// Ortalama adım uzunluğu (m) ve adım başına kalori — tahmindir.
  static const adimUzunlugu = 0.762;
  static const adimBasinaKalori = 0.04;
  static const varsayilanHedef = 10000;

  AdimDurum durum = AdimDurum.hazirlaniyor;
  int bugun = 0;
  int yurumeSaniye = 0;
  bool yuruyor = false;
  int hedef = varsayilanHedef;

  /// Son 7 gün (en eski → bugün): (tarih, adım).
  List<(DateTime, int)> son7Gun = const [];

  StreamSubscription<StepCount>? _adimAbone;
  StreamSubscription<PedestrianStatus>? _durumAbone;
  Timer? _sure;
  SharedPreferences? _p;
  bool _basladi = false;

  double get mesafeKm => bugun * adimUzunlugu / 1000;
  double get kalori => bugun * adimBasinaKalori;
  int get gunlukOrtalama {
    final g = son7Gun.where((e) => e.$2 > 0).toList();
    return g.isEmpty ? 0 : (g.fold<int>(0, (t, e) => t + e.$2) / g.length).round();
  }

  static String anahtar(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> baslat({bool izinIste = true}) async {
    if (_basladi && durum == AdimDurum.calisiyor) return;
    _p ??= await SharedPreferences.getInstance();
    hedef = _p!.getInt('adim_hedef') ?? varsayilanHedef;
    _gecmisiOku();
    if (!await _izin(izinIste)) {
      durum = AdimDurum.izinYok;
      notifyListeners();
      return;
    }
    _basladi = true;
    await _adimAbone?.cancel();
    await _durumAbone?.cancel();
    _adimAbone = Pedometer.stepCountStream.listen(_adim, onError: (_) {
      durum = AdimDurum.sensorYok;
      notifyListeners();
    });
    _durumAbone = Pedometer.pedestrianStatusStream.listen(_yurume, onError: (_) {});
    // İlk okuma gelene kadar kayıtlı değerler gösterilir.
    if (durum != AdimDurum.sensorYok) durum = AdimDurum.calisiyor;
    notifyListeners();
  }

  Future<bool> _izin(bool iste) async {
    if (defaultTargetPlatform != TargetPlatform.android) return true; // iOS: sistem penceresi akışta açılır
    var s = await Permission.activityRecognition.status;
    if (!s.isGranted && iste) s = await Permission.activityRecognition.request();
    return s.isGranted;
  }

  Future<void> izinAyarlariniAc() => openAppSettings();

  void _gecmisiOku() {
    final p = _p!;
    final b = DateTime.now();
    final gun = anahtar(b);
    bugun = p.getInt('adim_$gun') ?? 0;
    yurumeSaniye = p.getInt('adim_sure_$gun') ?? 0;
    son7Gun = [
      for (var i = 6; i >= 0; i--)
        () {
          final d = DateTime(b.year, b.month, b.day - i);
          return (d, p.getInt('adim_${anahtar(d)}') ?? 0);
        }(),
    ];
  }

  void _adim(StepCount e) {
    final p = _p!;
    final gun = anahtar(DateTime.now());
    final ham = e.steps;
    final sonGun = p.getString('adim_son_gun');
    final sonHam = p.getInt('adim_son_ham');
    var taban = p.getInt('adim_taban_$gun');
    final kayitli = p.getInt('adim_$gun') ?? 0;

    if (taban == null) {
      // Günün ilk okuması: dünkü son okumadan devam (sayaç küçülmediyse), yoksa şimdiki okuma.
      taban = (sonGun != null && sonGun != gun && sonHam != null && ham >= sonHam) ? sonHam : ham - kayitli;
    } else if (ham < taban) {
      // Telefon yeniden başladı: sayaç sıfırlandı, bugünkü adımlar korunur.
      taban = ham - kayitli;
    }
    final adim = (ham - taban).clamp(0, 200000);
    p.setInt('adim_taban_$gun', taban);
    p.setInt('adim_$gun', adim);
    p.setString('adim_son_gun', gun);
    p.setInt('adim_son_ham', ham);

    if (gun != anahtar(son7Gun.isEmpty ? DateTime(2000) : son7Gun.last.$1)) _gecmisiOku();
    bugun = adim;
    if (son7Gun.isNotEmpty) son7Gun = [...son7Gun.take(6), (son7Gun.last.$1, adim)];
    durum = AdimDurum.calisiyor;
    notifyListeners();
  }

  void _yurume(PedestrianStatus s) {
    yuruyor = s.status == 'walking';
    _sure?.cancel();
    if (yuruyor) {
      _sure = Timer.periodic(const Duration(seconds: 1), (t) {
        yurumeSaniye++;
        if (yurumeSaniye % 10 == 0) _p?.setInt('adim_sure_${anahtar(DateTime.now())}', yurumeSaniye);
        notifyListeners();
      });
    } else {
      _p?.setInt('adim_sure_${anahtar(DateTime.now())}', yurumeSaniye);
    }
    notifyListeners();
  }

  Future<void> hedefAyarla(int h) async {
    hedef = h;
    await _p?.setInt('adim_hedef', h);
    notifyListeners();
  }

  void durdur() {
    _adimAbone?.cancel();
    _durumAbone?.cancel();
    _sure?.cancel();
    _basladi = false;
  }
}
