import 'package:flutter/foundation.dart';

import '../../../core/providers/locale_provider.dart';
import 'hotspot_service.dart';

enum LocalPhase { idle, starting, live, error }

/// Telsiz "Hotspot modu" (internetsiz). Rehber telefonu yalnız yerel bir hotspot
/// açar; misafirler QR ile bu ağa bağlanır ve ses rehber telefonundaki yerel
/// merkezden dağıtılır (internet ve sunucu gerekmez).
///
/// Uygulama genelinde tek örnek; internetli [TelsizController]'dan bağımsızdır.
class LocalTelsizController extends ChangeNotifier {
  LocalTelsizController._() {
    HotspotService.instance.onStopped.listen((_) {
      if (phase == LocalPhase.idle) return;
      hotspot = null;
      phase = LocalPhase.error;
      errorMessage = l10n.telsizHotspotStoppedBySystem;
      notifyListeners();
    });
  }
  static final LocalTelsizController instance = LocalTelsizController._();

  LocalPhase phase = LocalPhase.idle;
  HotspotInfo? hotspot;
  String? errorMessage;

  /// Kalıcı izin reddi: ekran ayarları açmayı önerir.
  bool permissionPermanentlyDenied = false;

  bool get isSupported => HotspotService.instance.isSupported;
  bool get isLive => phase == LocalPhase.live;
  bool get isBusy => phase == LocalPhase.starting;

  /// Rehber: hotspot'u açar.
  Future<bool> startHotspot() async {
    if (isBusy || isLive) return isLive;
    phase = LocalPhase.starting;
    errorMessage = null;
    permissionPermanentlyDenied = false;
    notifyListeners();
    try {
      hotspot = await HotspotService.instance.start();
      phase = LocalPhase.live;
      notifyListeners();
      return true;
    } on HotspotException catch (e) {
      debugPrint('TELSIZ hotspot: $e');
      permissionPermanentlyDenied = e.code == 'permission' && e.message == 'permanent';
      return _fail(_describe(e));
    } catch (e) {
      debugPrint('TELSIZ hotspot: $e');
      return _fail(l10n.telsizHotspotFailed);
    }
  }

  Future<void> stopHotspot() async {
    await HotspotService.instance.stop();
    hotspot = null;
    phase = LocalPhase.idle;
    errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    if (phase != LocalPhase.error) return;
    phase = LocalPhase.idle;
    errorMessage = null;
    notifyListeners();
  }

  bool _fail(String msg) {
    phase = LocalPhase.error;
    errorMessage = msg;
    notifyListeners();
    return false;
  }

  String _describe(HotspotException e) {
    switch (e.code) {
      case 'permission':
        return l10n.telsizHotspotPermission;
      case 'location_off':
        return l10n.telsizHotspotLocationOff;
      case 'unsupported':
        return l10n.telsizHotspotUnsupported;
      case 'incompatible':
        return l10n.telsizHotspotIncompatible;
      default:
        return l10n.telsizHotspotFailed;
    }
  }
}
