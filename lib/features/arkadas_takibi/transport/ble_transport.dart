import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:bluetooth_low_energy/bluetooth_low_energy.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/arkadas_models.dart';
import '../protocol/friend_packet.dart';
import 'mesh_transport.dart';

/// Bluetooth LE taşıması (Android + iOS, `bluetooth_low_energy`).
///
/// Her telefon aynı anda:
///  - Çevre birimi (peripheral): sabit servis UUID'sini yayınlar, GATT sunucusunda tek bir
///    "demet" özelliği vardır. Okunursa kendi demetini verir, yazılırsa eşin demetini alır.
///  - Merkez (central): servisi tarar; bulduğu telefona bağlanır, demetini parça parça
///    yazar, karşının demetini okur ve bağlantıyı keser.
///
/// İki telefon birbirini aynı anda bulursa çift değişim olmasın diye küçük düğüm
/// kimliği olan bağlanır (diğerinin kimliği bilinmiyorsa ya da uzun süredir
/// değişim yoksa her iki taraf da bağlanabilir).
///
/// Platform kısıtları:
///  - iOS reklamda yalnız ad ve servis UUID'si taşır; düğüm kimliği adda ("R" + 6 hex).
///    Uygulama arka plandayken iOS reklamı "taşma alanına" alır: onu yalnız ön plandaki
///    iPhone'lar bulur, Android bulamayabilir. iOS arka planda tarama da yavaşlar.
///  - Android'de reklam adı telefonun Bluetooth adını değiştirdiği için KULLANILMAZ;
///    düğüm kimliği üretici verisinde (0xFFFF) taşınır.
///  - Bazı Android telefonlar BLE reklamını desteklemez: o zaman yalnız tarama yapılır
///    ([TransportState.limited]); bu telefon başkalarını bulur ama başkaları onu bulamaz.
class BleTransport implements MeshTransport {
  static final serviceUuid = UUID.fromString('7a2b5e10-4c3d-4f8a-9b1e-52a1f0c0de01');
  static final bundleUuid = UUID.fromString('7a2b5e10-4c3d-4f8a-9b1e-52a1f0c0de02');
  static const _manufacturerId = 0xFFFF;

  @override
  FixSource get source => FixSource.bluetooth;

  final _status = ValueNotifier(const TransportStatus(TransportState.off));
  @override
  ValueListenable<TransportStatus> get status => _status;

  MeshHub? _hub;
  CentralManager? _cm;
  PeripheralManager? _pm;
  final _subs = <StreamSubscription<Object?>>[];
  bool _running = false;
  bool _advertising = false;
  bool _moving = true;
  bool _urgent = false;
  Timer? _dutyTimer;
  bool _scanning = false;

  /// Görev döngüsü şu an tarama aşamasında mı (değişim bitince tarama buna göre sürer).
  bool _dutyScan = false;

  /// Eş anahtarı (düğüm hex ya da cihaz UUID) → son değişim.
  final Map<String, DateTime> _lastExchange = {};
  final Set<String> _queued = {};
  final List<(Peripheral, String, String?)> _queue = [];
  bool _busy = false;

  /// Bağlanan merkezlerin parça tamponları ve okuma anlık görüntüleri.
  final Map<String, List<Uint8List?>> _rx = {};
  final Map<String, DateTime> _rxAt = {};
  final Map<String, Uint8List> _readSnapshot = {};

  // Bellek sınırları: eş anahtarları havadan gelir, saldırgan sınırsız üretebilir.
  static const _maxPeers = 128;
  static const _maxQueue = 8;
  static const _maxRx = 8;
  static const _rxTimeout = Duration(seconds: 30);

  static bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Duration get _minInterval => _urgent
      ? const Duration(seconds: 10)
      : (_moving ? const Duration(seconds: 20) : const Duration(seconds: 60));

  @override
  Future<void> start(MeshHub hub) async {
    _hub = hub;
    if (_running) return;
    if (!_supported) {
      _status.value = const TransportStatus(TransportState.unsupported);
      return;
    }
    if (!await _permissions()) {
      _status.value = const TransportStatus(TransportState.permissionDenied);
      return;
    }
    _running = true;
    try {
      _cm = CentralManager();
      _pm = PeripheralManager();
    } catch (e) {
      debugPrint('ARKADAS BLE başlatılamadı: $e');
      _running = false;
      _status.value = const TransportStatus(TransportState.unsupported);
      return;
    }
    _subs.add(_cm!.stateChanged.listen((e) => _onState(e.state)));
    _subs.add(_cm!.discovered.listen(_onDiscovered));
    _subs.add(_pm!.characteristicReadRequested.listen(_onRead));
    _subs.add(_pm!.characteristicWriteRequested.listen(_onWrite));
    _subs.add(_pm!.connectionStateChanged.listen((e) {
      if (e.state == ConnectionState.disconnected) {
        final k = e.central.uuid.toString();
        _rx.remove(k);
        _rxAt.remove(k);
        _readSnapshot.remove(k);
        _peerNodeOf.remove(k);
      }
    }));
    await _onState(_cm!.state);
  }

  Future<bool> _permissions() async {
    if (!Platform.isAndroid) return true; // iOS: ilk kullanımda sistem sorar (Info.plist metni)
    final res = await [Permission.bluetoothScan, Permission.bluetoothConnect, Permission.bluetoothAdvertise].request();
    // Android 11 ve altında bu izinler yoktur (granted döner); tarama için konum izni yeter.
    return res.values.every((s) => s.isGranted || s.isLimited);
  }

  Future<void> _onState(BluetoothLowEnergyState s) async {
    if (!_running) return;
    switch (s) {
      case BluetoothLowEnergyState.poweredOn:
        await _bringUp();
      case BluetoothLowEnergyState.unauthorized:
        await _bringDown();
        _status.value = const TransportStatus(TransportState.permissionDenied);
      case BluetoothLowEnergyState.unsupported:
        await _bringDown();
        _status.value = const TransportStatus(TransportState.unsupported);
      case BluetoothLowEnergyState.poweredOff:
        await _bringDown();
        _status.value = const TransportStatus(TransportState.radioOff);
      default:
        break; // unknown: iOS'ta izin penceresi açıkken; poweredOn bekleniyor
    }
  }

  Future<void> _bringUp() async {
    final pm = _pm!;
    _advertising = false;
    try {
      await pm.removeAllServices();
      await pm.addService(GATTService(
        uuid: serviceUuid,
        isPrimary: true,
        includedServices: const [],
        characteristics: [
          GATTCharacteristic.mutable(
            uuid: bundleUuid,
            properties: const [GATTCharacteristicProperty.read, GATTCharacteristicProperty.write],
            permissions: const [GATTCharacteristicPermission.read, GATTCharacteristicPermission.write],
            descriptors: const [],
          ),
        ],
      ));
      final node = _hub!.nodeId;
      await pm.startAdvertising(Platform.isIOS
          ? Advertisement(name: 'R${hexOf(node)}', serviceUUIDs: [serviceUuid])
          : Advertisement(
              serviceUUIDs: [serviceUuid],
              manufacturerSpecificData: [ManufacturerSpecificData(id: _manufacturerId, data: node)],
            ));
      _advertising = true;
    } catch (e) {
      debugPrint('ARKADAS BLE reklam yok (yalnız tarama): $e');
    }
    _publishStatus();
    _scheduleDuty(immediate: true);
  }

  Future<void> _bringDown() async {
    _dutyTimer?.cancel();
    _dutyTimer = null;
    await _stopScan();
    if (_advertising) {
      try {
        await _pm?.stopAdvertising();
      } catch (_) {}
      _advertising = false;
    }
  }

  void _publishStatus() {
    final now = DateTime.now();
    final recent = _lastExchange.values.where((t) => now.difference(t) < const Duration(minutes: 2));
    final last = _lastExchange.values.fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    _status.value = TransportStatus(
      _advertising ? TransportState.running : TransportState.limited,
      peers: recent.length,
      lastExchange: last,
    );
  }

  // ---- tarama (pil için aralıklı) ----

  void _scheduleDuty({bool immediate = false}) {
    _dutyTimer?.cancel();
    if (!_running) return;
    // Acil durumda (SOS) tarama sıklaşır; hareketsizken pil için seyrekleşir.
    final scanFor = _urgent || _moving ? const Duration(seconds: 10) : const Duration(seconds: 6);
    final pauseFor = _urgent
        ? const Duration(seconds: 5)
        : (_moving ? const Duration(seconds: 10) : const Duration(seconds: 54));
    Future<void> cycle() async {
      if (!_running) return;
      _dutyScan = true;
      if (!_busy) await _startScan();
      _dutyTimer = Timer(scanFor, () async {
        _dutyScan = false;
        await _stopScan();
        _publishStatus();
        if (_running) _dutyTimer = Timer(pauseFor, cycle);
      });
    }

    if (immediate) {
      cycle();
    } else {
      _dutyTimer = Timer(pauseFor, cycle);
    }
  }

  Future<void> _startScan() async {
    if (_scanning || _cm == null) return;
    try {
      await _cm!.startDiscovery(serviceUUIDs: [serviceUuid]);
      _scanning = true;
    } catch (e) {
      debugPrint('ARKADAS BLE tarama: $e');
    }
  }

  Future<void> _stopScan() async {
    if (!_scanning) return;
    _scanning = false;
    try {
      await _cm?.stopDiscovery();
    } catch (_) {}
  }

  String? _nodeOf(Advertisement a) {
    for (final m in a.manufacturerSpecificData) {
      if (m.id == _manufacturerId && m.data.length == 3) return hexOf(m.data);
    }
    final n = a.name;
    if (n != null && n.length == 7 && n.startsWith('R')) return n.substring(1).toLowerCase();
    return null;
  }

  void _onDiscovered(DiscoveredEventArgs e) {
    final a = e.advertisement;
    // iOS arka plandaki iPhone servis UUID'sini taşma alanında yayar; filtre zaten servise göre.
    final node = _nodeOf(a);
    final key = node ?? e.peripheral.uuid.toString();
    final mine = hexOf(_hub!.nodeId);
    if (node == mine) return;
    final last = _lastExchange[key];
    final now = DateTime.now();
    if (last != null && now.difference(last) < _minInterval) return;
    // Çift değişimi önle: iki taraf da birbirini görüyorsa küçük kimlikli bağlanır.
    if (node != null && mine.compareTo(node) > 0 && (last == null || now.difference(last) < _minInterval * 3)) {
      // Karşı taraf bağlanacak; o bağlanmazsa (iOS arka plan vb.) 3 aralık sonra biz bağlanırız.
      _lastExchange.putIfAbsent(key, () => now.subtract(_minInterval));
      return;
    }
    if (_queued.contains(key) || _queue.length >= _maxQueue) return;
    _queued.add(key);
    _queue.add((e.peripheral, key, node));
    _pump();
  }

  Future<void> _pump() async {
    if (_busy) return;
    _busy = true;
    // Tarama, kuyruk boyunca bir kez durur ve sonunda bir kez başlar (Android, 30 sn'de
    // 5'ten fazla tarama başlatmayı kısıtlar).
    await _stopScan();
    while (_queue.isNotEmpty && _running) {
      final (p, key, _) = _queue.removeAt(0);
      try {
        await _exchange(p, key).timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('ARKADAS BLE değişim ($key): $e');
        try {
          await _cm?.disconnect(p);
        } catch (_) {}
      } finally {
        _queued.remove(key);
        _touch(key);
      }
    }
    _busy = false;
    if (_running && _dutyScan) await _startScan();
    _publishStatus();
  }

  void _touch(String key) {
    _lastExchange.remove(key);
    _lastExchange[key] = DateTime.now();
    final cutoff = DateTime.now().subtract(const Duration(minutes: 10));
    _lastExchange.removeWhere((_, t) => t.isBefore(cutoff));
    while (_lastExchange.length > _maxPeers) {
      _lastExchange.remove(_lastExchange.keys.first);
    }
  }

  Future<void> _exchange(Peripheral p, String key) async {
    final cm = _cm!;
    final hub = _hub!;
    try {
      await cm.connect(p);
      if (Platform.isAndroid) {
        try {
          await cm.requestMTU(p, mtu: 517);
        } catch (_) {}
      }
      final services = await cm.discoverGATT(p);
      GATTCharacteristic? ch;
      for (final s in services) {
        if (s.uuid == serviceUuid) {
          for (final c in s.characteristics) {
            if (c.uuid == bundleUuid) ch = c;
          }
        }
      }
      if (ch == null) throw StateError('servis yok');

      // 1) Bizim demetimiz (parça başlığı: sıra, toplam).
      final out = FriendBundle.encode(hub.nodeId, hub.packetsFor(key, FriendBundle.bleMaxBytes),
          maxBytes: FriendBundle.bleMaxBytes);
      var maxW = 20;
      try {
        maxW = await cm.getMaximumWriteLength(p, type: GATTCharacteristicWriteType.withResponse);
      } catch (_) {}
      final chunk = (maxW.clamp(20, 512)) - 2;
      final total = (out.length + chunk - 1) ~/ chunk;
      for (var i = 0; i < total; i++) {
        final part = out.sublist(i * chunk, ((i + 1) * chunk).clamp(0, out.length));
        await cm.writeCharacteristic(p, ch,
            value: Uint8List.fromList([i, total, ...part]), type: GATTCharacteristicWriteType.withResponse);
      }

      // 2) Karşının demeti (uzun okuma: işletim sistemi parçaları kendisi birleştirir).
      final inBytes = await cm.readCharacteristic(p, ch);
      final b = FriendBundle.decode(inBytes);
      if (b != null) hub.onPackets(hexOf(b.nodeId), b.packets, FixSource.bluetooth);
    } finally {
      try {
        await cm.disconnect(p);
      } catch (_) {}
    }
  }

  // ---- GATT sunucusu ----

  Future<void> _onRead(GATTCharacteristicReadRequestedEventArgs e) async {
    final pm = _pm!;
    if (e.characteristic.uuid != bundleUuid) {
      await pm.respondReadRequestWithError(e.request, error: GATTError.attributeNotFound);
      return;
    }
    final k = e.central.uuid.toString();
    final offset = e.request.offset;
    var snap = _readSnapshot[k];
    if (offset == 0 || snap == null) {
      // Eş bize önce kendi demetini yazdıysa onun düğüm kimliğiyle seçilir (aynı pakete tekrar yok).
      final peer = _peerNodeOf[k] ?? k;
      snap = FriendBundle.encode(_hub!.nodeId, _hub!.packetsFor(peer, FriendBundle.bleMaxBytes),
          maxBytes: FriendBundle.bleMaxBytes);
      _readSnapshot[k] = snap;
    }
    if (offset > snap.length) {
      await pm.respondReadRequestWithError(e.request, error: GATTError.invalidOffset);
      return;
    }
    await pm.respondReadRequestWithValue(e.request, value: Uint8List.sublistView(snap, offset));
  }

  final Map<String, String> _peerNodeOf = {};

  Future<void> _onWrite(GATTCharacteristicWriteRequestedEventArgs e) async {
    final pm = _pm!;
    final v = e.request.value;
    if (e.characteristic.uuid != bundleUuid || v.length < 3 || e.request.offset != 0) {
      await pm.respondWriteRequestWithError(e.request, error: GATTError.requestNotSupported);
      return;
    }
    await pm.respondWriteRequest(e.request);
    final k = e.central.uuid.toString();
    final idx = v[0], total = v[1];
    if (total == 0 || idx >= total || total > 40) return;
    // Yarım kalan tamponlar zamanla düşer; aynı anda en çok birkaç merkez.
    final now = DateTime.now();
    for (final key in _rxAt.keys.where((key) => now.difference(_rxAt[key]!) > _rxTimeout).toList()) {
      _rx.remove(key);
      _rxAt.remove(key);
    }
    var parts = _rx[k];
    if (parts == null || parts.length != total || idx == 0) {
      if (!_rx.containsKey(k) && _rx.length >= _maxRx) return;
      parts = _rx[k] = List<Uint8List?>.filled(total, null);
      _rxAt[k] = now;
    }
    parts[idx] = Uint8List.sublistView(v, 2);
    if (parts.any((x) => x == null)) return;
    _rx.remove(k);
    _rxAt.remove(k);
    final all = BytesBuilder(copy: false);
    for (final x in parts) {
      all.add(x!);
    }
    final b = FriendBundle.decode(all.toBytes());
    if (b == null) return;
    final node = hexOf(b.nodeId);
    _peerNodeOf[k] = node;
    while (_peerNodeOf.length > _maxPeers) {
      _peerNodeOf.remove(_peerNodeOf.keys.first);
    }
    _touch(node);
    _hub?.onPackets(node, b.packets, FixSource.bluetooth);
    _publishStatus();
  }

  @override
  void setMoving(bool moving) {
    if (_moving == moving) return;
    _moving = moving;
    if (_running && _cm?.state == BluetoothLowEnergyState.poweredOn) _scheduleDuty();
  }

  @override
  void setUrgent(bool urgent) {
    if (_urgent == urgent) return;
    _urgent = urgent;
    if (_running && _cm?.state == BluetoothLowEnergyState.poweredOn) _scheduleDuty(immediate: urgent);
  }

  @override
  void nudge() {
    // Yeni konum: eşlerle bir sonraki değişime kalan süre yarıya iner.
    _lastExchange.updateAll((_, t) => t.subtract(_minInterval ~/ 2));
  }

  @override
  Future<void> stop() async {
    _running = false;
    await _bringDown();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    try {
      await _pm?.removeAllServices();
    } catch (_) {}
    _queue.clear();
    _queued.clear();
    _rx.clear();
    _rxAt.clear();
    _readSnapshot.clear();
    _peerNodeOf.clear();
    _lastExchange.clear();
    _status.value = const TransportStatus(TransportState.off);
  }
}
