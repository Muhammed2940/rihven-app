import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../../../common/services/local_notification_service.dart';
import '../../../common/services/location_permission.dart';
import '../../../core/providers/locale_provider.dart';
import '../../auth/models/user_model.dart';
import '../../sos/data/sos_repository.dart';
import '../../sos/mesh/sos_mesh.dart';
import '../../sos/mesh/sos_relay_backend.dart';
import '../../sos/providers/sos_controller.dart';
import '../../sos/sos_strings.dart';
import '../crypto/friend_crypto.dart';
import '../data/friend_backend_factory.dart';
import '../data/friend_backend.dart';
import '../data/friend_vault.dart';
import '../engine/friend_engine.dart';
import '../models/arkadas_models.dart';
import '../protocol/friend_packet.dart';
import '../sync/friend_sync.dart';
import '../transport/ble_transport.dart';
import '../transport/lan_transport.dart';
import '../transport/mesh_transport.dart';
import '../../mesajlar/mesh/mesh_chat.dart';

/// Ekrandaki bağlantı özeti.
enum LinkMode { internet, offlineMesh, none }

/// Arkadaş Konum Takibi'nin uygulama katmanı: motor + sunucu + taşımalar + GPS.
///
/// Otomatik geçiş: Bluetooth ve yerel ağ, paylaşım açıkken her zaman çalışır (internet
/// olsa da: yakındaki arkadaş sunucusuz, hızlı güncellenir). İnternet [FriendBackend.connected]
/// ile izlenir; bağlanınca bekleyen kuyruk gönderilir, son konum yayınlanır ve
/// arkadaşların sunucudaki son konumları alınır. Aynı paket hangi yoldan gelirse gelsin
/// bir kez işlenir; en yeni konum kazanır.
class ArkadasTakibiProvider extends ChangeNotifier with WidgetsBindingObserver implements MeshHub {
  ArkadasTakibiProvider({
    FriendEngine? engine,
    FriendBackend? backend,
    List<MeshTransport>? transports,
    FriendVaultStorage? sosStorage,
  })  : engine = engine ?? FriendEngine(),
        _backendOverride = backend,
        _ble = transports == null ? BleTransport() : null,
        _lan = transports == null && LanTransport.destekli ? LanTransport() : null {
    sos = SosMesh(engine: this.engine, storage: sosStorage);
    sos.onOwnPacket = () {
      for (final t in _transports) {
        t.nudge();
      }
    };
    sos.addListener(notifyListeners);
    _sosSub = sos.events.listen(_onSosEvent);
    // Uygulamadaki tek örnek: SOS düğmesi internetsiz yolu bu katmandan kullanır.
    if (transports == null) SosController.instance.friends = this;
    _transports = transports ?? [_ble!, ?_lan];
    _lan?.hubHasNew = () => this.engine.relay.hasNewFor(LanTransport.broadcastPeer);
    _lan?.onRefresh = () => this.engine.relay.forgetPeer(LanTransport.broadcastPeer);
    for (final t in _transports) {
      t.status.addListener(notifyListeners);
    }
    this.engine.addListener(notifyListeners);
    _eventSub = this.engine.events.listen(_onEvent);
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {} // testlerde bağlama olmayabilir
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Uygulama arka plana geçerken son durum (görülen paketler, son konumlar) kaybolmasın.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      unawaited(engine.flush());
      unawaited(sos.flush());
      unawaited(MeshChat.instance.flush());
    }
  }

  /// Yardım çağrısı katmanı (SOS): aynı motor, aktarma deposu ve taşımalar.
  late final SosMesh sos;
  StreamSubscription<SosMeshEvent>? _sosSub;
  Timer? _sosTicker;

  final FriendEngine engine;
  final FriendBackend? _backendOverride;
  FriendBackend _backend = const NoFriendBackend();
  final BleTransport? _ble;
  final LanTransport? _lan;
  late final List<MeshTransport> _transports;
  StreamSubscription<FriendEvent>? _eventSub;

  BleTransport? get ble => _ble;
  LanTransport? get lan => _lan;
  List<MeshTransport> get transports => _transports;

  @override
  final Uint8List nodeId = FriendCrypto.randomBytes(3);

  bool _initialized = false;
  bool get ready => _initialized && engine.loaded;

  FriendSync? _sync;
  bool get online => _sync?.online ?? false;
  bool get hasAccount => _backend.available;

  bool _running = false;
  bool get running => _running;

  /// Paylaşım kapalıyken de taşımaları açık tutan sahipler (ör. 'sos': etkin yardım çağrısı,
  /// 'listen': yakındaki SOS'ları dinleme). Konum paylaşımı yine [sharingMode]'a bağlıdır.
  final Set<String> _holds = {};
  final Set<String> _urgent = {};
  bool get urgent => _urgent.isNotEmpty;

  Position? _me;
  Position? get myPosition => _me;
  String? lastError;

  StreamSubscription<Position>? _gpsSub;
  Timer? _ticker;

  Position? _lastSentPos;
  DateTime? _lastSentAt;
  bool _moving = true;
  final List<(DateTime, Position)> _recent = [];

  // ---------------------------------------------------------------- yaşam döngüsü

  String? _userKey;

  Future<void> _initChain = Future.value();

  /// main.dart'taki ProxyProvider her oturum değişiminde çağırır. Çağrılar sırayla işlenir.
  void onUser(UserModel? u) {
    final uid = u == null ? '' : FriendBackends.currentUid();
    final name = u?.userName.trim() ?? '';
    final agencyId = u?.agencyId ?? '';
    final staff = u != null && (u.isRehber || u.isAgencyAdmin);
    final key = '$uid|$name|$agencyId|$staff';
    if (key == _userKey) return;
    _userKey = key;
    // İnternetsiz mesajlaşma uygulamanın kullanıcı kimliğini kullanır (sohbet üyeliği).
    _chatUid = u == null || u.isMerchant ? '' : u.id;
    _initChain = _initChain
        .then((_) => init(uid: uid, name: name, agencyId: agencyId, isStaff: staff))
        .catchError((Object e) => debugPrint('ARKADAS init: $e'));
  }

  String _chatUid = '';

  /// İnternetsiz mesajlaşma: aynı motor/ağ; internet yokken ağı 'mesaj' adına açık tutar.
  /// Yalnız uygulamadaki gerçek örnek bağlanır (testlerde taşıma verilir).
  Future<void> _initChat(String name, String agencyId) async {
    if (_ble == null) return;
    final chat = MeshChat.instance;
    chat.attach(
      engine: engine,
      nudge: () {
        for (final t in _transports) {
          t.nudge();
        }
      },
      hold: () => hold('mesaj'),
      release: () => release('mesaj'),
    );
    if (_backend.available) chat.baglanti(_backend.connected);
    await chat.kullanici(uid: _chatUid, ad: name, agencyId: _chatUid.isEmpty ? '' : agencyId);
  }

  bool _isStaff = false;
  String _agencyId = '';
  String _myName = '';

  /// Oturum/ad değişince çağrılır. Farklı bir hesap aynı cihazda açılırsa önceki hesabın
  /// arkadaşlık verisi silinir (başkasının arkadaşlarını devralmasın).
  Future<void> init({required String uid, required String name, String agencyId = '', bool isStaff = false}) async {
    await engine.load();
    await sos.load();
    final owner = engine.prefs['owner'] as String? ?? '';
    if (uid.isNotEmpty && owner.isNotEmpty && owner != uid) {
      await stop();
      await engine.wipe();
      await sos.reset();
    }
    if (uid.isNotEmpty) engine.setPref('owner', uid);
    _backend = _backendOverride ?? FriendBackends.create(uid);
    engine.setIdentityInfo(uid: _backend.available ? _backend.uid : '', name: name);
    if (_running) {
      // Oturum değişti: sunucu dinleyicileri yeni hesapla kurulur.
      await _stopOnline();
      _startOnline();
    }
    final first = !_initialized;
    _initialized = true;
    unawaited(engine.shareSigningKeyOnce());
    await _initSos(name: name, agencyId: agencyId, isStaff: isStaff);
    unawaited(_initChat(name, agencyId).catchError((Object e) => debugPrint('MESH_CHAT init: $e')));
    notifyListeners();
    if (first && engine.sharing.mode != SharingMode.off) {
      // Önceki oturumda açıktıysa izin sormadan (izin varsa) devam et.
      final access = await LocationPermissionHelper.currentAccess();
      if (access.canTrack) await start();
    }
  }

  Future<void> _initSos({required String name, required String agencyId, required bool isStaff}) async {
    _isStaff = isStaff;
    _agencyId = agencyId;
    _myName = name;
    await sos.goOffline();
    sos.backend = _backendOverride != null || !_backend.available ? const NoSosRelayBackend() : SosRelayBackends.create();
    sos.staffRelay = isStaff && agencyId.isNotEmpty
        ? (a, {required cancelled}) => SosRepository.relayFromMesh(a,
            cancelled: cancelled, agencyId: _agencyId, staffUid: sos.backend.uid, staffName: _myName)
        : null;
    // Ağ çağrısı (acente anahtarı) init'i bekletmesin.
    unawaited(sos
        .configure(uid: sos.backend.uid, name: name, agencyId: agencyId, isStaff: isStaff)
        .then((_) => sos.resubscribe())
        .catchError((Object e) => debugPrint('SOS yapılandırma: $e')));
    if (sos.backend.available) sos.goOnline(_backend.connected);
    _sosTicker ??= Timer.periodic(const Duration(seconds: 60), (_) => unawaited(sos.tick()));
    SosController.instance.resumeFromMesh();
    if (isStaff && sosListen) {
      final access = await LocationPermissionHelper.currentAccess();
      if (access.canTrack) await hold('listen');
    } else if (!isStaff && holds('listen')) {
      await release('listen');
    }
  }

  /// Rehber/acente: paylaşım kapalıyken de Bluetooth ve yerel ağ açık kalsın; internetsiz
  /// misafirin SOS'u gelsin ve sunucuya aktarılsın.
  bool get sosListen => engine.prefs['sosListen'] == true;
  bool get isStaff => _isStaff;

  Future<bool> setSosListen(BuildContext context, bool v) async {
    if (v) {
      final access = await LocationPermissionHelper.checkLocationPermission(context);
      if (!access.canTrack) return false;
      engine.setPref('sosListen', true);
      await hold('listen');
    } else {
      engine.setPref('sosListen', false);
      await release('listen');
    }
    notifyListeners();
    return true;
  }

  void _onSosEvent(SosMeshEvent e) {
    switch (e) {
      case SosAlertReceived(:final alert):
        LocalNotificationService.showSos(
          SosStrings.incomingTitle(alert.name),
          '${SosStrings.kind(alert.plain.kind)} · ${SosStrings.viaHops(alert.hops)}',
          key: 'mesh_sos_${alert.id}',
        );
      case SosAlertCancelled(:final alert):
        LocalNotificationService.cancelKey('mesh_sos_${alert.id}');
        LocalNotificationService.show(SosStrings.cancelledNotif, SosStrings.cancelledBody(alert.name),
            key: 'mesh_sos_end_${alert.id}');
      case SosAlertRejected(:final alert):
        LocalNotificationService.cancelKey('mesh_sos_${alert.id}');
      case SosOwnStage():
        break;
    }
  }

  /// Paylaşımı/alışverişi başlatır. Konum izni [context] ile istenir.
  Future<bool> start({BuildContext? context}) async {
    if (_running) return true;
    if (context != null) {
      final access = await LocationPermissionHelper.checkLocationPermission(context);
      if (!access.canTrack) {
        lastError = 'location';
        notifyListeners();
        return false;
      }
    }
    _startCore();
    return true;
  }

  void _startCore() {
    if (_running) return;
    _running = true;
    lastError = null;
    for (final t in _transports) {
      t.setUrgent(urgent);
      unawaited(t.start(this));
    }
    _startGps();
    _startOnline();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
    notifyListeners();
  }

  /// Taşımaları [owner] adına açık tutar (konum izni çağıran tarafından istenmiş olmalı).
  /// [urgent]: SOS gibi acil durumda tarama/yayın sıklaşır.
  Future<void> hold(String owner, {bool urgent = false}) async {
    _holds.add(owner);
    urgent ? _urgent.add(owner) : _urgent.remove(owner);
    for (final t in _transports) {
      t.setUrgent(this.urgent);
    }
    if (!_running) _startCore();
    notifyListeners();
  }

  Future<void> release(String owner) async {
    _holds.remove(owner);
    _urgent.remove(owner);
    for (final t in _transports) {
      t.setUrgent(urgent);
    }
    if (_holds.isEmpty && engine.sharing.mode == SharingMode.off) await stop();
    notifyListeners();
  }

  bool holds(String owner) => _holds.contains(owner);

  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    _ticker?.cancel();
    await _gpsSub?.cancel();
    _gpsSub = null;
    for (final t in _transports) {
      await t.stop();
    }
    await _stopOnline();
    notifyListeners();
  }

  // ---------------------------------------------------------------- paylaşım ayarı

  SharingMode get sharingMode => engine.sharing.effective();

  /// Paylaşımı açar. [duration] verilirse geçici: süre bitince kendiliğinden duraklar.
  Future<bool> setActive(BuildContext context, {Duration? duration}) async {
    final prev = engine.sharing;
    engine.setSharing(SharingSettings(SharingMode.active, duration == null ? null : DateTime.now().add(duration)));
    final ok = await start(context: context);
    if (!ok) {
      engine.setSharing(prev); // izin verilmedi: önceki durum (ör. duraklatılmış) korunur
      return false;
    }
    _lastSentAt = null;
    if (_me != null) await _publishOwn(_me!, force: true);
    return true;
  }

  /// Duraklat: konum gönderilmez (arkadaşlar "durdurdu" görür), ama arkadaşların konumu
  /// alınmaya ve kafileye aktarılmaya devam eder.
  Future<void> pause() async {
    engine.setSharing(const SharingSettings(SharingMode.paused));
    await _sendPausedMarker();
  }

  /// Tamamen kapat: konum gönderimi, alma ve aktarma durur. Sunucudaki son konum,
  /// konum içermeyen "durdurdu" işaretiyle değiştirilir (arkadaşlar kaybettik sanmasın).
  Future<void> turnOff() async {
    // Önce kapat (ağ takılsa da paylaşım kesin kapanır), işaret en iyi çabayla gider.
    engine.setSharing(const SharingSettings(SharingMode.off));
    try {
      await _sendPausedMarker().timeout(const Duration(seconds: 5));
    } catch (_) {}
    if (_holds.isEmpty) {
      await stop();
    } else {
      notifyListeners();
    }
  }

  Future<void> _sendPausedMarker() async {
    final p = await engine.makeOwnFix(const FixPlain(lat: 0, lon: 0, paused: true));
    for (final t in _transports) {
      t.nudge();
    }
    await _sync?.publishOwn(p, force: true);
  }

  // ---------------------------------------------------------------- GPS

  void _startGps() {
    _gpsSub?.cancel();
    final LocationSettings settings;
    if (!kIsWeb && Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 10),
        // Ekran kapalıyken de konum + Bluetooth sürsün diye kalıcı bildirimli ön plan servisi
        // (geolocator'ın kendi "location" türü servisi; telsiz servisine dokunmaz).
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: l10n.arkadasNotifTitle,
          notificationText: l10n.arkadasNotifText,
          notificationChannelName: l10n.arkadasTitle,
          setOngoing: true,
          enableWakeLock: false,
        ),
      );
    } else if (!kIsWeb && Platform.isIOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        activityType: ActivityType.fitness,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
        pauseLocationUpdatesAutomatically: false,
      );
    } else {
      settings = const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5);
    }
    _gpsSub = Geolocator.getPositionStream(locationSettings: settings).listen(
      _onPosition,
      onError: (Object e) {
        debugPrint('ARKADAS GPS: $e');
        lastError = 'gps';
        notifyListeners();
      },
    );
  }

  void _onPosition(Position p) {
    _me = p;
    final now = DateTime.now();
    _recent.add((now, p));
    _recent.removeWhere((e) => now.difference(e.$1) > const Duration(seconds: 60));
    final first = _recent.first.$2;
    final moved = Geolocator.distanceBetween(first.latitude, first.longitude, p.latitude, p.longitude);
    final moving = p.speed > 0.6 || moved > 15;
    if (moving != _moving) {
      _moving = moving;
      for (final t in _transports) {
        t.setMoving(moving);
      }
    }
    unawaited(_publishOwn(p));
    _checkDistances();
    notifyListeners();
  }

  /// Kendi konumumuz: yer değiştirdiyse ya da aralık dolduysa yeni paket.
  Future<void> _publishOwn(Position p, {bool force = false}) async {
    if (!_running || sharingMode != SharingMode.active) return;
    if (p.accuracy > 150) return; // çok kaba ölçüm gönderilmez
    final now = DateTime.now();
    final last = _lastSentPos;
    final heartbeat = _moving ? const Duration(seconds: 60) : const Duration(minutes: 3);
    final movedEnough =
        last == null || Geolocator.distanceBetween(last.latitude, last.longitude, p.latitude, p.longitude) >= 8;
    final due = _lastSentAt == null || now.difference(_lastSentAt!) >= heartbeat;
    if (!force && !movedEnough && !due) return;
    if (!force && _lastSentAt != null && now.difference(_lastSentAt!) < const Duration(seconds: 5)) return;
    _lastSentPos = p;
    _lastSentAt = now;
    final pkt = await engine.makeOwnFix(FixPlain(
      lat: p.latitude,
      lon: p.longitude,
      accuracy: p.accuracy.round(),
      moving: _moving,
    ));
    for (final t in _transports) {
      t.nudge();
    }
    await _sync?.publishOwn(pkt, force: force);
  }

  // ---------------------------------------------------------------- çevrimiçi

  void _startOnline() {
    if (!_backend.available) return;
    _sync = FriendSync(engine, _backend, onChanged: notifyListeners)..start();
  }

  Future<void> _stopOnline() async {
    await _sync?.stop();
    _sync = null;
  }

  void _syncFixWatchers() => _sync?.syncFixWatchers();

  void _kickSync() {
    if (online) unawaited(_sync!.syncNow());
  }

  // ---------------------------------------------------------------- MeshHub

  @override
  List<Uint8List> packetsFor(String peer, int maxBytes) {
    final out = engine.relay.selectFor(peer, maxBytes: maxBytes);
    final own = sos.own;
    if (own != null && !own.stages.containsKey(SosStage.nearby)) {
      // Bluetooth'ta eş gerçek bir bağlantıdır; yerel ağ yayınında ancak eş görülmüşse.
      final real = peer != LanTransport.broadcastPeer || (_lan?.status.value.peers ?? 0) > 0;
      if (real && out.any((p) => FriendPacket.isSosType(p[3]) && own.packetIds.contains(FriendPacket.idOf(p)))) {
        sos.markNearby();
      }
    }
    return out;
  }

  // Gelen paketler sırayla işlenir; eş başına dakikalık kota ve toplam kuyruk sınırı var
  // (bir eşin paket yağmuru şifre çözme işini tıkamasın). SOS paketleri kotadan muaftır.
  final List<(String, Uint8List, FixSource)> _inQueue = [];
  final Map<String, (int, int)> _peerQuota = {};
  bool _draining = false;
  static const _perPeerPerMinute = 120;
  static const _maxInQueue = 600;

  @override
  void onPackets(String peer, List<Uint8List> packets, FixSource source) {
    final minute = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    var q = _peerQuota[peer];
    if (q == null || q.$1 != minute) q = (minute, 0);
    var used = q.$2;
    for (final p in packets) {
      final sos = p.length > 3 && FriendPacket.isSosType(p[3]);
      if (!sos && used >= _perPeerPerMinute) continue;
      if (!sos) used++;
      if (_inQueue.length >= _maxInQueue) {
        if (!sos) continue;
        // Acil paket için yer aç: en eski acil olmayanı at.
        final i = _inQueue.indexWhere((e) => !FriendPacket.isSosType(e.$2[3]));
        if (i < 0) continue;
        _inQueue.removeAt(i);
      }
      sos ? _inQueue.insert(0, (peer, p, source)) : _inQueue.add((peer, p, source));
    }
    _peerQuota[peer] = (minute, used);
    if (_peerQuota.length > 256) _peerQuota.removeWhere((_, v) => v.$1 != minute);
    unawaited(_drain());
  }

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    try {
      while (_inQueue.isNotEmpty) {
        final (peer, p, source) = _inQueue.removeAt(0);
        try {
          await engine.ingest(p, source, peer: peer);
        } catch (e) {
          debugPrint('ARKADAS paket: $e');
        }
      }
    } finally {
      _draining = false;
    }
  }

  // ---------------------------------------------------------------- kullanıcı işlemleri

  /// QR (veya kod) daveti. Oturum varsa sunucuya da yazılır (çevrimiçi tek kullanım).
  Future<FriendQr> createInvite() async {
    final inv = engine.createInvite();
    if (online) {
      try {
        await _backend.publishInvite(inv, name: engine.myName, pubB64: engine.myId).timeout(FriendSync.callTimeout);
      } catch (e) {
        debugPrint('ARKADAS davet yayını: $e');
      }
    }
    return engine.qrFor(inv);
  }

  /// Elle yazılan 8 karakterlik kod (yalnız internet varken).
  Future<FriendInvite?> createCodeInvite() async {
    if (!online) return null;
    final inv = engine.createInvite(withCode: true);
    try {
      await _backend.publishInvite(inv, name: engine.myName, pubB64: engine.myId).timeout(FriendSync.callTimeout);
      return inv;
    } catch (e) {
      debugPrint('ARKADAS kod yayını: $e');
      engine.cancelInvite(inv.id);
      return null;
    }
  }

  /// Süresi dolan davetin yalnız sunucu kaydını siler.
  Future<void> retireInvite(String inviteId) async {
    final inv = engine.invites[inviteId];
    if (inv == null || !online) return;
    try {
      await _backend.deleteInvite(inv).timeout(FriendSync.callTimeout);
    } catch (_) {}
  }

  /// Sunucu kuyruğu boşalana kadar (en çok [timeout]) bekler. false: internet yok ya da bitmedi.
  Future<bool> drainOutbox(Duration timeout) async {
    if (engine.outbox.isEmpty) return true;
    if (!online) return false;
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await _sync?.syncNow();
      if (engine.outbox.isEmpty) return true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return engine.outbox.isEmpty;
  }

  Future<void> cancelInvite(FriendInvite inv) async {
    engine.cancelInvite(inv.id);
    if (online) {
      try {
        await _backend.deleteInvite(inv).timeout(FriendSync.callTimeout);
      } catch (_) {}
    }
  }

  /// QR metni ya da kod. Sonuç: null (başarılı) ya da hata kodu.
  Future<String?> addFromQrOrCode(String raw) async {
    final text = raw.trim();
    FriendQr? qr = FriendQr.tryParse(text);
    if (qr == null) {
      final code = text.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
      if (!RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(code)) return 'invalid';
      if (!online) return 'needOnline';
      try {
        qr = await _backend.lookupCode(code).timeout(FriendSync.callTimeout);
      } catch (_) {
        qr = null;
      }
      if (qr == null) return 'codeNotFound';
    }
    final err = await engine.startRequest(qr);
    if (err != null) return err;
    if (!_running) await start();
    _kickSync();
    return null;
  }

  /// false: istek henüz doğrulanmadı (çevrimiçi istekte anahtar zarfı bekleniyor).
  Future<bool> accept(String requestId) async {
    final ok = await engine.acceptRequest(requestId);
    _syncFixWatchers();
    _kickSync();
    return ok;
  }

  Future<void> reject(String requestId) async {
    await engine.rejectRequest(requestId);
    _kickSync();
  }

  Future<void> removeFriend(String id) async {
    final uid = engine.friends[id]?.uid;
    await engine.removeFriend(id);
    if (uid != null) _syncFixWatchers();
    _kickSync();
  }

  Future<void> setMeeting(MeetingPoint? p, Iterable<String> friendIds) async {
    await engine.setMeeting(p, friendIds);
    _kickSync();
  }

  // ---------------------------------------------------------------- uyarılar

  int get distanceAlertMeters => (engine.prefs['alertDistance'] as num?)?.toInt() ?? 500;
  set distanceAlertMeters(int v) => engine.setPref('alertDistance', v);
  bool get lostAlerts => engine.prefs['lostAlerts'] != false;
  set lostAlerts(bool v) => engine.setPref('lostAlerts', v);

  final Set<String> _farAlerted = {};
  final Set<String> _lostAlerted = {};

  /// Yalnız elimizde güncel veri varken: iki taraf da canlıysa mesafe ölçülür.
  void _checkDistances() {
    final me = _me;
    final limit = distanceAlertMeters;
    if (me == null || limit <= 0) return;
    for (final f in engine.friends.values) {
      final fx = f.lastFix;
      if (!f.alertsEnabled || fx == null || fx.freshness() != Freshness.live) continue;
      final d = Geolocator.distanceBetween(me.latitude, me.longitude, fx.lat, fx.lon);
      if (d > limit && _farAlerted.add(f.id)) {
        LocalNotificationService.show(l10n.arkadasAlertFarTitle(f.name), l10n.arkadasAlertFarBody(f.name, d.round()),
            key: 'arkadas_far_${f.id}');
      } else if (d < limit * 0.8) {
        _farAlerted.remove(f.id);
      }
    }
  }

  void _tick() {
    // Geçici paylaşım bitti mi?
    final s = engine.sharing;
    if (s.mode == SharingMode.active && s.effective() == SharingMode.paused) {
      engine.setSharing(const SharingSettings(SharingMode.paused));
      unawaited(_sendPausedMarker());
      LocalNotificationService.show(l10n.arkadasTitle, l10n.arkadasTempEnded, key: 'arkadas_temp');
    }
    if (lostAlerts) {
      for (final f in engine.friends.values) {
        final fx = f.lastFix;
        if (!f.alertsEnabled || fx == null || fx.paused) continue;
        final age = DateTime.now().difference(fx.fixTime);
        if (age > const Duration(minutes: 10) && age < const Duration(hours: 2)) {
          if (_lostAlerted.add(f.id)) {
            LocalNotificationService.show(l10n.arkadasAlertLostTitle(f.name), l10n.arkadasAlertLostBody(f.name),
                key: 'arkadas_lost_${f.id}');
          }
        }
      }
    }
    if (_me != null) unawaited(_publishOwn(_me!));
    notifyListeners(); // tazelik etiketleri güncellensin
  }

  void _onEvent(FriendEvent e) {
    switch (e) {
      case FixUpdated(:final friendId):
        _lostAlerted.remove(friendId);
        _checkDistances();
      case RequestReceived(:final request):
        LocalNotificationService.show(l10n.arkadasReqNotifTitle, l10n.arkadasReqNotifBody(request.name),
            key: 'arkadas_req_${request.id}');
      case RequestAccepted(:final friendId):
        final f = engine.friends[friendId];
        if (f != null) {
          LocalNotificationService.show(l10n.arkadasTitle, l10n.arkadasAcceptedNotif(f.name), key: 'arkadas_ok_$friendId');
        }
        _syncFixWatchers();
        // Yeni arkadaşa son konumumuz hemen gitsin.
        if (_me != null) unawaited(_publishOwn(_me!, force: true));
      case FriendRemoved(:final friendId):
        _farAlerted.remove(friendId);
        _lostAlerted.remove(friendId);
        _syncFixWatchers();
        _kickSync();
      case MeetingReceived(:final friendId, :final point):
        final f = engine.friends[friendId];
        if (f != null && point != null) {
          LocalNotificationService.show(l10n.arkadasMeetingNotifTitle(f.name), point.label, key: 'arkadas_meet_$friendId');
        }
    }
    // Sunucuya gidecek yeni iş oluşmuş olabilir.
    if (engine.outbox.isNotEmpty) _kickSync();
  }

  // ---------------------------------------------------------------- ekran yardımcıları

  LinkMode get linkMode {
    if (!_running) return LinkMode.none;
    if (online) return LinkMode.internet;
    if (_transports.any((t) => t.status.value.working)) return LinkMode.offlineMesh;
    return LinkMode.none;
  }

  double? distanceTo(FriendFix fx) {
    final me = _me;
    if (me == null) return null;
    return Geolocator.distanceBetween(me.latitude, me.longitude, fx.lat, fx.lon);
  }

  double? bearingTo(double lat, double lon) {
    final me = _me;
    if (me == null) return null;
    return Geolocator.bearingBetween(me.latitude, me.longitude, lat, lon);
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _sosSub?.cancel();
    _sosTicker?.cancel();
    sos.removeListener(notifyListeners);
    sos.dispose();
    if (SosController.instance.friends == this) SosController.instance.friends = null;
    _ticker?.cancel();
    _gpsSub?.cancel();
    for (final t in _transports) {
      t.status.removeListener(notifyListeners);
      t.stop();
    }
    _stopOnline();
    engine.removeListener(notifyListeners);
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    engine.dispose();
    super.dispose();
  }
}
