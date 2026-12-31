import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../common/services/push_device_service.dart';
import '../../common/services/firebase_messaging_service.dart';
import '../../common/services/notification_topic_service.dart';
import '../../common/services/staff_public_service.dart';
import '../../features/admin/models/currency_model.dart';
import '../../features/admin/models/hotel_model.dart';
import '../../features/admin/models/notification_model.dart';
import '../../features/admin/models/room_model.dart';
import '../../features/admin/models/trip_model.dart';
import '../../features/auth/data/session_repository.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/home/models/prayer_time_model.dart';
import '../../features/rehber/data/rehber_scope.dart';
import '../providers/app_state_provider.dart';

/// Bir oturum için yüklenen veriler (arka uçtan veya önbellekten).
class SessionData {
  final UserModel user;
  final TripModel? mekkeTrip;
  final TripModel? medineTrip;
  final HotelModel? mekkeHotel;
  final HotelModel? medineHotel;
  final RoomModel? mekkeOda;
  final RoomModel? medineOda;
  final PrayerTimeModel? mekkePrayer;
  final PrayerTimeModel? medinePrayer;
  final List<CurrencyModel> currencies;
  final List<NotificationModel> notifications;
  final DateTime lastUpdate;

  const SessionData({
    required this.user,
    this.mekkeTrip,
    this.medineTrip,
    this.mekkeHotel,
    this.medineHotel,
    this.mekkeOda,
    this.medineOda,
    this.mekkePrayer,
    this.medinePrayer,
    this.currencies = const [],
    this.notifications = const [],
    required this.lastUpdate,
  });
}

/// Giriş ve splash'in ortak veri yükleyicisi.
/// Her adım ayrı korunur: tek bir hata girişi bozmaz, ilgili alan null/boş kalır.
class SessionLoader {
  /// Kullanıcıya ait tüm oturum verisini yükler ([SessionRepository]).
  /// Adminler (süper admin, yönetici, acente admini), rehber ve esnaf için yalnızca kullanıcı döner
  /// (rehberin verisini RehberProvider yükler; acente geneli sorgular rehbere kapalıdır).
  static Future<SessionData> load(UserModel user) => SessionRepository.instance.load(user);

  /// Yüklenen veriyi AppStateProvider'a yazar.
  static void apply(AppStateProvider appState, SessionData d, {bool isOffline = false}) {
    appState.setSessionData(
      user: d.user,
      mekkeTrip: d.mekkeTrip,
      medineTrip: d.medineTrip,
      mekkeHotel: d.mekkeHotel,
      medineHotel: d.medineHotel,
      mekkeOda: d.mekkeOda,
      medineOda: d.medineOda,
      mekkePrayer: d.mekkePrayer,
      medinePrayer: d.medinePrayer,
      currencies: d.currencies,
      notifications: d.notifications,
      isOffline: isOffline,
      lastDataUpdate: d.lastUpdate,
    );
  }

  /// FCM token'ı kaydeder ve topic'lere abone olur. Bekletmeden (arka planda) çağrılabilir.
  static Future<void> registerMessaging(UserModel user) async {
    // Personel kendi açık kartını tazeler (misafir ad/telefonu oradan okur).
    if (StaffPublicService.staffTypes.contains(user.userType)) unawaited(StaffPublicService.sync(user.id));
    final api = FirebaseApi();
    try {
      final token = await api.getFcmToken().timeout(const Duration(seconds: 10));
      if (token != null && token.isNotEmpty) {
        await PushDeviceService.instance.register(user.id, token);
      }
    } catch (e) {
      debugPrint('FCM token kaydedilemedi: $e');
    }
    var guideTrips = const <String>[];
    if (user.isRehber) {
      try {
        guideTrips = await RehberScope.tripIds(user.id, user.agencyId ?? '').timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('Rehber seferleri okunamadı (topic): $e');
      }
    }
    // API kipinde hedeflemeyi sunucu yapar; önceki sürümden kalan konu aboneliği çift bildirim olmasın.
    final topics = PushDeviceService.instance.usesTopics;
    for (final topic in topicsFor(user, guideTripIds: guideTrips)) {
      try {
        await (topics ? api.subscribe(topic) : api.unsubscribe(topic)).timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('Topic aboneliği güncellenemedi ($topic): $e');
      }
    }
  }

  /// Çıkışta topic aboneliklerini kaldırır.
  static Future<void> unregisterMessaging(UserModel user) async {
    final api = FirebaseApi();
    for (final topic in topicsFor(user, guideTripIds: user.isRehber ? RehberScope.lastTripIds : const [])) {
      try {
        await api.unsubscribe(topic).timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('Topic aboneliği kaldırılamadı ($topic): $e');
      }
    }
  }

  /// Topic adlarının tek kaynağı NotificationTopicService'tir:
  /// herkes `agency_<id>`, misafir ayrıca `trip_<seferId>`, rehber atandığı seferlerin `trip_<id>`'si.
  static List<String> topicsFor(UserModel user, {Iterable<String> guideTripIds = const []}) =>
      NotificationTopicService.topicsFor(user, guideTripIds: guideTripIds);
}
