import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../common/services/location_firebase_service.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../admin/models/hotel_model.dart';
import '../../admin/models/trip_model.dart';
import '../../auth/models/user_model.dart';
import '../data/sos_contacts.dart';
import '../data/sos_location.dart';
import '../data/sos_repository.dart';
import '../models/sos_alert.dart';

/// Gönderim sonucu.
enum SosSendResult {
  /// Belge sunucuya ulaştı; rehber/yönetici dinleyicileri uyarıyı aldı.
  sent,

  /// Belge telefonda kuyrukta (internet yok ya da yavaş); internet gelince gider. Yedek kanal önerilir.
  queued,

  /// Acentesi olmayan (bireysel) kullanıcı ya da yazma reddedildi: yalnız yedek kanal.
  failed,
}

/// Misafir tarafı SOS durumu (tek örnek, ana isolate). Uygulama açıkken aktif uyarının
/// konumunu her [updateInterval]'de belgeye ve RTDB `locations/{agencyId}/{uid}`'ye yazar;
/// uyarı belgesini dinler (rehber gördü / kapattı).
class SosController extends ChangeNotifier {
  SosController._();
  static final SosController instance = SosController._();

  static const updateInterval = Duration(seconds: 20);
  static const _activeKey = 'sos_active_id';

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

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;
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
    notifyListeners();
    if ((user.agencyId ?? '').isEmpty) return;
    unawaited(SosContacts.resolve(user, activeTrip: activeTrip).then((c) {
      if (_uid != user.id) return;
      contacts = c;
      notifyListeners();
    }));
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
        final snap = await SosRepository.myActive(uid).get().timeout(const Duration(seconds: 8));
        final list = SosRepository.sorted(snap);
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
    } catch (e) {
      debugPrint('SosController._restore: $e');
    }
  }

  /// SOS gönderir. Konum en çok ~8 sn beklenir; belge yazımı 8 sn içinde sunucuya
  /// ulaşmazsa [SosSendResult.queued] döner (Firestore kuyruğu internet gelince gönderir).
  Future<SosSendResult> send(AppStateProvider app) async {
    final user = app.currentUser;
    if (user == null) return SosSendResult.failed;
    if (_uid != user.id) await attach(user);
    sending = true;
    lastClosed = null;
    notifyListeners();
    try {
      final pos = await SosLocation.quickFix();
      if (pos != null) {
        lastPosition = pos;
        lastPositionAt = DateTime.now();
      }
      final agencyId = user.agencyId ?? '';
      if (agencyId.isEmpty) return SosSendResult.failed; // bireysel: yalnız SMS/arama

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
        position: pos,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeKey, created.id);
      _startTracking(created.id);
      if (pos != null) unawaited(_writeRtdb(pos));
      try {
        await created.committed.timeout(const Duration(seconds: 8));
        return SosSendResult.sent;
      } on TimeoutException {
        return SosSendResult.queued;
      } on FirebaseException catch (e) {
        debugPrint('SOS yazılamadı: ${e.code}');
        await _clearActive();
        return SosSendResult.failed;
      }
    } catch (e) {
      debugPrint('SosController.send: $e');
      return SosSendResult.failed;
    } finally {
      sending = false;
      notifyListeners();
    }
  }

  /// "Bulundum" (found) ya da "Yanlışlıkla bastım" (cancelled).
  Future<bool> closeSelf({required bool found}) async {
    final id = activeId, user = _user;
    if (id == null || user == null) return false;
    try {
      // Çevrimdışıyken de kuyruğa alınır; beklemeden ekran kapanır.
      unawaited(SosRepository.closeBySelf(id, uid: user.id, name: user.userName, resolution: found ? 'found' : 'cancelled')
          .catchError((Object e) => debugPrint('SOS kapatılamadı: $e')));
      lastClosed = alert;
      await _clearActive();
      return true;
    } catch (e) {
      debugPrint('SosController.closeSelf: $e');
      return false;
    }
  }

  void _startTracking(String id) {
    if (activeId == id && _docSub != null) return;
    _docSub?.cancel();
    activeId = id;
    _docSub = SosRepository.ref(id).snapshots(includeMetadataChanges: true).listen((doc) {
      if (!doc.exists) {
        // Kuyruktaki yeni belge yerelde henüz yoksa bekle; sunucudan "yok" gelirse kapat.
        if (!doc.metadata.isFromCache) _clearActive();
        return;
      }
      final a = SosAlert.fromDoc(doc);
      alert = a;
      if (!a.isActive) {
        lastClosed = a;
        _clearActive();
        return;
      }
      notifyListeners();
    }, onError: (Object e) => debugPrint('SOS belgesi dinlenemedi: $e'));
    _timer?.cancel();
    _timer = Timer.periodic(updateInterval, (_) => _pushLocation());
    notifyListeners();
  }

  Future<void> _stopTracking() async {
    _timer?.cancel();
    _timer = null;
    await _docSub?.cancel();
    _docSub = null;
  }

  Future<void> _clearActive() async {
    await _stopTracking();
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
      final p = await SosLocation.quickFix(maxWait: const Duration(seconds: 6));
      if (p == null || activeId != id) return;
      lastPosition = p;
      lastPositionAt = DateTime.now();
      notifyListeners();
      await SosRepository.updateLocation(id, p).timeout(const Duration(seconds: 10), onTimeout: () {});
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
      await LocationFirebaseService.updateUserLocation(
        agencyId: agencyId,
        uid: u.id,
        userName: u.userName.isEmpty ? 'Kullanıcı' : u.userName,
        position: p,
      ).timeout(const Duration(seconds: 10));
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
