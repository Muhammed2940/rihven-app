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
      }
    });
  }
  static final HotspotService instance = HotspotService._();

  static const _ch = MethodChannel('umrerehberim/hotspot');
  final _stopped = StreamController<void>.broadcast();
  HotspotInfo? _info;

  bool get isSupported => !kIsWeb && Platform.isAndroid;
  HotspotInfo? get info => _info;

  /// Sistem hotspot'u kapattığında (ör. kullanıcı Wi-Fi'ı açtı) tetiklenir.
  Stream<void> get onStopped => _stopped.stream;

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
