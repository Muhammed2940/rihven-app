import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'hotspot_service.dart';
import 'local_protocol.dart';
import 'udp_sender.dart';

/// Misafir: rehberin yerel merkezine bağlanır. Bkz. [LocalProtocol].
class LocalClient {
  LocalClient({
    required this.uid,
    required this.name,
    required this.onState,
    required this.onAudio,
    required this.onClosed,
  });

  final String uid;
  final String name;

  /// Merkezden `state` mesajı geldi.
  final void Function(Map<String, dynamic> state) onState;

  /// Rehber ya da söz verilen misafirin ses çerçevesi.
  final void Function(Uint8List pcm) onAudio;

  /// Bağlantı koptu. [reason]: end (rehber bitirdi), kick, lost.
  final void Function(String reason) onClosed;

  WebSocket? _ws;
  RawDatagramSocket? _udp;
  UdpSender? _out;
  InternetAddress? _host;
  int _hostUdp = LocalProtocol.audioPort;
  Timer? _ping;
  int _seq = 0;
  bool _closed = false;
  String guideName = '';

  String? get host => _host?.address;

  /// Rehberin "ben buradayım" işaretini [wait] boyunca dinler; gönderenin adresi ya da null.
  static Future<String?> listenBeacon({Duration wait = const Duration(milliseconds: 2500)}) async {
    RawDatagramSocket? s;
    await HotspotService.instance.multicastLock(true);
    try {
      s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, LocalProtocol.beaconPort, reuseAddress: true);
      s.broadcastEnabled = true;
      final done = Completer<String?>();
      s.listen((e) {
        if (e != RawSocketEvent.read) return;
        Datagram? d;
        while ((d = s?.receive()) != null) {
          if (LocalProtocol.isBeacon(d!.data) && !done.isCompleted) done.complete(d.address.address);
        }
      });
      return await done.future.timeout(wait, onTimeout: () => null);
    } catch (e) {
      debugPrint('TELSIZ yerel işaret dinlenemedi: $e');
      return null;
    } finally {
      s?.close();
      await HotspotService.instance.multicastLock(false);
    }
  }

  static Future<bool> _probe(String ip, Duration t) async {
    try {
      final s = await Socket.connect(ip, LocalProtocol.controlPort, timeout: t);
      s.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Hızlı yoklama (ekran açıkken arada bir): işaret, ağ geçidi ve x.x.x.1; kısa zaman aşımı.
  static Future<String?> quickFind() async {
    final b = await listenBeacon(wait: const Duration(milliseconds: 1500));
    if (b != null && await _probe(b, const Duration(seconds: 2))) {
      debugPrint('TELSIZ yerel rehber işaretle bulundu: $b');
      return b;
    }
    final cands = <String>{};
    final gw = await HotspotService.instance.wifiGateway();
    if (gw != null) cands.add(gw);
    for (final ip in await _ownWifiAddresses()) {
      cands.add('${ip.substring(0, ip.lastIndexOf('.') + 1)}1');
    }
    for (final ip in cands) {
      try {
        final s = await Socket.connect(ip, LocalProtocol.controlPort, timeout: const Duration(milliseconds: 600));
        s.destroy();
        return ip;
      } catch (_) {}
    }
    return null;
  }

  /// Rehberi bulur: önce işaret, sonra Wi-Fi ağ geçidi (Android), sonra aynı /24 ağdaki adresler.
  /// Bulunamazsa null.
  static Future<String?> discover() async {
    final b = await listenBeacon();
    if (b != null && await _probe(b, const Duration(seconds: 2))) {
      debugPrint('TELSIZ yerel rehber işaretle bulundu: $b');
      return b;
    }
    final own = await _ownWifiAddresses();
    final gw0 = await HotspotService.instance.wifiGateway();
    debugPrint('TELSIZ yerel arama: işaret yok, ağ geçidi $gw0, kendi adresler $own');
    final tried = <String>{};
    Future<bool> probe(String ip, Duration t) async {
      if (!tried.add(ip)) return false;
      try {
        final s = await Socket.connect(ip, LocalProtocol.controlPort, timeout: t);
        s.destroy();
        return true;
      } catch (_) {
        return false;
      }
    }

    final gw = gw0;
    if (gw != null && await probe(gw, const Duration(seconds: 2))) return gw;

    for (final ip in own) {
      final prefix = ip.substring(0, ip.lastIndexOf('.') + 1);
      if (await probe('${prefix}1', const Duration(milliseconds: 800))) return '${prefix}1';
    }
    // Tarama: 32'lik gruplar, 400 ms zaman aşımı (~3 sn).
    for (final ip in own) {
      final prefix = ip.substring(0, ip.lastIndexOf('.') + 1);
      final hosts = [for (var i = 2; i < 255; i++) '$prefix$i']..remove(ip);
      for (var i = 0; i < hosts.length; i += 32) {
        final batch = hosts.sublist(i, (i + 32).clamp(0, hosts.length));
        final ok = await Future.wait(batch.map((h) => probe(h, const Duration(milliseconds: 400))));
        final idx = ok.indexOf(true);
        if (idx >= 0) return batch[idx];
      }
    }
    debugPrint('TELSIZ yerel rehber bulunamadı (işaret, ağ geçidi ve tarama).');
    return null;
  }

  /// Özel ağ (192.168/10/172.16-31) IPv4 adresleri; mobil veri arayüzleri hariç.
  static Future<List<String>> _ownWifiAddresses() async {
    final out = <String>[];
    try {
      final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
      for (final n in list) {
        final name = n.name.toLowerCase();
        if (name.startsWith('rmnet') || name.startsWith('pdp') || name.startsWith('ccmni') || name.startsWith('lo')) {
          continue;
        }
        for (final a in n.addresses) {
          final s = a.address;
          final p = s.split('.').map(int.tryParse).toList();
          if (p.length != 4 || p.contains(null)) continue;
          final private = p[0] == 192 && p[1] == 168 ||
              p[0] == 10 ||
              (p[0] == 172 && p[1]! >= 16 && p[1]! <= 31);
          if (private) out.add(s);
        }
      }
    } catch (e) {
      debugPrint('TELSIZ yerel arayüzler: $e');
    }
    return out;
  }

  /// Bağlanır ve `welcome` bekler.
  Future<void> connect(String host) async {
    _host = InternetAddress(host);
    _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    _out = UdpSender(_udp!);
    _udp!.listen(_onUdp);
    final ws = await WebSocket.connect('ws://$host:${LocalProtocol.controlPort}${LocalProtocol.path}')
        .timeout(const Duration(seconds: 6));
    _ws = ws;
    final welcome = Completer<void>();
    ws.listen(
      (raw) {
        final m = LocalProtocol.decode(raw);
        if (m == null) return;
        switch (m['t']) {
          case 'welcome':
            guideName = m['guide'] as String? ?? '';
            final u = m['udp'];
            if (u is int) _hostUdp = u;
            if (!welcome.isCompleted) welcome.complete();
          case 'state':
            onState(m);
          case 'end':
            _finish('end');
          case 'kick':
            _finish('kick');
          case 'error':
            if (!welcome.isCompleted) welcome.completeError(StateError(m['code']?.toString() ?? 'error'));
        }
      },
      onDone: () {
        if (!welcome.isCompleted) welcome.completeError(StateError('closed'));
        _finish('lost');
      },
      onError: (Object e) {
        if (!welcome.isCompleted) welcome.completeError(e);
        _finish('lost');
      },
      cancelOnError: true,
    );
    ws.add(LocalProtocol.encode({'t': 'hello', 'uid': uid, 'name': name, 'udp': _udp!.port, 'v': LocalProtocol.version}));
    await welcome.future.timeout(const Duration(seconds: 6));
    _ping = Timer.periodic(const Duration(seconds: 5), (_) => _sendCtl({'t': 'ping'}));
  }

  void requestTalk() => _sendCtl({'t': 'req'});
  void cancelRequest() => _sendCtl({'t': 'cancel'});
  void releaseTalk() => _sendCtl({'t': 'release'});

  /// Mikrofon çerçevesi (yalnız söz verilmişken çağrılır; merkez yine denetler).
  void sendFrame(Uint8List pcm) {
    final h = _host;
    if (h == null) return;
    _out?.send(LocalProtocol.packet(kind: LocalProtocol.kindGuest, slot: 0, seq: _seq++, pcm: pcm), h, _hostUdp);
  }

  Future<void> close() async {
    _closed = true;
    _ping?.cancel();
    _out?.clear();
    _out = null;
    _udp?.close();
    _udp = null;
    try {
      await _ws?.close();
    } catch (_) {}
    _ws = null;
  }

  void _onUdp(RawSocketEvent e) {
    if (e == RawSocketEvent.write) {
      _out?.onWritable();
      return;
    }
    if (e != RawSocketEvent.read) return;
    final udp = _udp;
    if (udp == null) return;
    Datagram? d;
    while ((d = udp.receive()) != null) {
      // Yalnız merkezden gelen ses.
      if (d!.address.address != _host?.address) continue;
      if (!LocalProtocol.isPacket(d.data)) continue;
      onAudio(LocalProtocol.pcmOf(d.data));
    }
  }

  void _sendCtl(Map<String, Object?> m) {
    try {
      _ws?.add(LocalProtocol.encode(m));
    } catch (_) {}
  }

  void _finish(String reason) {
    if (_closed) return;
    close();
    onClosed(reason);
  }
}
