import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/services/location_backend.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../admin/models/hotel_model.dart';
import '../../admin/models/trip_model.dart';
import '../../arkadas_takibi/providers/arkadas_takibi_provider.dart';
import '../../auth/models/user_model.dart';
import '../data/sos_contacts.dart';
import '../data/sos_location.dart';
import '../data/sos_personal_contacts.dart';
import '../data/sos_push_service.dart';
import '../data/sos_repository.dart';
import '../mesh/sos_mesh.dart';
import '../mesh/sos_protocol.dart';
import '../models/sos_alert.dart';

/// Gönderim sonucu.
enum SosSendResult {
  /// Belge sunucuya ulaştı; rehber/yönetici dinleyicileri uyarıyı aldı.
  sent,

  /// Belge telefonda kuyrukta (internet yok ya da yavaş); internet gelince gider. Yedek kanal önerilir.
  queued,

  /// Sunucu belgesi yok (bireysel hesap ya da yazma reddedildi) ama çağrı internetsiz ağdan
  /// (Bluetooth, yerel ağ, aracı telefonlar) arkadaşlara/rehbere yayılıyor.
  meshOnly,

  /// Hiçbir yol yok: yalnız arama/SMS.
  failed,
}

/// Misafir tarafı SOS durumu (tek örnek, ana isolate). Uygulama açıkken aktif uyarının
/// konumunu pil durumuna göre ([intervalFor]) belgeye, RTDB `locations/{agencyId}/{uid}`'ye
/// ve internetsiz ağa ([SosMesh]: Bluetooth, yerel ağ, aracı telefonlar) yazar; uyarı
/// belgesini dinler (rehber gördü / kapattı).
class SosController extends ChangeNotifier {
  SosController._();
  static final SosController instance = SosController._();

  static const _activeKey = 'sos_active_id';
  static const _pushedKey = 'sos_pushed_id';
  bool _pushing = false;
  String? _pushedId;

  /// Pil durumuna göre konum yenileme aralığı (şarjdayken en sık).
  static Duration intervalFor(int? battery, bool charging) {
    if (charging || battery == null || battery >= 50) return const Duration(seconds: 15);
    if (battery >= 20) return const Duration(seconds: 30);
    if (battery >= 10) return const Duration(seconds: 60);
    return const Duration(seconds: 120);
  }

  /// Arkadaş takibi katmanı (main.dart'taki sağlayıcı kendini bağlar). Yoksa yalnız sunucu yolu.
  ArkadasTakibiProvider? friends;
  SosMesh? get mesh => friends?.sos;

  SosKind kind = SosKind.lost;
  int? battery;
  bool charging = false;

  /// Sunucu belgesi yok; çağrı yalnız internetsiz ağdan yayılıyor.
  bool meshOnly = false;
  List<SosPersonalContact> personal = const [];
  Duration get updateInterval => intervalFor(battery, charging);

  /// Gösterilen konum yeni ölçüm değil (son bilinen konum).
  bool get locationStale =>
      lastPositionAt == null || DateTime.now().difference(lastPositionAt!) > const Duration(minutes: 2);
  Timer? _releaseTimer;

  String? _uid;
  UserModel? _user;
  SosAlert? alert;
  String? activeId;
  SosContacts contacts = SosContacts.empty;
  Position? lastPosition;
  DateTime? lastPositionAt;

  /// Son kapanış (ekranda "rehberiniz kapattı" göstermek için); yeni SOS'ta sıfırlanır.
  SosAlert? lastClosed;

  bool sending = false;

  StreamSubscription<SosAlertState>? _docSub;
  Timer? _timer;
  bool _updating = false;

  bool get isActive => activeId != null && (alert == null || alert!.isActive);

  /// Misafir (acente hacısı ya da bireysel) için çağrılır; aynı kullanıcıda tekrar çağrılırsa bir şey yapmaz.
  /// Açık kalmış aktif uyarıyı geri yükler ve yedek kanal numaralarını önbelleğe alır.
  Future<void> attach(UserModel user, {TripModel? activeTrip}) async {
    if (_uid == user.id) return;
    await detach();
    _uid = user.id;
    _user = user;
    contacts = await SosContacts.cached(user.id);
    personal = await SosPersonalContacts.load(user.id);
    notifyListeners();
    if ((user.agencyId ?? '').isEmpty) {
      resumeFromMesh();
      return;
    }
    unawaited(
      SosContacts.resolve(user, activeTrip: activeTrip).then((c) {
        if (_uid != user.id) return;
        contacts = c;
        notifyListeners();
      }),
    );
    await _restore(user.id);
  }

  Future<void> detach() async {
    _uid = null;
    _user = null;
    await _stopTracking();
    alert = null;
    activeId = null;
    lastClosed = null;
    contacts = SosContacts.empty;
  }

  Future<void> _restore(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_activeKey);
      String? id;
      try {
        final list = await SosRepository.myActiveOnce(uid).timeout(const Duration(seconds: 8));
        id = list.isEmpty ? null : list.first.id;
      } catch (e) {
        // Çevrimdışı: kayıtlı kimlikle devam et.
        id = saved;
      }
      if (_uid != uid) return;
      if (id != null) {
        _startTracking(id);
      } else if (saved != null) {
        await prefs.remove(_activeKey);
      }
      resumeFromMesh();
    } catch (e) {
      debugPrint('SosController._restore: $e');
    }
  }

  /// Uygulama yeniden açıldı: internetsiz ağda etkin SOS'umuz kaldıysa takibe devam.
  void resumeFromMesh() {
    final m = mesh;
    if (m == null || !m.ownActive || activeId != null || _uid == null) return;
    kind = m.own!.kind;
    final hasDoc = (_user?.agencyId ?? '').isNotEmpty;
    meshOnly = !hasDoc;
    unawaited(friends!.hold('sos', urgent: true));
    _startTracking('sos_${m.own!.id}', watchDoc: hasDoc);
  }

  /// SOS gönderir. Konum en çok ~8 sn beklenir. Aynı anda üç yol çalışır:
  /// Firestore belgesi (internet), internetsiz ağ (Bluetooth/yerel ağ/aracı) ve kullanıcının
  /// kendisinin seçeceği arama/SMS. Belge 8 sn içinde sunucuya ulaşmazsa
  /// [SosSendResult.queued] döner (Firestore kuyruğu internet gelince gönderir).
  Future<SosSendResult> send(AppStateProvider app, {SosKind kind = SosKind.lost}) async {
    final user = app.currentUser;
    if (user == null) return SosSendResult.failed;
    if (_uid != user.id) await attach(user);
    sending = true;
    lastClosed = null;
    this.kind = kind;
    _releaseTimer?.cancel();
    notifyListeners();
    try {
      final pos = await _bestFix(const Duration(seconds: 8));
      await _readBattery();

      // 1) İnternetsiz ağ (her kullanıcı; arkadaşı ya da acente anahtarı olan herkese).
      String? meshId;
      final m = mesh;
      if (m != null) {
        try {
          await friends!.hold('sos', urgent: true);
          final o = await m.start(kind, fix: _fixOf(pos), battery: battery, charging: charging);
          meshId = o.id;
        } catch (e) {
          debugPrint('SOS ağ: $e');
          if (!m.ownActive) unawaited(friends?.release('sos'));
        }
      }

      // 2) Sunucu (acenteli misafir).
      final agencyId = user.agencyId ?? '';
      if (agencyId.isEmpty) return _meshOnlyOrFail(meshId);

      final trip = _activeTrip(app);
      final hotel = _hotelFor(app, trip);
      final created = SosRepository.create(
        uid: user.id,
        agencyId: agencyId,
        userName: user.userName,
        userTel: user.userTel,
        tripId: trip?.id ?? '',
        tripName: trip?.name ?? '',
        hotelName: hotel?.name ?? '',
        position: pos != null && !locationStale ? pos : null,
        meshId: meshId,
        sosType: kind.code,
        battery: battery,
      );
      meshOnly = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeKey, created.id);
      _startTracking(created.id);
      if (pos != null && !locationStale) unawaited(_writeRtdb(pos));
      try {
        final realId = await created.committed.timeout(const Duration(seconds: 8));
        if (realId != created.id) {
          // Sunucu zaten açık olan uyarıyı döndürdü (API): onu izle.
          await prefs.setString(_activeKey, realId);
          _startTracking(realId);
        }
        m?.markServer();
        return SosSendResult.sent;
      } on TimeoutException {
        // Kuyrukta. Reddedilirse (ör. rehber internetsiz çağrıyı önce taşıdı) güncellemeye düş.
        unawaited(
          created.committed.then((_) => mesh?.markServer(), onError: (Object e) => _onCreateRejected(created.id)),
        );
        return SosSendResult.queued;
      } catch (e) {
        debugPrint('SOS yazılamadı: $e');
        if (await _onCreateRejected(created.id)) return SosSendResult.sent;
        return _meshOnlyOrFail(meshId);
      }
    } catch (e) {
      debugPrint('SosController.send: $e');
      return mesh?.ownActive == true ? SosSendResult.meshOnly : SosSendResult.failed;
    } finally {
      sending = false;
      notifyListeners();
    }
  }

  /// Belge oluşturma reddedildi: aynı kimlikle belge zaten var olabilir (aracı rehber
  /// internetsiz çağrıyı önce taşıdı). Güncellemeyi dener; olmazsa yalnız ağ yolu kalır.
  Future<bool> _onCreateRejected(String id) async {
    try {
      final p = lastPosition;
      await SosRepository.updateLocation(
        id,
        p != null && !locationStale ? p : null,
        sosType: kind.code,
        battery: battery,
      ).timeout(const Duration(seconds: 10));
      mesh?.markServer();
      return true;
    } catch (e) {
      debugPrint('SOS güncellenemedi: $e');
      if (mesh?.ownActive == true) {
        meshOnly = true;
        await _docSub?.cancel();
        _docSub = null;
        notifyListeners();
      } else if (activeId == id) {
        await _clearActive();
      }
      return false;
    }
  }

  Future<SosSendResult> _meshOnlyOrFail(String? meshId) async {
    if (meshId == null) return SosSendResult.failed;
    meshOnly = true;
    _startTracking('sos_$meshId', watchDoc: false);
    return SosSendResult.meshOnly;
  }

  /// Acil durum türünü değiştir (ekrandaki seçim). Ağdaki çağrı da güncellenir.
  Future<void> setKind(SosKind k) async {
    if (k == kind) return;
    kind = k;
    notifyListeners();
    await mesh?.update(kind: k);
    final id = activeId;
    if (id != null && !meshOnly) {
      unawaited(SosRepository.updateLocation(id, null, sosType: k.code).catchError((Object _) {}));
    }
  }

  Future<void> setPersonal(List<SosPersonalContact> list) async {
    final uid = _uid;
    if (uid == null) return;
    personal = List.unmodifiable(list.take(SosPersonalContacts.maxContacts));
    notifyListeners();
    await SosPersonalContacts.save(uid, personal);
  }

  /// En iyi konum: arkadaş takibinin taze GPS'i, yoksa hızlı ölçüm, o da yoksa son bilinen.
  Future<Position?> _bestFix(Duration maxWait) async {
    final fp = friends?.myPosition;
    final now = DateTime.now();
    Position? p;
    if (fp != null && now.difference(fp.timestamp) < const Duration(seconds: 20) && fp.accuracy <= 50) {
      p = fp;
    } else {
      p = await SosLocation.quickFix(maxWait: maxWait) ?? await SosLocation.lastKnownAny();
    }
    if (p != null && (lastPositionAt == null || p.timestamp.isAfter(lastPositionAt!))) {
      lastPosition = p;
      lastPositionAt = p.timestamp;
    }
    return lastPosition;
  }

  static SosFix? _fixOf(Position? p) =>
      p == null ? null : SosFix(lat: p.latitude, lon: p.longitude, accuracy: p.accuracy.round(), at: p.timestamp);

  Future<void> _readBattery() async {
    try {
      final b = Battery();
      battery = await b.batteryLevel.timeout(const Duration(seconds: 2));
      final st = await b.batteryState.timeout(const Duration(seconds: 2));
      charging = st == BatteryState.charging || st == BatteryState.full;
    } catch (_) {}
  }

  /// "Bulundum" (found) ya da "Yanlışlıkla bastım" (cancelled).
  Future<bool> closeSelf({required bool found}) async {
    final id = activeId, user = _user;
    if (id == null || user == null) return false;
    try {
      // Çevrimdışıyken de kuyruğa alınır; beklemeden ekran kapanır.
      if (!meshOnly) {
        unawaited(
          SosRepository.closeBySelf(
            id,
            uid: user.id,
            name: user.userName,
            resolution: found ? 'found' : 'cancelled',
          ).catchError((Object e) => debugPrint('SOS kapatılamadı: $e')),
        );
      }
      await _cancelMesh();
      lastClosed = alert;
      await _clearActive();
      return true;
    } catch (e) {
      debugPrint('SosController.closeSelf: $e');
      return false;
    }
  }

  /// İptal ağda yayılsın diye taşımalar bir süre daha açık kalır.
  Future<void> _cancelMesh() async {
    final m = mesh;
    if (m == null) return;
    try {
      await m.cancel();
    } catch (_) {}
    _releaseTimer?.cancel();
    _releaseTimer = Timer(const Duration(minutes: 10), () => friends?.release('sos'));
  }

  void _startTracking(String id, {bool watchDoc = true}) {
    if (activeId == id && (_docSub != null || !watchDoc)) return;
    _docSub?.cancel();
    _docSub = null;
    activeId = id;
    if (watchDoc) {
      _docSub = SosRepository.watchAlert(id).listen((st) {
        final a = st.alert;
        if (a == null) {
          // Kuyruktaki yeni belge yerelde henüz yoksa bekle; sunucudan "yok" gelirse kapat
          // (internetsiz ağda etkin çağrı varsa o sürer).
          if (st.serverConfirmed) {
            if (mesh?.ownActive == true) {
              meshOnly = true;
              notifyListeners();
            } else {
              _clearActive();
            }
          }
          return;
        }
        alert = a;
        if (!a.pending) mesh?.markServer();
        unawaited(_pushStaff(a));
        if (a.isAcked) mesh?.markSeenByStaff(a.ackedByName ?? '');
        if (!a.isActive) {
          lastClosed = a;
          unawaited(_cancelMesh());
          _clearActive();
          return;
        }
        notifyListeners();
      }, onError: (Object e) => debugPrint('SOS belgesi dinlenemedi: $e'));
    }
    _schedule();
    notifyListeners();
  }

  /// Belge sunucuya ulaşınca (hemen ya da kuyruktan sonra) rehbere/acenteye bir kez push.
  /// Gönderilemezse belgenin sonraki güncellemesinde (konum turu) yeniden denenir.
  Future<void> _pushStaff(SosAlert a) async {
    final at = a.createdAt;
    if (a.pending || !a.isActive || _pushing || _pushedId == a.id) return;
    // Worker 15 dk'dan eski uyarıyı zaten reddeder.
    if (at == null || DateTime.now().difference(at) > const Duration(minutes: 15)) return;
    _pushing = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_pushedKey) == a.id || await SosPushService.gonder(a.id)) {
        _pushedId = a.id;
        await prefs.setString(_pushedKey, a.id);
      }
    } catch (e) {
      debugPrint('SOS push: $e');
    } finally {
      _pushing = false;
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(updateInterval, () async {
      await _pushLocation();
      if (activeId != null) _schedule();
    });
  }

  Future<void> _stopTracking() async {
    _timer?.cancel();
    _timer = null;
    await _docSub?.cancel();
    _docSub = null;
  }

  Future<void> _clearActive() async {
    await _stopTracking();
    // Ağda etkin çağrı kalmadıysa ve iptal yayılımı beklenmiyorsa taşımaları bırak.
    if (mesh?.ownActive != true && !(_releaseTimer?.isActive ?? false)) unawaited(friends?.release('sos'));
    activeId = null;
    alert = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeKey);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _pushLocation() async {
    final id = activeId;
    if (id == null || _updating) return;
    _updating = true;
    try {
      final before = lastPositionAt;
      final p = await _bestFix(const Duration(seconds: 6));
      await _readBattery();
      if (activeId != id) return;
      final fresh = p != null && lastPositionAt != before && !locationStale;
      notifyListeners();
      // Ağa her turda (konum yoksa da pil/canlılık bilgisiyle) gider.
      await mesh?.update(fix: fresh ? _fixOf(p) : null, battery: battery, charging: charging);
      if (meshOnly || !fresh) return;
      await SosRepository.updateLocation(
        id,
        p,
        battery: battery,
      ).timeout(const Duration(seconds: 10), onTimeout: () {});
      await _writeRtdb(p);
    } catch (e) {
      debugPrint('SOS konum güncellenemedi: $e');
    } finally {
      _updating = false;
    }
  }

  /// Canlı konum haritası (RTDB) da güncel kalsın. Kural `roles/{uid}` ister; yoksa sessizce geçer.
  Future<void> _writeRtdb(Position p) async {
    final u = _user;
    final agencyId = u?.agencyId ?? '';
    if (u == null || agencyId.isEmpty) return;
    try {
      await LocationBackend.instance
          .updateUserLocation(
            agencyId: agencyId,
            uid: u.id,
            userName: u.userName.isEmpty ? 'Kullanıcı' : u.userName,
            position: p,
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('SOS RTDB: $e');
    }
  }

  /// Bugünün tarihine göre Mekke ya da Medine seferi (Rehber İletişim ile aynı mantık).
  static TripModel? _activeTrip(AppStateProvider app) {
    final trips = [app.mekkeTrip, app.medineTrip].whereType<TripModel>().toList();
    if (trips.isEmpty) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final t in trips) {
      final s = t.startDate, e = t.endDate;
      if (s != null && e != null) {
        final sd = DateTime(s.year, s.month, s.day), ed = DateTime(e.year, e.month, e.day);
        if (!today.isBefore(sd) && !today.isAfter(ed)) return t;
      }
    }
    final upcoming = trips.where((t) => t.startDate != null && t.startDate!.isAfter(now)).toList()
      ..sort((a, b) => a.startDate!.compareTo(b.startDate!));
    return upcoming.isNotEmpty ? upcoming.first : trips.first;
  }

  static HotelModel? _hotelFor(AppStateProvider app, TripModel? trip) {
    if (trip != null && trip.id == app.medineTrip?.id) return app.medineHotel ?? app.mekkeHotel;
    return app.mekkeHotel ?? app.medineHotel;
  }

  /// Ekranlar için: aktif sefer (rehber numarası çözümünde de kullanılır).
  static TripModel? activeTripOf(AppStateProvider app) => _activeTrip(app);
}
