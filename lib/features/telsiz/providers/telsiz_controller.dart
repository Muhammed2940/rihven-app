import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:permission_handler/permission_handler.dart';

import '../../../common/services/telsiz_foreground_service.dart';
import '../../../common/services/telsiz_status_service.dart';
import '../../../common/services/telsiz_token_provider.dart';
import '../../../core/backend/api_client.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../auth/models/user_model.dart';
import '../models/telsiz_broadcast.dart';
import '../telsiz_config.dart';

enum TelsizMode { none, guide, listener }

enum TelsizPhase {
  idle,
  connecting,
  live,
  reconnecting,

  /// Misafir: dinlediği yayın bitti.
  ended,
  error,
}

/// Telsiz oturumu (canlı ses). Ekran kapansa da yaşaması için
/// uygulama genelinde tek örnek; ekran [ListenableBuilder] ile dinler.
///
/// - Rehber: mikrofonu yayınlar, Firestore `telsiz` belgesini canlı tutar,
///   söz isteyen misafirlerden birine söz verir (`speaker_uid`).
/// - Misafir: dinler; "Söz İste" der, rehber izin verince mikrofonu KENDİLİĞİNDEN açılır ve
///   söz bitene kadar (rehber "Sözü Al" / misafir "Sözü Bırak") açık kalır. Konuşurken gelen
///   ses kısılır (yankı olmasın).
class TelsizController extends ChangeNotifier {
  TelsizController._();
  static final TelsizController instance = TelsizController._();

  static const Duration _heartbeatEvery = Duration(seconds: 60);

  /// Odadaki rehber: kimliği yayın belgesindeki `guide_id`. Eski belgede yoksa
  /// ses yayınlayan ilk katılımcı sayılır.
  bool _isGuide(lk.RemoteParticipant p) {
    final g = _guideIdentity;
    if (g != null && g.isNotEmpty) return p.identity == g;
    return p.audioTrackPublications.isNotEmpty;
  }

  /// Mikrofonu açık (sessize alınmamış ses track'i olan) katılımcı.
  static bool _isSpeaking(lk.RemoteParticipant p) => p.audioTrackPublications.any((t) => !t.muted);

  TelsizMode mode = TelsizMode.none;
  TelsizPhase phase = TelsizPhase.idle;
  String? errorMessage;

  /// Oturumu açan kullanıcı (çıkış/başka hesap girişinde oturum kapatılır).
  String? ownerUid;
  String? agencyId;
  String? tripId;
  String? guideName;
  DateTime? startedAt;

  bool micEnabled = true;
  int listenerCount = 0;
  bool guidePresent = false;

  /// Rehberin söz verdiği misafir (boş: kimse).
  String speakerUid = '';
  String speakerName = '';

  /// Şu an mikrofonu açık olan misafirlerin adları (rehber hariç).
  List<String> guestTalkers = const [];

  /// Misafir: söz isteği bekliyor mu, şu an konuşuyor mu.
  bool talkRequested = false;
  bool talking = false;

  /// Ses seviyesi (0..1) ve geçen süre. Sık değiştikleri için ayrı notifier:
  /// yalnız gösterge/süre yeniden çizilir; ekranın tamamı ve controller'ı
  /// dinleyen servisler (Kur'an, sesli rehber) saniyede 4 kez uyanmaz.
  final ValueNotifier<double> levelNotifier = ValueNotifier(0);
  final ValueNotifier<Duration> elapsedNotifier = ValueNotifier(Duration.zero);
  double get level => levelNotifier.value;

  /// Misafir dinleme sesi (WebRTC kazancı, 1.0 = normal).
  double volume = 1.0;

  lk.Room? _room;
  lk.EventsListener<lk.RoomEvent>? _events;
  Timer? _heartbeat;
  Timer? _ticker;
  Timer? _reconnectTimer;
  StreamSubscription<TelsizBroadcast?>? _docSub;
  StreamSubscription<bool>? _requestSub;
  String? _guideIdentity;
  bool _wantConnected = false;
  bool _busy = false;
  int _retries = 0;
  String? _identity;
  String? _displayName;
  String? _roomName;
  static bool _lkInitialized = false;

  bool get isActive =>
      mode != TelsizMode.none && const [TelsizPhase.connecting, TelsizPhase.live, TelsizPhase.reconnecting].contains(phase);
  bool get isBusy => _busy;
  bool get isGuideLive => mode == TelsizMode.guide && isActive;
  String? get broadcastId => (agencyId != null && tripId != null) ? TelsizBroadcast.docId(agencyId!, tripId!) : null;
  Duration get elapsed => startedAt == null ? Duration.zero : DateTime.now().difference(startedAt!);

  /// Misafir: rehber bu kullanıcıya söz verdi mi.
  bool get canTalk => mode == TelsizMode.listener && speakerUid.isNotEmpty && speakerUid == _identity;

  // ---------------------------------------------------------------- Rehber

  /// Yayını başlatır. Hata olursa [errorMessage] dolar ve false döner.
  Future<bool> startBroadcast({required UserModel user, required String tripId}) async {
    if (_busy || isActive) return false;
    final agency = user.agencyId;
    if (agency == null || agency.isEmpty) return _fail(l10n.telsizNoAgency);
    if (!TelsizConfig.isConfigured) return _fail(l10n.telsizNotConfiguredError);

    _busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      final mic = await Permission.microphone.request();
      if (!mic.isGranted) {
        _busy = false;
        return _fail(mic.isPermanentlyDenied
            ? l10n.telsizMicPermanentlyDenied
            : l10n.telsizMicRequired);
      }
      await _requestSidePermissions();
      await _ensureLiveKit();

      mode = TelsizMode.guide;
      phase = TelsizPhase.connecting;
      ownerUid = user.id;
      agencyId = agency;
      this.tripId = tripId;
      guideName = user.userName;
      micEnabled = true;
      listenerCount = 0;
      _identity = user.id;
      _displayName = user.userName.isNotEmpty ? user.userName : l10n.telsizGuide;
      _roomName = TelsizBroadcast.roomName(agency, tripId);
      notifyListeners();

      // Foreground service mikrofon kullanımından ÖNCE ve uygulama ön plandayken başlamalı (Android 14+).
      await TelsizForegroundService.start(
        microphone: true,
        title: l10n.telsizNotifBroadcastTitle,
        text: l10n.telsizNotifBroadcastText,
      );

      _wantConnected = true;
      await _connect();
      await _room?.localParticipant?.setMicrophoneEnabled(true);

      await TelsizStatusService.instance.goLive(
        agencyId: agency,
        tripId: tripId,
        guideId: user.id,
        guideName: _displayName!,
      );
      final bid = broadcastId!;
      unawaited(TelsizStatusService.instance.clearRequests(bid).catchError((Object e) {
        debugPrint('Telsiz eski istekler silinemedi: $e');
      }));
      speakerUid = speakerName = '';
      _watchBroadcastDoc(bid);
      startedAt = DateTime.now();
      phase = TelsizPhase.live;
      _heartbeat = Timer.periodic(_heartbeatEvery, (_) => _sendHeartbeat());
      _startTicker();
      _busy = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Telsiz yayını başlatılamadı: $e');
      await _teardown(endFirestore: true);
      _busy = false;
      return _fail(_describe(e));
    }
  }

  Future<void> stopBroadcast() async {
    if (mode != TelsizMode.guide) return;
    _busy = true;
    notifyListeners();
    await _teardown(endFirestore: true);
    _busy = false;
    notifyListeners();
  }

  Future<void> toggleMute() async {
    final p = _room?.localParticipant;
    if (mode != TelsizMode.guide || p == null) return;
    micEnabled = !micEnabled;
    notifyListeners();
    try {
      await p.setMicrophoneEnabled(micEnabled);
      await TelsizForegroundService.update(
        title: l10n.telsizNotifBroadcastTitle,
        text: micEnabled ? l10n.telsizNotifGuestsListening : l10n.telsizNotifMicOff,
      );
    } catch (e) {
      micEnabled = !micEnabled;
      notifyListeners();
    }
  }

  Future<void> _sendHeartbeat() async {
    final a = agencyId, t = tripId;
    if (mode != TelsizMode.guide || a == null || t == null) return;
    try {
      await TelsizStatusService.instance.heartbeat(a, t);
    } catch (e) {
      debugPrint('Telsiz heartbeat: $e');
    }
  }

  // ---------------------------------------------------------------- Misafir

  Future<bool> startListening({required UserModel user, required TelsizBroadcast broadcast}) async {
    if (_busy) return false;
    if (isActive) await _teardown(endFirestore: false);
    if (!TelsizConfig.isConfigured) return _fail(l10n.telsizNotConfiguredError);

    _busy = true;
    errorMessage = null;
    mode = TelsizMode.listener;
    phase = TelsizPhase.connecting;
    ownerUid = user.id;
    agencyId = broadcast.agencyId;
    tripId = broadcast.tripId;
    guideName = broadcast.guideName;
    guidePresent = false;
    _identity = user.id;
    _displayName = user.userName.isNotEmpty ? user.userName : l10n.telsizGuest;
    _roomName = broadcast.room;
    _guideIdentity = broadcast.guideId;
    speakerUid = broadcast.speakerUid;
    speakerName = broadcast.speakerName;
    talkRequested = false;
    talking = false;
    notifyListeners();
    try {
      await _requestSidePermissions();
      await _ensureLiveKit();
      await TelsizForegroundService.start(
        microphone: false,
        title: l10n.telsizNotifListeningTitle,
        text: l10n.telsizNotifListeningText(broadcast.guideName),
      );
      _wantConnected = true;
      await _connect();
      startedAt = DateTime.now();
      phase = TelsizPhase.live;
      _watchBroadcastDoc(broadcast.id);
      // Söz zaten bendeyse (uygulama yeniden açıldı) mikrofon hemen açılır.
      if (canTalk) unawaited(startTalking());
      _requestSub = TelsizStatusService.instance.watchMyRequest(broadcast.id, user.id).listen((v) {
        if (v == talkRequested) return;
        talkRequested = v;
        notifyListeners();
      }, onError: (Object e) => debugPrint('Telsiz söz isteği dinleme: $e'));
      _startTicker();
      _busy = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Telsiz dinleme başlatılamadı: $e');
      await _teardown(endFirestore: false);
      _busy = false;
      return _fail(_describe(e));
    }
  }

  Future<void> stopListening() async {
    if (mode != TelsizMode.listener) return;
    await _teardown(endFirestore: false);
    notifyListeners();
  }

  Future<void> setVolume(double v) async {
    volume = v.clamp(0.0, 2.0);
    notifyListeners();
    await _applyVolume();
  }

  /// "Yayın sona erdi" uyarısını kapatır.
  void clearEnded() {
    if (phase == TelsizPhase.ended || phase == TelsizPhase.error) {
      phase = TelsizPhase.idle;
      mode = TelsizMode.none;
      errorMessage = null;
      notifyListeners();
    }
  }

  void _watchBroadcastDoc(String id) {
    _docSub?.cancel();
    _docSub = TelsizStatusService.instance.watchBroadcast(id).listen((b) {
      if (b == null) {
        debugPrint('TELSIZ belge yok id=$id');
        _endedByGuide();
        return;
      }
      if (!b.live) {
        debugPrint('TELSIZ belge live=false (rehber bitirdi) id=$id');
        _endedByGuide();
        return;
      }
      _onSpeakerChanged(b.speakerUid, b.speakerName);
    }, onError: (Object e) => debugPrint('Telsiz belge dinleme: $e'));
  }

  void _onSpeakerChanged(String uid, String name) {
    if (uid == speakerUid && name == speakerName) return;
    final wasMine = canTalk;
    speakerUid = uid;
    speakerName = name;
    if (mode == TelsizMode.listener) {
      if (!wasMine && canTalk) {
        // Token sunucusu misafire mikrofon iznini token anında verir (söz verilmişse):
        // söz gelince yeni token ile yeniden bağlan; sonra mikrofon kendiliğinden açılır.
        if (TelsizConfig.usesServerToken) {
          _reconnectForPublish();
        } else {
          startTalking();
        }
        GlobalSnackbar.showSuccess(l10n.telsizTalkGranted);
      } else if (wasMine && !canTalk) {
        if (talking) stopTalking();
        GlobalSnackbar.showInfo(l10n.telsizTalkRevoked);
      }
    }
    notifyListeners();
  }

  Future<void> _reconnectForPublish() async {
    if (!_wantConnected || mode != TelsizMode.listener) return;
    phase = TelsizPhase.reconnecting;
    notifyListeners();
    try {
      await _disposeRoom();
      await _connect();
      await _applyVolume();
      phase = TelsizPhase.live;
      notifyListeners();
      if (canTalk && !talking) await startTalking();
    } catch (e) {
      debugPrint('Telsiz söz için yeniden bağlanma: $e');
      if (_wantConnected) _scheduleReconnect();
    }
  }

  // ---------------------------------------------------------------- Söz isteme

  /// Misafir: rehberden söz ister. Mikrofon iznini baştan alır ki
  /// söz verildiğinde bas-konuş hemen çalışsın.
  Future<bool> requestTalk() async {
    final bid = broadcastId, uid = _identity;
    if (mode != TelsizMode.listener || !isActive || bid == null || uid == null) return false;
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      GlobalSnackbar.showError(mic.isPermanentlyDenied ? l10n.telsizMicPermanentlyDenied : l10n.telsizMicRequired);
      if (mic.isPermanentlyDenied) await openAppSettings();
      return false;
    }
    talkRequested = true;
    notifyListeners();
    try {
      await TelsizStatusService.instance.requestTalk(bid, uid, _displayName ?? l10n.telsizGuest);
      return true;
    } catch (e) {
      debugPrint('Telsiz söz isteği: $e');
      talkRequested = false;
      notifyListeners();
      GlobalSnackbar.showError(l10n.telsizTalkRequestFailed);
      return false;
    }
  }

  /// Misafir: bekleyen isteğini geri çeker.
  Future<void> cancelTalkRequest() async {
    final bid = broadcastId, uid = _identity;
    if (bid == null || uid == null) return;
    talkRequested = false;
    notifyListeners();
    try {
      await TelsizStatusService.instance.deleteRequest(bid, uid);
    } catch (e) {
      debugPrint('Telsiz söz isteği iptal: $e');
    }
  }

  /// Misafir: sözü rehbere geri verir.
  Future<void> releaseTalk() async {
    final bid = broadcastId;
    if (!canTalk || bid == null) return;
    await stopTalking();
    try {
      await TelsizStatusService.instance.releaseSpeaker(bid);
    } catch (e) {
      debugPrint('Telsiz söz bırakma: $e');
    }
  }

  /// Misafir: söz gelince mikrofonu açar (kendiliğinden; söz bitene kadar açık).
  Future<void> startTalking() async {
    final p = _room?.localParticipant;
    if (!canTalk || talking || p == null || phase != TelsizPhase.live) return;
    talking = true;
    notifyListeners();
    // Yankı olmasın: konuşurken gelen sesi kıs (telsizdeki gibi sırayla konuşma).
    await _applyVolume();
    try {
      await p.setMicrophoneEnabled(true);
      // Buton, mikrofon açılırken bırakıldıysa hemen kapat.
      if (!talking) await p.setMicrophoneEnabled(false);
    } catch (e) {
      debugPrint('Telsiz mikrofon açılamadı: $e');
      talking = false;
      notifyListeners();
      await _applyVolume();
      GlobalSnackbar.showError(l10n.telsizConnectFailed);
    }
  }

  /// Misafir: söz bitince mikrofonu kapatır.
  Future<void> stopTalking() async {
    if (!talking) return;
    talking = false;
    notifyListeners();
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(false);
    } catch (e) {
      debugPrint('Telsiz mikrofon kapatılamadı: $e');
    }
    await _applyVolume();
  }

  /// Rehber: söz verir (aynı anda tek misafir; öncekinin sözü kalkar).
  Future<void> grantTalk(String uid, String name) async {
    final bid = broadcastId;
    if (mode != TelsizMode.guide || bid == null) return;
    try {
      await TelsizStatusService.instance.grantTalk(bid, uid, name);
    } catch (e) {
      debugPrint('Telsiz söz verme: $e');
      GlobalSnackbar.showError(l10n.telsizStatusSaveDenied);
    }
  }

  /// Rehber: isteği reddeder.
  Future<void> rejectTalk(String uid) async {
    final bid = broadcastId;
    if (mode != TelsizMode.guide || bid == null) return;
    try {
      await TelsizStatusService.instance.deleteRequest(bid, uid);
    } catch (e) {
      debugPrint('Telsiz istek reddi: $e');
    }
  }

  /// Rehber: verdiği sözü geri alır.
  Future<void> revokeTalk() async {
    final bid = broadcastId;
    if (mode != TelsizMode.guide || bid == null) return;
    try {
      await TelsizStatusService.instance.clearSpeaker(bid);
    } catch (e) {
      debugPrint('Telsiz söz geri alma: $e');
    }
  }

  Future<void> _endedByGuide() async {
    if (mode != TelsizMode.listener) return;
    await _teardown(endFirestore: false, keepMode: true);
    phase = TelsizPhase.ended;
    notifyListeners();
  }

  Future<void> _applyVolume() async {
    final room = _room;
    if (room == null) return;
    // İki yönlü: misafir konuşurken de rehberi duyar (WebRTC yankı gidericisi bastırır).
    final v = volume;
    for (final p in room.remoteParticipants.values) {
      for (final pub in p.audioTrackPublications) {
        final t = pub.track;
        if (t == null) continue;
        try {
          await rtc.Helper.setVolume(v, t.mediaStreamTrack);
        } catch (e) {
          debugPrint('Telsiz ses seviyesi: $e');
        }
      }
    }
  }

  // ---------------------------------------------------------------- Ortak

  /// Misafir başka hesapla girerse ya da çıkış yapılırsa çağrılır.
  Future<void> resetForUser(String? uid) async {
    if (ownerUid != null && ownerUid != uid) {
      await _teardown(endFirestore: mode == TelsizMode.guide);
      notifyListeners();
    }
  }

  Future<void> _ensureLiveKit() async {
    if (_lkInitialized) return;
    try {
      // Android'de WebRTC'nin çıkış ses özellikleri YALNIZ başlatılırken belirlenir (sonradan
      // değişmez). Herkes iletişim (görüşme) yolunda: misafir de söz alıp konuşabiliyor
      // (iki yönlü). Misafir medya yolunda kalırsa telefonun yankı gidericisi hoparlörden
      // çıkan rehber sesini tanımıyor; mikrofon onu yakalayıp geri gönderiyor ve rehber
      // kendi sesini yankı olarak duyuyordu. Hoparlör tercihi LiveKit'te varsayılan açık.
      await lk.LiveKitClient.initialize(
        // ignore: experimental_member_use
        initialAudioSessionOptions: const lk.AudioSessionOptions.communication(),
      );
    } catch (e) {
      debugPrint('LiveKit initialize: $e');
    }
    _lkInitialized = true;
  }

  Future<void> _requestSidePermissions() async {
    await TelsizForegroundService.requestNotificationPermission();
    if (!kIsWeb && Platform.isAndroid) {
      try {
        await Permission.bluetoothConnect.request(); // Bluetooth kulaklık yönlendirmesi
      } catch (_) {}
    }
  }

  Future<void> _connect() async {
    final provider = TelsizTokenProvider.instance;
    if (provider == null) throw TelsizTokenException(l10n.telsizNotConfiguredError);
    final details = await provider.fetch(
      roomName: _roomName!,
      identity: _identity!,
      // Misafir de mikrofon yayınlayabilir; açması rehberin söz vermesine bağlı.
      canPublish: true,
      name: _displayName!,
    );
    final room = lk.Room(
      roomOptions: const lk.RoomOptions(
        adaptiveStream: false,
        dynacast: false,
        defaultAudioPublishOptions: lk.AudioPublishOptions(dtx: true, red: true),
      ),
    );
    final events = room.createListener();
    events
      ..on<lk.RoomReconnectingEvent>((_) {
        phase = TelsizPhase.reconnecting;
        notifyListeners();
      })
      ..on<lk.RoomReconnectedEvent>((_) {
        phase = TelsizPhase.live;
        notifyListeners();
      })
      ..on<lk.RoomDisconnectedEvent>((e) => _onDisconnected(e.reason))
      ..on<lk.ParticipantConnectedEvent>((_) => _syncParticipants())
      ..on<lk.ParticipantDisconnectedEvent>((_) => _syncParticipants())
      ..on<lk.TrackSubscribedEvent>((_) {
        _syncParticipants();
        _applyVolume();
      })
      ..on<lk.TrackUnsubscribedEvent>((_) => _syncParticipants())
      ..on<lk.TrackPublishedEvent>((_) => _syncParticipants())
      ..on<lk.TrackUnpublishedEvent>((_) => _syncParticipants())
      ..on<lk.TrackMutedEvent>((_) => _syncParticipants())
      ..on<lk.TrackUnmutedEvent>((_) => _syncParticipants());

    _room = room;
    _events = events;
    debugPrint('TELSIZ connect: mode=$mode room=$_roomName identity=$_identity');
    await room.connect(details.serverUrl, details.token);
    debugPrint('TELSIZ connected: remotes=${room.remoteParticipants.length}');
    _retries = 0;
    _syncParticipants();
  }

  void _syncParticipants() {
    final room = _room;
    if (room == null) return;
    final remotes = room.remoteParticipants.values;
    final guide = mode == TelsizMode.guide;
    // Rehber tarafında tüm uzak katılımcılar dinleyicidir (konuşan misafir dahil).
    final count = guide ? remotes.length : remotes.where((p) => !_isGuide(p)).length;
    final present = guide || remotes.any(_isGuide);
    final talkers = [
      for (final p in remotes)
        if ((guide || !_isGuide(p)) && _isSpeaking(p)) p.name.isNotEmpty ? p.name : l10n.telsizGuest,
    ];
    if (count == listenerCount && present == guidePresent && listEquals(talkers, guestTalkers)) return;
    listenerCount = count;
    guidePresent = present;
    guestTalkers = talkers;
    notifyListeners();
  }

  void _onDisconnected(lk.DisconnectReason? reason) {
    // Teşhis: logcat'te `TELSIZ` ile aranır (release'te de yazılır).
    debugPrint('TELSIZ disconnect: mode=$mode reason=$reason want=$_wantConnected '
        'room=$_roomName identity=$_identity');
    if (!_wantConnected) return;
    if (reason == lk.DisconnectReason.clientInitiated) return;
    // Rehber başka cihazdan aynı kimlikle girdiyse yeniden bağlanma.
    if (reason == lk.DisconnectReason.duplicateIdentity) {
      _teardown(endFirestore: false, keepMode: true).then((_) {
        phase = TelsizPhase.error;
        errorMessage = l10n.telsizDuplicateIdentity;
        notifyListeners();
      });
      return;
    }
    phase = TelsizPhase.reconnecting;
    notifyListeners();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final seconds = [2, 4, 8, 15][_retries.clamp(0, 3)];
    _retries++;
    _reconnectTimer = Timer(Duration(seconds: seconds), () async {
      if (!_wantConnected) return;
      try {
        await _disposeRoom();
        await _connect();
        if (mode == TelsizMode.guide) {
          await _room?.localParticipant?.setMicrophoneEnabled(micEnabled);
          await _sendHeartbeat();
        } else if (talking) {
          // Söz sürüyorken bağlantı koptu: mikrofon yeniden açılır.
          await _room?.localParticipant?.setMicrophoneEnabled(true);
        }
        phase = TelsizPhase.live;
        notifyListeners();
      } catch (e) {
        debugPrint('Telsiz yeniden bağlanma: $e');
        if (_wantConnected) _scheduleReconnect();
      }
    });
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (t) {
      final room = _room;
      double l = 0;
      if (room != null) {
        if (mode == TelsizMode.guide) {
          l = micEnabled ? (room.localParticipant?.audioLevel ?? 0) : 0;
        } else if (talking) {
          l = room.localParticipant?.audioLevel ?? 0;
        } else {
          for (final p in room.remoteParticipants.values) {
            if (p.audioLevel > l) l = p.audioLevel;
          }
        }
      }
      // Yumuşatma: ani düşüşleri yavaşlat.
      final prev = levelNotifier.value;
      var next = l > prev ? l : prev * 0.7 + l * 0.3;
      if (next < 0.005) next = 0;
      // Fark gözle görülmeyecek kadar küçükse yeniden çizdirme.
      if ((next - prev).abs() > 0.01 || (next == 0 && prev != 0)) levelNotifier.value = next;
      final e = elapsed;
      if (e.inSeconds != elapsedNotifier.value.inSeconds) elapsedNotifier.value = e;
    });
  }

  Future<void> _disposeRoom() async {
    final room = _room;
    final events = _events;
    _room = null;
    _events = null;
    await events?.dispose();
    if (room != null) {
      try {
        await room.disconnect();
      } catch (_) {}
      try {
        await room.dispose();
      } catch (_) {}
    }
  }

  Future<void> _teardown({required bool endFirestore, bool keepMode = false}) async {
    debugPrint('TELSIZ teardown: mode=$mode endFirestore=$endFirestore keepMode=$keepMode '
        '${StackTrace.current.toString().split('\n').take(6).join(' | ')}');
    _wantConnected = false;
    _heartbeat?.cancel();
    _ticker?.cancel();
    _reconnectTimer?.cancel();
    _heartbeat = _ticker = _reconnectTimer = null;
    await _docSub?.cancel();
    _docSub = null;
    await _requestSub?.cancel();
    _requestSub = null;
    final a = agencyId, t = tripId;
    final bid = broadcastId, me = _identity;
    if (mode == TelsizMode.listener && bid != null && me != null) {
      // Ayrılan misafirin bekleyen isteği ve sözü kalmasın (en iyi çaba).
      if (talkRequested) {
        unawaited(TelsizStatusService.instance.deleteRequest(bid, me).catchError((Object _) {}));
      }
      if (speakerUid == me) {
        unawaited(TelsizStatusService.instance.releaseSpeaker(bid).catchError((Object _) {}));
      }
    }
    if (endFirestore && mode == TelsizMode.guide && a != null && t != null) {
      try {
        await TelsizStatusService.instance.end(a, t);
      } catch (e) {
        debugPrint('Telsiz bitiş yazılamadı: $e');
      }
    }
    await _disposeRoom();
    await TelsizForegroundService.stop();
    levelNotifier.value = 0;
    elapsedNotifier.value = Duration.zero;
    listenerCount = 0;
    guidePresent = false;
    guestTalkers = const [];
    speakerUid = speakerName = '';
    talkRequested = false;
    talking = false;
    _guideIdentity = null;
    startedAt = null;
    if (!keepMode) {
      mode = TelsizMode.none;
      phase = TelsizPhase.idle;
      ownerUid = null;
    }
  }

  bool _fail(String message) {
    errorMessage = message;
    phase = TelsizPhase.error;
    notifyListeners();
    return false;
  }

  String _describe(Object e) {
    if (e is TelsizTokenException) {
      if (e.statusCode == 401 || e.statusCode == 403) return l10n.telsizNoPermission;
      if (e.statusCode == null) return e.message;
      return l10n.telsizServerDenied(e.statusCode!);
    }
    if ((e is FirebaseException && e.code == 'permission-denied') ||
        (e is ApiException && (e.statusCode == 401 || e.statusCode == 403))) {
      return l10n.telsizStatusSaveDenied;
    }
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('ClientException')) {
      return l10n.telsizNoInternet;
    }
    return l10n.telsizConnectFailed;
  }
}
