import 'package:flutter/foundation.dart';

import '../../../core/services/session_loader.dart' show SessionData;
import '../../admin/data/currency_repository.dart';
import '../../admin/data/hotel_repository.dart';
import '../../admin/data/notification_repository.dart';
import '../../admin/data/room_repository.dart';
import '../../admin/data/trip_repository.dart';
import '../../admin/models/currency_model.dart';
import '../../admin/models/hotel_model.dart';
import '../../admin/models/notification_model.dart';
import '../../admin/models/room_model.dart';
import '../../admin/models/trip_model.dart';
import '../../home/data/prayer_time_repository.dart';
import '../../home/models/prayer_time_model.dart';
import '../models/user_model.dart';

/// Oturum verisinin toplu yüklenmesi (splash ve giriş). API'de tek çağrı: `GET /me/bootstrap`
/// (`api_session_repository.dart`, P0b). Firebase modunda [PerEntitySessionRepository].
abstract class SessionRepository {
  static SessionRepository instance = PerEntitySessionRepository();

  /// Kullanıcıya ait oturum verisi. Her adım ayrı korunur: tek bir hata girişi bozmaz, ilgili
  /// alan null/boş kalır. Adminler, rehber ve esnaf için yalnız kullanıcı döner.
  Future<SessionData> load(UserModel user);
}

/// Veriyi varlık varlık (sefer, otel, oda, vakit, döviz, duyuru) ilgili repository'lerden yükler.
class PerEntitySessionRepository implements SessionRepository {
  @override
  Future<SessionData> load(UserModel user) async {
    if (user.isAdmin || user.isRehber || user.isMerchant) {
      return SessionData(user: user, lastUpdate: DateTime.now());
    }
    final trips = TripRepository.instance;
    final hotels = HotelRepository.instance;
    final rooms = RoomRepository.instance;
    final prayers = PrayerTimeRepository.instance;
    final agencyId = user.agencyId;
    final results = await Future.wait<Object?>([
      _safe('mekke seferi', () => _byId(user.mekkeSeferiId, trips.getTripById)),
      _safe('medine seferi', () => _byId(user.medineSeferiId, trips.getTripById)),
      _safe('mekke oteli', () => _byId(user.mekkeOtelId, hotels.getHotelById)),
      _safe('medine oteli', () => _byId(user.medineOtelId, hotels.getHotelById)),
      _safe('mekke odası', () => _byId(user.mekkeOdaId, rooms.getRoomById)),
      _safe('medine odası', () => _byId(user.medineOdaId, rooms.getRoomById)),
      _safe('mekke ezan vakitleri', prayers.getPrayerTimeMekkeByToday),
      _safe('medine ezan vakitleri', prayers.getPrayerTimeMedineByToday),
      _safe(
        'döviz kurları',
        () async => _isSet(agencyId) ? await CurrencyRepository.instance.getCurrenciesByAgency(agencyId!) : null,
      ),
      _safe(
        'duyurular',
        () async => _isSet(agencyId)
            ? await NotificationRepository.instance.getNotificationsByAgency(agencyId!, limit: 3, misafirUid: duyuruMisafirUid(user))
            : null,
      ),
    ]);

    return SessionData(
      user: user,
      mekkeTrip: results[0] as TripModel?,
      medineTrip: results[1] as TripModel?,
      mekkeHotel: results[2] as HotelModel?,
      medineHotel: results[3] as HotelModel?,
      mekkeOda: results[4] as RoomModel?,
      medineOda: results[5] as RoomModel?,
      mekkePrayer: results[6] as PrayerTimeModel?,
      medinePrayer: results[7] as PrayerTimeModel?,
      currencies: (results[8] as List<CurrencyModel>?) ?? const [],
      notifications: (results[9] as List<NotificationModel>?) ?? const [],
      lastUpdate: DateTime.now(),
    );
  }

  static bool _isSet(String? s) => s != null && s.isNotEmpty;

  static Future<T?> _byId<T>(String? id, Future<T?> Function(String) fetch) async =>
      _isSet(id) ? await fetch(id!) : null;

  static Future<T?> _safe<T>(String label, Future<T?> Function() f) async {
    try {
      return await f().timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('Yüklenemedi ($label): $e');
      return null;
    }
  }
}
