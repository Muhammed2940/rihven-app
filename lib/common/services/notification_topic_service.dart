import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../features/auth/models/user_model.dart';

/// FCM topic abonelikleri.
///
/// Topic adları (Firebase konsolundaki Messaging kampanyalarında hedef olarak kullanılır):
/// - `agency_<agencyId>`: acentenin tüm kullanıcıları
/// - `trip_<tripId>`: o seferdeki misafirler (Mekke ve Medine seferleri ayrı ayrı) ve seferin rehberleri
/// - `sos_<agencyId>`: acentenin rehberi ve yöneticisi (SOS push'u, Worker `/push/sos`)
class NotificationTopicService {
  NotificationTopicService({FirebaseMessaging? messaging}) : _messagingOverride = messaging;

  final FirebaseMessaging? _messagingOverride;
  FirebaseMessaging get _messaging => _messagingOverride ?? FirebaseMessaging.instance;

  static const Duration _timeout = Duration(seconds: 10);

  static String agencyTopic(String agencyId) => 'agency_$agencyId';
  static String tripTopic(String tripId) => 'trip_$tripId';
  static String sosTopic(String agencyId) => 'sos_$agencyId';

  /// Kullanıcının abone olması gereken topic'ler.
  /// Acentesi olan herkes (acente admini dahil) kendi acentesinin topic'ine, misafirler ayrıca
  /// Mekke/Medine sefer topic'lerine abone olur. Acentesi olmayan genel admin hiçbir topic'e abone olmaz.
  /// Rehber: `agency_<id>` + atandığı seferlerin `trip_<id>` topic'leri ([guideTripIds];
  /// `trip_managers`'tan okunur, bkz. RehberScope.tripIds).
  static List<String> topicsFor(UserModel user, {Iterable<String> guideTripIds = const []}) {
    // Bireysel kullanıcı acente/sefer topic'ine abone olmaz (Faz 1'de genel duyuru yok).
    if (user.isBireysel) return const [];
    final topics = <String>{
      if (_isSet(user.agencyId)) agencyTopic(user.agencyId!),
      // SOS uyarıları yalnız personele; misafir abone olmaz.
      if ((user.isRehber || user.isAgencyAdmin || user.isGlobalAdmin) && _isSet(user.agencyId))
        sosTopic(user.agencyId!),
      if (!user.isAdmin && !user.isRehber && _isSet(user.mekkeSeferiId)) tripTopic(user.mekkeSeferiId!),
      if (!user.isAdmin && !user.isRehber && _isSet(user.medineSeferiId)) tripTopic(user.medineSeferiId!),
      if (user.isRehber && _isSet(user.agencyId))
        for (final t in guideTripIds)
          if (_isSet(t)) tripTopic(t),
    };
    return topics.where(_isValidTopic).toList();
  }

  /// Rehberin sefer listesi değiştiyse sefer topic'lerini günceller.
  Future<void> updateGuideTrips(UserModel user, Iterable<String> oldTripIds, Iterable<String> newTripIds) async {
    final oldTopics = topicsFor(user, guideTripIds: oldTripIds).toSet();
    final newTopics = topicsFor(user, guideTripIds: newTripIds).toSet();
    for (final topic in oldTopics.difference(newTopics)) {
      try {
        await _messaging.unsubscribeFromTopic(topic).timeout(_timeout);
      } catch (e) {
        debugPrint('Topic aboneliği kaldırılamadı ($topic): $e');
      }
    }
    for (final topic in newTopics.difference(oldTopics)) {
      try {
        await _messaging.subscribeToTopic(topic).timeout(_timeout);
      } catch (e) {
        debugPrint('Topic aboneliği başarısız ($topic): $e');
      }
    }
  }

  /// Girişten sonra çağrılır. Hata olursa uygulamayı durdurmaz, başarılı topic'leri döner.
  Future<List<String>> subscribeForUser(UserModel user) async {
    final done = <String>[];
    for (final topic in topicsFor(user)) {
      try {
        await _messaging.subscribeToTopic(topic).timeout(_timeout);
        done.add(topic);
      } catch (e) {
        debugPrint('Topic aboneliği başarısız ($topic): $e');
      }
    }
    return done;
  }

  /// Çıkışta çağrılır.
  Future<void> unsubscribeAll(UserModel user) async {
    for (final topic in topicsFor(user)) {
      try {
        await _messaging.unsubscribeFromTopic(topic).timeout(_timeout);
      } catch (e) {
        debugPrint('Topic aboneliği kaldırılamadı ($topic): $e');
      }
    }
  }

  /// Kullanıcının seferi/acentesi değiştiyse eski topic'lerden çıkar, yenilere abone olur.
  Future<void> updateForUser(UserModel oldUser, UserModel newUser) async {
    final oldTopics = topicsFor(oldUser).toSet();
    final newTopics = topicsFor(newUser).toSet();
    for (final topic in oldTopics.difference(newTopics)) {
      try {
        await _messaging.unsubscribeFromTopic(topic).timeout(_timeout);
      } catch (e) {
        debugPrint('Topic aboneliği kaldırılamadı ($topic): $e');
      }
    }
    for (final topic in newTopics.difference(oldTopics)) {
      try {
        await _messaging.subscribeToTopic(topic).timeout(_timeout);
      } catch (e) {
        debugPrint('Topic aboneliği başarısız ($topic): $e');
      }
    }
  }

  static bool _isSet(String? v) => v != null && v.trim().isNotEmpty;

  /// FCM topic adı kuralı: [a-zA-Z0-9-_.~%]+
  static bool _isValidTopic(String t) => RegExp(r'^[a-zA-Z0-9\-_.~%]+$').hasMatch(t);
}
