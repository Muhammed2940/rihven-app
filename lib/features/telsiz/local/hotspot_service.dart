import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Hotspot açma sonucu.
class HotspotInfo {
  final String ssid;
  final String password;
  const HotspotInfo(this.ssid, this.password);

  /// Telefon kamerasının ve uygulama içi okuyucunun tanıdığı Wi-Fi QR biçimi.
  String get qrData => 'WIFI:T:WPA;S:${_esc(ssid)};P:${_esc(password)};;';

  static String _esc(String v) => v.replaceAllMapped(RegExp(r'([\\;,":])'), (m) => '\\${m[1]}');

  /// `WIFI:T:WPA;S:ağ;P:şifre;;` biçimini çözer; değilse null.
  static HotspotInfo? tryParse(String raw) {
    if (!raw.startsWith('WIFI:')) return null;
    final fields = <String, String>{};
    final body = raw.substring(5);
    var key = StringBuffer();
    var val = StringBuffer();
    var inVal = false;
    for (var i = 0; i < body.length; i++) {
      final ch = body[i];
      if (ch == '\\' && i + 1 < body.length) {
        (inVal ? val : key).write(body[++i]);
      } else if (!inVal && ch == ':') {
        inVal = true;
      } else if (ch == ';') {
        if (key.isNotEmpty) fields[key.toString()] = val.toString();
        key = StringBuffer();
        val = StringBuffer();
        inVal = false;
      } else {
        (inVal ? val : key).write(ch);
      }
    }
    final ssid = fields['S'] ?? '';
    if (ssid.isEmpty) return null;
    return HotspotInfo(ssid, fields['P'] ?? '');
  }
}

/// Misafirin Wi-Fi durumu.
class WifiState {
  final bool connected;

  /// Android: bu Wi-Fi'da internet doğrulandı mı (otel Wi-Fi'ı true, rehber hotspot'u false).
  final bool validated;
  final String? gateway;
  const WifiState({required this.connected, required this.validated, this.gateway});
}

class HotspotException implements Exception {
  /// permission, location_off, unsupported, incompatible, disallowed, no_channel, busy, generic
  final String code;
  final String? message;
  const HotspotException(this.code, [this.message]);
  @override
  String toString() => 'HotspotException($code): $message';
}

/// Android'in yalnız yerel (internet paylaşmayan) hotspot'u. Yerel kanal:
/// `android/.../LocalHotspot.kt`. iOS uygulamalara hotspot açtırmaz: orada
/// [isSupported] false, misafir tarafı ([wifiGateway]) yine kullanılabilir.
class HotspotService {
  HotspotService._() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'stopped') {
        _info = null;
        _stopped.add(null);
      } else if (call.method == 'wifiLost') {
        _wifiLost.add(null);
      }
    });
  }
  static final HotspotService instance = HotspotService._();

  static const _ch = MethodChannel('umrerehberim/hotspot');
  final _stopped = StreamController<void>.broadcast();
  final _wifiLost = StreamController<void>.broadcast();
  HotspotInfo? _info;

  bool get isSupported => !kIsWeb && Platform.isAndroid;
  HotspotInfo? get info => _info;

  /// Sistem hotspot'u kapattığında (ör. kullanıcı Wi-Fi'ı açtı) tetiklenir.
  Stream<void> get onStopped => _stopped.stream;

  /// Misafir: uygulamanın QR ile bağlandığı Wi-Fi koptu.
  Stream<void> get onWifiLost => _wifiLost.stream;

  /// Uygulama içinden Wi-Fi'a bağlanabilir mi (Android 10+). Değilse misafir
  /// telefonun kamerasıyla ya da ayarlardan bağlanır.
  Future<bool> get canJoinWifi async => isSupported && await _sdkInt() >= 29;

  /// İzinleri ister ve hotspot'u açar.
  Future<HotspotInfo> start() async {
    if (!isSupported) throw const HotspotException('unsupported');
    await _ensurePermissions();
    try {
      final r = await _ch.invokeMapMethod<String, dynamic>('start');
      final ssid = r?['ssid'] as String? ?? '';
      final pw = r?['password'] as String? ?? '';
      if (ssid.isEmpty) throw const HotspotException('generic', 'SSID boş');
      return _info = HotspotInfo(ssid, pw);
    } on PlatformException catch (e) {
      throw HotspotException(e.code, e.message);
    }
  }

  Future<void> stop() async {
    _info = null;
    if (!isSupported) return;
    try {
      await _ch.invokeMethod('stop');
    } catch (e) {
      debugPrint('Hotspot kapatma: $e');
    }
  }

  /// Bağlı Wi-Fi'ın ağ geçidi: rehberin hotspot'una bağlı misafirde rehber telefonu.
  /// iOS'ta yerel kanal yok; null döner (yayın aranırken yaygın adresler denenir).
  Future<String?> wifiGateway() async {
    if (!isSupported) return null;
    try {
      return await _ch.invokeMethod<String>('wifiGateway');
    } catch (_) {
      return null;
    }
  }

  /// Misafir (Android): uygulama trafiğini Wi-Fi'a bağlar / çözer. Yerel dinleme
  /// sürerken Firebase gibi internet istekleri de bu ağa gider (internet yoksa başarısız olur).
  Future<bool> bindToWifi(bool bind) async {
    if (!isSupported) return false;
    try {
      return await _ch.invokeMethod<bool>('bindWifi', {'bind': bind}) ?? false;
    } catch (e) {
      debugPrint('TELSIZ Wi-Fi bağlama: $e');
      return false;
    }
  }

  Future<WifiState> wifiState() async {
    if (!isSupported) return const WifiState(connected: false, validated: false);
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('wifiState');
      return WifiState(
        connected: m?['connected'] == true,
        validated: m?['validated'] == true,
        gateway: m?['gateway'] as String?,
      );
    } catch (_) {
      return const WifiState(connected: false, validated: false);
    }
  }

  /// Misafir (Android 10+): QR'daki ağa bağlanır. Sistem bir kez onay sorar; onaylanınca
  /// uygulama trafiği bu ağa bağlanır. Reddedilir ya da desteklenmezse false.
  Future<bool> joinWifi(HotspotInfo info) async {
    if (!await canJoinWifi) return false;
    try {
      return await _ch.invokeMethod<bool>('connectWifi', {'ssid': info.ssid, 'password': info.password}) ?? false;
    } catch (e) {
      debugPrint('TELSIZ Wi-Fi katılma: $e');
      return false;
    }
  }

  /// Yayın sürerken Wi-Fi güç tasarrufunu kapatır (Android). Ses paketleri yığın halinde
  /// gelmesin diye; yayın bitince mutlaka `false` ile bırakılır (pil).
  Future<void> wifiLowLatency(bool on) async {
    if (!isSupported) return;
    try {
      await _ch.invokeMethod('wifiLowLatency', {'on': on});
    } catch (e) {
      debugPrint('TELSIZ Wi-Fi düşük gecikme: $e');
    }
  }

  /// Rehber işaretini dinlerken (Android): bazı telefonlar Wi-Fi'da yayın paketini kilitsiz atar.
  /// Kilit tektir (yerelde sayaçsız); telsiz ve Arkadaş Takibi aynı anda kullanabilsin diye
  /// sahip başına tutulur: son sahip bırakınca kilit kalkar.
  Future<void> multicastLock(bool on, {String owner = 'telsiz'}) async {
    if (!isSupported) return;
    on ? _mcOwners.add(owner) : _mcOwners.remove(owner);
    final want = _mcOwners.isNotEmpty;
    if (!on && want) return; // başka sahip hâlâ kullanıyor
    try {
      await _ch.invokeMethod('multicastLock', {'on': want});
    } catch (_) {}
  }

  final Set<String> _mcOwners = {};

  Future<void> leaveWifi() async {
    if (!isSupported) return;
    try {
      await _ch.invokeMethod('disconnectWifi');
    } catch (_) {}
  }

  Future<void> _ensurePermissions() async {
    final sdk = await _sdkInt();
    if (sdk >= 33) {
      final s = await Permission.nearbyWifiDevices.request();
      if (!s.isGranted) throw HotspotException('permission', s.isPermanentlyDenied ? 'permanent' : null);
    } else {
      final s = await Permission.locationWhenInUse.request();
      if (!s.isGranted) throw HotspotException('permission', s.isPermanentlyDenied ? 'permanent' : null);
      if (!await Permission.location.serviceStatus.isEnabled) throw const HotspotException('location_off');
    }
  }

  static int? _sdk;
  Future<int> _sdkInt() async {
    if (_sdk != null) return _sdk!;
    try {
      _sdk = await _ch.invokeMethod<int>('sdkInt');
    } catch (_) {}
    return _sdk ??= 33;
  }
}
