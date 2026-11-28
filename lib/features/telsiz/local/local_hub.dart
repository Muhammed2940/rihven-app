import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'local_protocol.dart';
import 'udp_sender.dart';

/// Merkezdeki bir misafir.
class LocalPeer {
  final int slot;
  final String uid;
  final String name;
  final WebSocket ws;
  final InternetAddress address;
  final int udpPort;
  DateTime lastSeen = DateTime.now();

  LocalPeer({
    required this.slot,
    required this.uid,
    required this.name,
    required this.ws,
    required this.address,
    required this.udpPort,
  });
}

/// Bekleyen söz isteği.
class LocalTalkRequest {
  final String uid;
  final String name;
  final DateTime at;
  const LocalTalkRequest(this.uid, this.name, this.at);
}

/// Rehber telefonundaki yerel merkez: denetim (WebSocket) + ses dağıtımı (UDP).
/// Bkz. [LocalProtocol].
class LocalHub {
  LocalHub({required this.guideName, required this.onChanged, required this.onGuestAudio});

  final String guideName;

  /// Bağlananlar / istekler / konuşan değişti (ekran yeniden çizilir).
  final VoidCallback onChanged;

  /// Söz verilen misafirin sesi (rehber hoparlöründe çalınır).
  final void Function(Uint8List pcm) onGuestAudio;

  /// Söz verilen misafirden son ses bu süreden yeniyse "konuşuyor" sayılır;
  /// bu sırada rehberin mikrofonu dağıtılmaz (ses iki kez gitmesin).
  static const Duration _talkHold = Duration(milliseconds: 400);
  static const Duration _peerTimeout = Duration(seconds: 20);

  HttpServer? _http;
  RawDatagramSocket? _beacon;
  Timer? _beaconTimer;

  /// Bu telefonun yerel (özel ağ) IPv4 adresleri: rehber ekranında gösterilir (teşhis).
  List<String> addresses = const [];
  RawDatagramSocket? _udp;
  UdpSender? _out;
  Timer? _watchdog;
  final Map<int, LocalPeer> _peers = {};
  final Map<String, LocalTalkRequest> _requests = {};
  final String _session = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  int _nextSlot = 1;
  int _seq = 0;

  String speakerUid = '';
  String speakerName = '';
  DateTime? _lastGuestAudio;
  bool _guestTalking = false;

  List<LocalPeer> get peers => _peers.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  List<LocalTalkRequest> get requests => _requests.values.toList()..sort((a, b) => a.at.compareTo(b.at));
  bool get guestTalking => _guestTalking;
  bool get isRunning => _http != null;

  Future<void> start() async {
    _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, LocalProtocol.audioPort);
    _out = UdpSender(_udp!);
    _udp!.listen(_onUdp);
    _http = await HttpServer.bind(InternetAddress.anyIPv4, LocalProtocol.controlPort, shared: true);
    _http!.listen(_onHttp, onError: (Object e) => debugPrint('TELSIZ yerel http: $e'));
    _watchdog = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    await _startBeacon();
    debugPrint('TELSIZ yerel merkez açıldı: tcp ${LocalProtocol.controlPort}, udp ${LocalProtocol.audioPort}, '
        'adresler $addresses');
  }

  /// Saniyede bir "ben buradayım": hem genel yayın (255.255.255.255) hem her yerel ağın
  /// kendi yayın adresi (x.y.z.255; genel yayın bazı telefonlarda yalnız varsayılan ağa çıkar).
  Future<void> _startBeacon() async {
    try {
      _beacon = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0)..broadcastEnabled = true;
    } catch (e) {
      debugPrint('TELSIZ yerel işaret açılamadı: $e');
      return;
    }
    final msg = utf8.encode(LocalProtocol.beacon());
    Future<void> send() async {
      final list = await localIPv4();
      if (!listEquals(list, addresses)) {
        addresses = list;
        onChanged();
      }
      final targets = {'255.255.255.255', for (final a in list) '${a.substring(0, a.lastIndexOf('.'))}.255'};
      for (final t in targets) {
        try {
          _beacon?.send(msg, InternetAddress(t), LocalProtocol.beaconPort);
        } catch (_) {}
      }
    }

    await send();
    _beaconTimer = Timer.periodic(const Duration(seconds: 1), (_) => send());
  }

  /// Özel ağ IPv4 adresleri (mobil veri arayüzleri hariç).
  static Future<List<String>> localIPv4() async {
    final out = <String>[];
    try {
      for (final n in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        final name = n.name.toLowerCase();
        if (name.startsWith('rmnet') || name.startsWith('ccmni') || name.startsWith('pdp') || name.startsWith('lo')) {
          continue;
        }
        for (final a in n.addresses) {
          final p = a.address.split('.').map(int.tryParse).toList();
          if (p.length != 4 || p.contains(null)) continue;
          if (p[0] == 192 && p[1] == 168 || p[0] == 10 || (p[0] == 172 && p[1]! >= 16 && p[1]! <= 31)) {
            out.add(a.address);
          }
        }
      }
    } catch (_) {}
    out.sort();
    return out;
  }

  Future<void> stop() async {
    _watchdog?.cancel();
    _watchdog = null;
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _beacon?.close();
    _beacon = null;
    for (final p in _peers.values.toList()) {
      _send(p, {'t': 'end'});
      try {
        await p.ws.close();
      } catch (_) {}
    }
    _peers.clear();
    _requests.clear();
    speakerUid = speakerName = '';
    _out?.clear();
    _out = null;
    _udp?.close();
    _udp = null;
    await _http?.close(force: true);
    _http = null;
  }

  // ------------------------------------------------------------ Rehber eylemleri

  /// Rehberin mikrofon çerçevesi: herkese dağıtılır (misafir konuşurken değil).
  void sendGuideFrame(Uint8List pcm) {
    if (_guestTalking || _peers.isEmpty) return;
    final pkt = LocalProtocol.packet(kind: LocalProtocol.kindGuide, slot: 0, seq: _seq++, pcm: pcm);
    for (final p in _peers.values) {
      _out?.send(pkt, p.address, p.udpPort);
    }
  }

  void grant(String uid) {
    final peer = _peerByUid(uid);
    if (peer == null) return;
    speakerUid = uid;
    speakerName = peer.name;
    _requests.remove(uid);
    _broadcastState();
  }

  void reject(String uid) {
    if (_requests.remove(uid) == null) return;
    _broadcastState();
  }

  void revoke() {
    if (speakerUid.isEmpty) return;
    speakerUid = speakerName = '';
    _setGuestTalking(false);
    _broadcastState();
  }

  void kick(String uid) {
    final peer = _peerByUid(uid);
    if (peer == null) return;
    _send(peer, {'t': 'kick'});
    _drop(peer);
  }

  // ------------------------------------------------------------ Ağ

  Future<void> _onHttp(HttpRequest req) async {
    if (req.uri.path != LocalProtocol.path || !WebSocketTransformer.isUpgradeRequest(req)) {
      req.response
        ..statusCode = HttpStatus.notFound
        ..write('umrerehberim-telsiz');
      await req.response.close();
      return;
    }
    final address = req.connectionInfo?.remoteAddress;
    final ws = await WebSocketTransformer.upgrade(req);
    ws.pingInterval = const Duration(seconds: 5);
    LocalPeer? peer;
    ws.listen(
      (raw) {
        final m = LocalProtocol.decode(raw);
        if (m == null) return;
        if (peer == null) {
          if (m['t'] != 'hello' || address == null) return;
          peer = _hello(ws, address, m);
          return;
        }
        peer!.lastSeen = DateTime.now();
        _onMessage(peer!, m);
      },
      onDone: () {
        if (peer != null) _drop(peer!);
      },
      onError: (Object e) {
        if (peer != null) _drop(peer!);
      },
      cancelOnError: true,
    );
  }

  LocalPeer? _hello(WebSocket ws, InternetAddress address, Map<String, dynamic> m) {
    final uid = (m['uid'] as String? ?? '').trim();
    final name = (m['name'] as String? ?? '').trim();
    final udp = m['udp'];
    if (uid.isEmpty || udp is! int || udp <= 0 || udp > 65535 || m['v'] != LocalProtocol.version) {
      ws.add(LocalProtocol.encode({'t': 'error', 'code': 'bad_hello'}));
      ws.close();
      return null;
    }
    // Aynı hesap yeniden bağlandıysa eskisini düşür.
    final old = _peerByUid(uid);
    if (old != null) _drop(old, notify: false);
    final peer = LocalPeer(
      slot: _nextSlot++,
      uid: uid,
      name: name.isEmpty ? uid : (name.length > 60 ? name.substring(0, 60) : name),
      ws: ws,
      address: address,
      udpPort: udp,
    );
    _peers[peer.slot] = peer;
    _send(peer, {
      't': 'welcome',
      'guide': guideName,
      'session': _session,
      'rate': LocalProtocol.sampleRate,
      'frame': LocalProtocol.frameMs,
      'udp': LocalProtocol.audioPort,
    });
    debugPrint('TELSIZ yerel katıldı: ${peer.name} ${address.address}:$udp');
    _broadcastState();
    return peer;
  }

  void _onMessage(LocalPeer p, Map<String, dynamic> m) {
    switch (m['t']) {
      case 'req':
        if (speakerUid == p.uid || _requests.containsKey(p.uid)) return;
        _requests[p.uid] = LocalTalkRequest(p.uid, p.name, DateTime.now());
        _broadcastState();
      case 'cancel':
        if (_requests.remove(p.uid) != null) _broadcastState();
      case 'release':
        if (speakerUid == p.uid) revoke();
      case 'ping':
        _send(p, {'t': 'pong'});
    }
  }

  void _onUdp(RawSocketEvent e) {
    if (e == RawSocketEvent.write) {
      _out?.onWritable();
      return;
    }
    if (e != RawSocketEvent.read) return;
    final udp = _udp;
    final out = _out;
    if (udp == null || out == null) return;
    Datagram? d;
    while ((d = udp.receive()) != null) {
      final b = d!.data;
      if (!LocalProtocol.isPacket(b) || LocalProtocol.kindOf(b) != LocalProtocol.kindGuest) continue;
      final sender = _peerByEndpoint(d.address, d.port);
      // Yetki: yalnız söz verilen misafirin sesi dağıtılır.
      if (sender == null || sender.uid != speakerUid) continue;
      sender.lastSeen = DateTime.now();
      _lastGuestAudio = DateTime.now();
      _setGuestTalking(true);
      final fwd = LocalProtocol.withSlot(b, LocalProtocol.kindGuest, sender.slot);
      for (final p in _peers.values) {
        if (p.slot != sender.slot) out.send(fwd, p.address, p.udpPort);
      }
      onGuestAudio(LocalProtocol.pcmOf(b));
    }
  }

  void _tick() {
    final last = _lastGuestAudio;
    if (_guestTalking && (last == null || DateTime.now().difference(last) > _talkHold)) {
      _setGuestTalking(false);
    }
    final now = DateTime.now();
    for (final p in _peers.values.toList()) {
      if (now.difference(p.lastSeen) > _peerTimeout && p.ws.readyState != WebSocket.open) _drop(p);
    }
  }

  void _setGuestTalking(bool v) {
    if (_guestTalking == v) return;
    _guestTalking = v;
    _broadcastState();
  }

  void _drop(LocalPeer p, {bool notify = true}) {
    if (_peers.remove(p.slot) == null) return;
    _requests.remove(p.uid);
    if (speakerUid == p.uid) {
      speakerUid = speakerName = '';
      _guestTalking = false;
    }
    try {
      p.ws.close();
    } catch (_) {}
    debugPrint('TELSIZ yerel ayrıldı: ${p.name}');
    if (notify) _broadcastState();
  }

  void _broadcastState() {
    for (final p in _peers.values) {
      _send(p, {
        't': 'state',
        'speaker_uid': speakerUid,
        'speaker_name': speakerName,
        'talking': _guestTalking,
        'requested': _requests.containsKey(p.uid),
        'listeners': _peers.length,
      });
    }
    onChanged();
  }

  void _send(LocalPeer p, Map<String, Object?> m) {
    try {
      p.ws.add(LocalProtocol.encode(m));
    } catch (_) {}
  }

  LocalPeer? _peerByUid(String uid) {
    for (final p in _peers.values) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  LocalPeer? _peerByEndpoint(InternetAddress a, int port) {
    for (final p in _peers.values) {
      if (p.udpPort == port && p.address.address == a.address) return p;
    }
    return null;
  }
}
