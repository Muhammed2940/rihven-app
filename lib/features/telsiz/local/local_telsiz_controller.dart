import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/services/telsiz_foreground_service.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../auth/models/user_model.dart';
import '../providers/telsiz_controller.dart';
import 'hotspot_service.dart';
import 'local_audio.dart';
import 'local_client.dart';
import 'local_hub.dart';
import 'local_protocol.dart';

enum LocalRole { none, guide, guest }

enum LocalPhase {
  idle,

  /// Rehber: hotspot/merkez açılıyor. Misafir: rehber aranıyor / bağlanıyor.
  starting,
  live,

  /// Misafir: yayın bitti ya da bağlantı koptu ([endReason]).
  ended,
  error,
}

/// Telsiz "Hotspot modu" (internetsiz).
///
/// - Rehber: hotspot açar (Android: uygulama açar; iPhone: rehber Ayarlar'dan açar ve
///   ağ bilgisini bir kez girer), yerel merkezi ([LocalHub]) başlatır, mikrofonu dağıtır,
///   söz isteyenlerden birine söz verir; o misafirin sesi herkese aktarılır.
/// - Misafir: rehberin Wi-Fi'ına bağlıyken rehberi bulur ([LocalClient.discover]),
///   dinler, "Söz İste" der; söz verilince mikrofonu kendiliğinden açılır (söz bitene kadar).
///
/// Uygulama genelinde tek örnek; internetli [TelsizController]'dan bağımsızdır
/// (ikisi aynı anda çalışmaz).
class LocalTelsizController extends ChangeNotifier {
  LocalTelsizController._() {
    HotspotService.instance.onStopped.listen((_) {
      if (role != LocalRole.guide || phase == LocalPhase.idle) return;
      _teardown();
      _fail(l10n.telsizHotspotStoppedBySystem);
    });
    HotspotService.instance.onWifiLost.listen((_) {
      if (isGuest && isLive) _onGuestClosed('lost');
    });
  }
  static final LocalTelsizController instance = LocalTelsizController._();

  static const _kManualSsid = 'telsiz_manual_ssid';
  static const _kManualPass = 'telsiz_manual_pass';

  LocalRole role = LocalRole.none;
  LocalPhase phase = LocalPhase.idle;
  String? errorMessage;
  String? endReason;
  bool permissionPermanentlyDenied = false;

  /// Rehber: ağ bilgisi (QR). [manualHotspot]: iPhone'da rehberin girdiği bilgi.
  HotspotInfo? hotspot;
  bool manualHotspot = false;

  bool micEnabled = true;
  DateTime? startedAt;

  // Ortak durum
  String speakerUid = '';
  String speakerName = '';
  bool guestTalking = false;
  int listenerCount = 0;

  // Misafir
  String guideName = '';
  bool talkRequested = false;
  bool talking = false;
  String? _myUid;

  final ValueNotifier<double> levelNotifier = ValueNotifier(0);

  LocalHub? _hub;
  LocalClient? _client;
  final LocalMic _mic = LocalMic();
  final LocalPlayer _player = LocalPlayer();
  Timer? _levelDecay;
  bool _boundWifi = false;
  bool _joinedWifi = false;
  bool _probing = false;

  /// Misafir "Durdur" dediyse aynı ekranda kendiliğinden yeniden bağlanma.
  bool autoJoinEnabled = true;

  /// Uygulamanın kendisi hotspot açabiliyor mu (Android). iPhone'da false: rehber elle açar.
  bool get canOpenHotspot => HotspotService.instance.isSupported;
  bool get isLive => phase == LocalPhase.live;
  bool get isBusy => phase == LocalPhase.starting;
  bool get isGuide => role == LocalRole.guide;
  bool get isGuest => role == LocalRole.guest;
  bool get canTalk => isGuest && speakerUid.isNotEmpty && speakerUid == _myUid;

  List<LocalPeer> get peers => _hub?.peers ?? const [];
  List<LocalTalkRequest> get requests => _hub?.requests ?? const [];

  /// Rehber telefonunun yerel adresleri (teşhis için rehber ekranında).
  List<String> get localAddresses => _hub?.addresses ?? const [];

  double get volume => _player.gain;

  // =================================================================== Rehber

  /// Daha önce girilmiş elle hotspot bilgisi (iPhone rehber).
  Future<HotspotInfo?> savedManualHotspot() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_kManualSsid) ?? '';
    if (s.isEmpty) return null;
    return HotspotInfo(s, p.getString(_kManualPass) ?? '');
  }

  /// Rehber: hotspot + yerel merkez + mikrofon. [manual] verilirse (iPhone) hotspot
  /// açılmaz, rehberin Ayarlar'dan açtığı ağ kullanılır.
  Future<bool> startGuide({required UserModel user, HotspotInfo? manual}) async {
    if (isBusy || isLive) return isLive;
    if (TelsizController.instance.isActive) return _fail(l10n.telsizLocalBusyCloud);
    role = LocalRole.guide;
    phase = LocalPhase.starting;
    errorMessage = null;
    permissionPermanentlyDenied = false;
    notifyListeners();
    try {
      final mic = await Permission.microphone.request();
      if (!mic.isGranted) {
        permissionPermanentlyDenied = mic.isPermanentlyDenied;
        return _fail(mic.isPermanentlyDenied ? l10n.telsizMicPermanentlyDenied : l10n.telsizMicRequired);
      }
      await TelsizForegroundService.requestNotificationPermission();
      if (manual != null) {
        hotspot = manual;
        manualHotspot = true;
        final p = await SharedPreferences.getInstance();
        await p.setString(_kManualSsid, manual.ssid);
        await p.setString(_kManualPass, manual.password);
      } else {
        hotspot = await HotspotService.instance.start();
        manualHotspot = false;
      }
      // Ön plan servisi mikrofondan önce (Android 14+).
      await TelsizForegroundService.start(
        microphone: true,
        title: l10n.telsizNotifBroadcastTitle,
        text: l10n.telsizLocalNotifGuide,
      );
      final hub = LocalHub(
        guideName: user.userName.isNotEmpty ? user.userName : l10n.telsizGuide,
        onChanged: _onHubChanged,
        onGuestAudio: (pcm) {
          _player.push(pcm);
          _showLevel(pcm);
        },
      );
      await hub.start();
      _hub = hub;
      await HotspotService.instance.wifiLowLatency(true);
      await _player.init();
      micEnabled = true;
      await _mic.start((frame) {
        final h = _hub;
        if (h == null || !micEnabled) return;
        h.sendGuideFrame(frame);
        if (!h.guestTalking) _showLevel(frame);
      });
      startedAt = DateTime.now();
      phase = LocalPhase.live;
      notifyListeners();
      return true;
    } on HotspotException catch (e) {
      debugPrint('TELSIZ hotspot: $e');
      permissionPermanentlyDenied = e.code == 'permission' && e.message == 'permanent';
      await _teardown();
      return _fail(_describe(e));
    } catch (e) {
      debugPrint('TELSIZ yerel rehber: $e');
      await _teardown();
      return _fail(l10n.telsizHotspotFailed);
    }
  }

  Future<void> stopGuide() async {
    if (!isGuide) return;
    await _teardown();
    role = LocalRole.none;
    phase = LocalPhase.idle;
    notifyListeners();
  }

  void toggleMute() {
    if (!isGuide || !isLive) return;
    micEnabled = !micEnabled;
    if (!micEnabled) levelNotifier.value = 0;
    notifyListeners();
  }

  void grant(String uid) => _hub?.grant(uid);
  void reject(String uid) => _hub?.reject(uid);
  void revoke() => _hub?.revoke();
  void kick(String uid) => _hub?.kick(uid);

  void _onHubChanged() {
    final h = _hub;
    if (h == null) return;
    speakerUid = h.speakerUid;
    speakerName = h.speakerName;
    guestTalking = h.guestTalking;
    listenerCount = h.peers.length;
    notifyListeners();
  }

  // =================================================================== Misafir

  /// Misafir: Telsiz ekranı açıkken arada bir çağrılır. Telefon rehberin (internetsiz)
  /// Wi-Fi'ına bağlıysa ve rehber yayındaysa dinlemeyi kendiliğinden başlatır.
  Future<void> autoDetect(UserModel user) async {
    if (!autoJoinEnabled || _probing) return;
    // Boşta, ya da misafir olarak önceki deneme hata verdi / yayın bitti: yeniden aranır.
    final idle = role == LocalRole.none && phase == LocalPhase.idle;
    final retry = role == LocalRole.guest && (phase == LocalPhase.error || phase == LocalPhase.ended);
    if (!idle && !retry) return;
    if (TelsizController.instance.isActive) return;
    _probing = true;
    var bound = false;
    try {
      if (HotspotService.instance.isSupported) {
        final w = await HotspotService.instance.wifiState();
        // Otel/ev Wi-Fi'ı (internetli) rehber hotspot'u değildir.
        if (!w.connected || w.validated) return;
        bound = await HotspotService.instance.bindToWifi(true);
      }
      final host = await LocalClient.quickFind();
      if (host == null || (role != LocalRole.none && !retry)) {
        if (bound) await HotspotService.instance.bindToWifi(false);
        return;
      }
      _boundWifi = bound;
      bound = false;
      if (retry) {
        role = LocalRole.none;
        phase = LocalPhase.idle;
      }
      await startGuest(user: user, knownHost: host);
    } catch (e) {
      debugPrint('TELSIZ yerel otomatik: $e');
      if (bound) await HotspotService.instance.bindToWifi(false);
    } finally {
      _probing = false;
    }
  }

  /// Misafir: QR'daki ağa bağlanıp (Android 10+, sistem bir kez onay sorar) dinlemeye başlar.
  /// Uygulama içinden bağlanılamıyorsa false: misafir Wi-Fi'a ayarlardan bağlanır.
  Future<bool> joinFromQr({required UserModel user, required HotspotInfo info}) async {
    if (isBusy || isLive) return isLive;
    role = LocalRole.guest;
    phase = LocalPhase.starting;
    errorMessage = null;
    notifyListeners();
    final ok = await HotspotService.instance.joinWifi(info);
    if (!ok) {
      role = LocalRole.none;
      return _fail(l10n.telsizLocalJoinFailed(info.ssid));
    }
    _joinedWifi = true;
    role = LocalRole.none;
    phase = LocalPhase.idle;
    return startGuest(user: user);
  }

  /// Misafir: rehberin Wi-Fi'ında rehberi bulur ve dinlemeye başlar.
  Future<bool> startGuest({required UserModel user, String? knownHost}) async {
    if (isBusy || isLive) return isLive;
    if (TelsizController.instance.isActive) await TelsizController.instance.stopListening();
    role = LocalRole.guest;
    phase = LocalPhase.starting;
    errorMessage = null;
    endReason = null;
    _myUid = user.id;
    speakerUid = speakerName = '';
    talkRequested = talking = guestTalking = false;
    autoJoinEnabled = true;
    notifyListeners();
    try {
      if (!_joinedWifi && !_boundWifi && HotspotService.instance.isSupported) {
        final w = await HotspotService.instance.wifiState();
        // İnternetsiz Wi-Fi: mobil veri açıkken yerel trafik de oraya gitsin.
        if (w.connected && !w.validated) _boundWifi = await HotspotService.instance.bindToWifi(true);
      }
      final host = knownHost ?? await LocalClient.discover();
      if (host == null) {
        await _teardown();
        return _fail(l10n.telsizLocalNotFound);
      }
      await _player.init();
      final client = LocalClient(
        uid: user.id,
        name: user.userName.isNotEmpty ? user.userName : l10n.telsizGuest,
        onState: _onGuestState,
        // İki yönlü: konuşurken de rehberi duyar (merkez konuşana kendi sesini göndermez;
        // yankıyı telefonun yankı gidericisi bastırır).
        onAudio: (pcm) {
          _player.push(pcm);
          if (!talking) _showLevel(pcm);
        },
        onClosed: _onGuestClosed,
      );
      await client.connect(host);
      _client = client;
      await HotspotService.instance.wifiLowLatency(true);
      guideName = client.guideName.isNotEmpty ? client.guideName : l10n.telsizGuide;
      await TelsizForegroundService.start(
        microphone: false,
        title: l10n.telsizNotifListeningTitle,
        text: l10n.telsizNotifListeningText(guideName),
      );
      startedAt = DateTime.now();
      phase = LocalPhase.live;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('TELSIZ yerel misafir: $e');
      await _teardown();
      return _fail(l10n.telsizLocalConnectFailed);
    }
  }

  Future<void> stopGuest() async {
    if (!isGuest) return;
    autoJoinEnabled = false;
    await _teardown();
    role = LocalRole.none;
    phase = LocalPhase.idle;
    notifyListeners();
  }

  Future<void> setVolume(double v) async {
    _player.gain = v.clamp(0.0, 2.0);
    notifyListeners();
  }

  Future<void> requestTalk() async {
    final c = _client;
    if (c == null || !isLive) return;
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      GlobalSnackbar.showError(mic.isPermanentlyDenied ? l10n.telsizMicPermanentlyDenied : l10n.telsizMicRequired);
      if (mic.isPermanentlyDenied) await openAppSettings();
      return;
    }
    c.requestTalk();
    talkRequested = true;
    notifyListeners();
  }

  void cancelTalkRequest() {
    _client?.cancelRequest();
    talkRequested = false;
    notifyListeners();
  }

  Future<void> releaseTalk() async {
    await stopTalking();
    _client?.releaseTalk();
  }

  Future<void> startTalking() async {
    final c = _client;
    if (!canTalk || talking || c == null) return;
    talking = true;
    notifyListeners();
    try {
      await _mic.start((frame) {
        if (!talking) return;
        c.sendFrame(frame);
        _showLevel(frame);
      });
      if (!talking) await _mic.stop(); // buton mikrofon açılırken bırakıldı
    } catch (e) {
      debugPrint('TELSIZ yerel bas-konuş: $e');
      talking = false;
      _player.muted = false;
      notifyListeners();
      GlobalSnackbar.showError(l10n.telsizConnectFailed);
    }
  }

  Future<void> stopTalking() async {
    if (!talking) return;
    talking = false;
    notifyListeners();
    await _mic.stop();
    _player.muted = false;
  }

  void _onGuestState(Map<String, dynamic> m) {
    final wasMine = canTalk;
    speakerUid = m['speaker_uid'] as String? ?? '';
    speakerName = m['speaker_name'] as String? ?? '';
    guestTalking = m['talking'] == true && speakerUid != _myUid;
    talkRequested = m['requested'] == true;
    final n = m['listeners'];
    if (n is int) listenerCount = n;
    if (!wasMine && canTalk) {
      GlobalSnackbar.showSuccess(l10n.telsizTalkGranted);
      startTalking(); // söz gelince mikrofon kendiliğinden açılır
    } else if (wasMine && !canTalk) {
      if (talking) stopTalking();
      GlobalSnackbar.showInfo(l10n.telsizTalkRevoked);
    }
    notifyListeners();
  }

  void _onGuestClosed(String reason) {
    if (!isGuest) return;
    _client = null;
    _teardown().then((_) {
      phase = LocalPhase.ended;
      endReason = reason;
      notifyListeners();
    });
  }

  /// "Yayın bitti" / hata uyarısını kapatır.
  void clearEnded() {
    if (phase != LocalPhase.ended && phase != LocalPhase.error) return;
    role = LocalRole.none;
    phase = LocalPhase.idle;
    errorMessage = null;
    endReason = null;
    notifyListeners();
  }

  // =================================================================== Ortak

  void _showLevel(Uint8List pcm) {
    final l = LocalProtocol.level(pcm);
    final prev = levelNotifier.value;
    final next = l > prev ? l : prev * 0.8 + l * 0.2;
    if ((next - prev).abs() > 0.01) levelNotifier.value = next;
    _levelDecay?.cancel();
    _levelDecay = Timer(const Duration(milliseconds: 300), () => levelNotifier.value = 0);
  }

  Future<void> _teardown() async {
    _levelDecay?.cancel();
    talking = false;
    await _mic.stop();
    await _hub?.stop();
    _hub = null;
    await _client?.close();
    _client = null;
    await _player.dispose();
    await HotspotService.instance.wifiLowLatency(false);
    if (role == LocalRole.guide && !manualHotspot) await HotspotService.instance.stop();
    if (_boundWifi) {
      await HotspotService.instance.bindToWifi(false);
      _boundWifi = false;
    }
    if (_joinedWifi) {
      await HotspotService.instance.leaveWifi();
      _joinedWifi = false;
    }
    await TelsizForegroundService.stop();
    hotspot = role == LocalRole.guide && manualHotspot ? hotspot : null;
    levelNotifier.value = 0;
    speakerUid = speakerName = '';
    guestTalking = false;
    talkRequested = false;
    listenerCount = 0;
    startedAt = null;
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
