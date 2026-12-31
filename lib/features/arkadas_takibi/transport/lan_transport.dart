import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../telsiz/local/hotspot_service.dart';
import '../../telsiz/local/udp_sender.dart';
import '../models/arkadas_models.dart';
import '../protocol/friend_packet.dart';
import 'mesh_transport.dart';

/// Yerel ağ taşıması: aynı Wi-Fi'daki (rehberin/arkadaşın hotspot'u, internetsiz otel
/// Wi-Fi'ı) telefonlar UDP yayınla demet paylaşır. İnternet gerekmez.
///
/// Telsizin altyapısı yeniden kullanılır: [HotspotService] (hotspot açma, ağ geçidi,
/// çoklu yayın kilidi) ve [UdpSender] (meşgul sokette paket kaybını önleyen kuyruk).
/// Telsiz 47800-47802'yi kullanır; burada 47803.
class LanTransport implements MeshTransport {
  LanTransport({this.port = defaultPort, HotspotService? hotspot}) : _hotspot = hotspot ?? HotspotService.instance;

  static const int defaultPort = 47803;

  /// iOS'ta UDP yayını `com.apple.developer.networking.multicast` yetkisi ister (Apple'a ayrıca
  /// başvurulur). Yetki alınana kadar iPhone'da yalnız Bluetooth ve internet kullanılır.
  static bool get destekli => !kIsWeb && !Platform.isIOS;
  final int port;
  final HotspotService _hotspot;

  @override
  FixSource get source => FixSource.yerelAg;

  final _status = ValueNotifier(const TransportStatus(TransportState.off));
  @override
  ValueListenable<TransportStatus> get status => _status;

  MeshHub? _hub;
  RawDatagramSocket? _socket;
  UdpSender? _sender;
  Timer? _timer;
  bool _moving = true;
  bool _urgent = false;
  DateTime? _lastSend;
  final Map<String, DateTime> _peers = {};
  static const _maxPeers = 64;

  // UDP sel koruması: saniyede en çok bu kadar demet işlenir.
  static const _maxPerSecond = 40;
  int _windowSec = 0;
  int _windowCount = 0;
  DateTime? _lastStatus;

  /// Herkese yayın anahtarı: yayın tek seferde tüm eşlere gider; ayrı ayrı izlenmez.
  static const _broadcastPeer = 'lan*';

  Duration get _interval => _urgent
      ? const Duration(seconds: 2)
      : (_moving ? const Duration(seconds: 5) : const Duration(seconds: 20));

  /// Değişiklik olmasa da bu sürede bir yayın (yeni katılanlar herkesin son konumunu alsın).
  static const _refresh = Duration(seconds: 30);

  @override
  Future<void> start(MeshHub hub) async {
    _hub = hub;
    if (_socket != null) return;
    if (kIsWeb) {
      _status.value = const TransportStatus(TransportState.unsupported);
      return;
    }
    try {
      final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port, reuseAddress: true);
      s.broadcastEnabled = true;
      _socket = s;
      _sender = UdpSender(s);
      s.listen((ev) {
        if (ev == RawSocketEvent.read) {
          Datagram? d;
          while ((d = s.receive()) != null) {
            _onDatagram(d!);
          }
        } else if (ev == RawSocketEvent.write) {
          _sender?.onWritable();
        }
      });
      await _hotspot.multicastLock(true, owner: 'arkadas');
    } catch (e) {
      debugPrint('ARKADAS yerel ağ soketi: $e');
      _status.value = const TransportStatus(TransportState.unsupported);
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
    _status.value = const TransportStatus(TransportState.running);
    _tick(force: true);
  }

  void _onDatagram(Datagram d) {
    final sec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (sec != _windowSec) {
      _windowSec = sec;
      _windowCount = 0;
    }
    if (++_windowCount > _maxPerSecond) return;
    final b = FriendBundle.decode(d.data);
    final hub = _hub;
    if (b == null || hub == null) return;
    final node = hexOf(b.nodeId);
    if (node == hexOf(hub.nodeId)) return; // kendi yayınımız
    _peers.remove(node);
    _peers[node] = DateTime.now();
    while (_peers.length > _maxPeers) {
      _peers.remove(_peers.keys.first);
    }
    hub.onPackets(node, b.packets, FixSource.yerelAg);
    // Arayüz her datagramda yeniden çizilmesin.
    final now = DateTime.now();
    if (_lastStatus == null || now.difference(_lastStatus!) > const Duration(seconds: 2)) _publish();
  }

  void _publish() {
    final now = DateTime.now();
    _lastStatus = now;
    _peers.removeWhere((_, t) => now.difference(t) > const Duration(minutes: 2));
    final last = _peers.values.fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    _status.value = TransportStatus(TransportState.running, peers: _peers.length, lastExchange: last);
  }

  Future<List<InternetAddress>> _targets() async {
    final out = <InternetAddress>[InternetAddress('255.255.255.255')];
    // Hotspot/Wi-Fi alt ağı (10.x de olabilir): ağ geçidinden /24 yayın adresi.
    final gw = await _hotspot.wifiGateway();
    final parts = gw?.split('.');
    if (parts != null && parts.length == 4) out.add(InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'));
    // Hotspot'u bu telefon açtıysa kendi arayüzlerinin /24 yayını.
    try {
      for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final a in i.addresses) {
          final p = a.address.split('.');
          if (a.isLoopback || p.length != 4) continue;
          final bc = '${p[0]}.${p[1]}.${p[2]}.255';
          if (!out.any((x) => x.address == bc)) out.add(InternetAddress(bc));
        }
      }
    } catch (_) {}
    return out;
  }

  Future<void> _tick({bool force = false}) async {
    final s = _sender, hub = _hub;
    if (s == null || hub == null) return;
    final now = DateTime.now();
    final due = _lastSend == null || now.difference(_lastSend!) >= _interval;
    final stale = _lastSend == null || now.difference(_lastSend!) >= _refresh;
    if (!force && !due) return;
    // Yeni paket yoksa yalnız tazeleme aralığında yayınla (gereksiz trafik yok).
    if (!force && !stale && !(hubHasNew?.call() ?? true)) return;
    if (stale) _resetBroadcastMemory?.call();
    final packets = hub.packetsFor(_broadcastPeer, FriendBundle.lanMaxBytes);
    if (packets.isEmpty) return;
    final data = FriendBundle.encode(hub.nodeId, packets, maxBytes: FriendBundle.lanMaxBytes);
    for (final t in await _targets()) {
      s.send(data, t, port);
    }
    _lastSend = now;
  }

  /// Motor bağlanır: yayına gidecek yeni paket var mı / yayın hafızasını sıfırla.
  bool Function()? hubHasNew;
  void Function()? _resetBroadcastMemory;
  set onRefresh(void Function() f) => _resetBroadcastMemory = f;

  static String get broadcastPeer => _broadcastPeer;

  @override
  void setMoving(bool moving) => _moving = moving;

  @override
  void setUrgent(bool urgent) => _urgent = urgent;

  @override
  void nudge() => _tick(force: true);

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _sender?.clear();
    _socket?.close();
    _socket = null;
    _sender = null;
    _peers.clear();
    await _hotspot.multicastLock(false, owner: 'arkadas');
    _status.value = const TransportStatus(TransportState.off);
  }
}
