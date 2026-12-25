import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/admin/data/agency_repository.dart';
import '../../features/admin/data/currency_repository.dart';
import '../../features/admin/data/event_repository.dart';
import '../../features/admin/data/hotel_repository.dart';
import '../../features/admin/data/notification_repository.dart';
import '../../features/admin/data/room_repository.dart';
import '../../features/admin/data/trip_repository.dart';
import '../../features/admin/models/agency_model.dart';
import '../../features/admin/models/currency_model.dart';
import '../../features/admin/models/event_model.dart';
import '../../features/admin/models/hotel_model.dart';
import '../../features/admin/models/notification_model.dart';
import '../../features/admin/models/room_model.dart';
import '../../features/admin/models/trip_model.dart';
import '../../features/auth/data/user_repository.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/home/data/prayer_time_repository.dart';
import '../../features/home/models/prayer_time_model.dart';

/// GEÇİŞ KATMANI: Eski tek veri servisi, artık özellik repository'lerine yönlendirir
/// (`features/*/data/*_repository.dart`, `docs/POSTGRES_GECIS.md` §7.1).
///
/// Yeni kod bunu KULLANMASIN; doğrudan ilgili repository'yi kullansın (ör.
/// `TripRepository.instance`). Tüm çağıranlar taşınınca (P7) dosya silinir. Koleksiyon
/// erişicileri ([usersCollection] vb.) yalnız Firebase'e özgü eski kod içindir.
class FirestoreService {
  FirestoreService._();
  static final FirestoreService instance = FirestoreService._();
  factory FirestoreService() => instance;

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ---------------------------------------------------------------- koleksiyonlar (yalnız Firebase)
  CollectionReference<Map<String, dynamic>> get usersCollection => _db.collection('users');
  CollectionReference<Map<String, dynamic>> get agenciesCollection => _db.collection('agencies');
  CollectionReference<Map<String, dynamic>> get tripsCollection => _db.collection('trips');
  CollectionReference<Map<String, dynamic>> get hotelsCollection => _db.collection('hotels');
  CollectionReference<Map<String, dynamic>> get roomsCollection => _db.collection('rooms');
  CollectionReference<Map<String, dynamic>> get eventsCollection => _db.collection('events');
  CollectionReference<Map<String, dynamic>> get currenciesCollection => _db.collection('currencies');
  CollectionReference<Map<String, dynamic>> get notificationsCollection => _db.collection('notifications');
  CollectionReference<Map<String, dynamic>> get tripManagersCollection => _db.collection('trip_managers');

  UserRepository get _users => UserRepository.instance;
  AgencyRepository get _agencies => AgencyRepository.instance;
  TripRepository get _trips => TripRepository.instance;
  HotelRepository get _hotels => HotelRepository.instance;
  RoomRepository get _rooms => RoomRepository.instance;
  EventRepository get _events => EventRepository.instance;
  CurrencyRepository get _currencies => CurrencyRepository.instance;
  NotificationRepository get _notifications => NotificationRepository.instance;
  PrayerTimeRepository get _prayers => PrayerTimeRepository.instance;

  // ---------------------------------------------------------------- kullanıcılar
  Future<UserModel?> getUserByToken(String userId) => _users.getUserById(userId);
  Future<UserModel?> getUserByTc(String tc, {String? agencyId}) => _users.getUserByTc(tc, agencyId: agencyId);
  Future<List<UserModel>> getAllUsers() => _users.getAllUsers();
  Future<List<UserModel>> getUsersByAgency(String agencyId) => _users.getUsersByAgency(agencyId);
  Future<String> createOrUpdateUser(UserModel user, {bool? isNew}) => _users.createOrUpdateUser(user, isNew: isNew);
  Future<void> updateUserFields(String userId, Map<String, dynamic> fields) => _users.updateUserFields(userId, fields);
  Future<void> updateUserAssignments(
    String userId, {
    required String city,
    String? tripId,
    String? hotelId,
    String? roomId,
  }) => _users.updateUserAssignments(userId, city: city, tripId: tripId, hotelId: hotelId, roomId: roomId);
  Future<void> deleteUser(String userId) => _users.deleteUser(userId);
  Future<void> updateUserFcmToken(String userId, String token) => _users.updateUserFcmToken(userId, token);
  Future<void> logoutUserFcmToken(String userId) => _users.logoutUserFcmToken(userId);

  // ---------------------------------------------------------------- acenteler
  Future<List<AgencyModel>> getAgencies() => _agencies.getAgencies();
  Future<AgencyModel?> getAgencyById(String id) => _agencies.getAgencyById(id);
  Future<String> createAgency(AgencyModel agency) => _agencies.createAgency(agency);
  Future<void> updateAgency(String id, Map<String, dynamic> fields) => _agencies.updateAgency(id, fields);
  Future<void> deleteAgency(String id) => _agencies.deleteAgency(id);

  // ---------------------------------------------------------------- seferler
  Future<List<TripModel>> getTrips() => _trips.getTrips();
  Future<List<TripModel>> getTripsByAgency(String agencyId) => _trips.getTripsByAgency(agencyId);
  Future<TripModel?> getTripById(String id) => _trips.getTripById(id);
  Future<String> createTrip(TripModel trip) => _trips.createTrip(trip);
  Future<void> updateTrip(TripModel trip) => _trips.updateTrip(trip);
  Future<void> deleteTrip(String tripId, {String? agencyId}) => _trips.deleteTrip(tripId, agencyId: agencyId);
  Future<List<String>> getTripManagerIds(String tripId, {String? agencyId}) =>
      _trips.getTripManagerIds(tripId, agencyId: agencyId);
  Future<Map<String, List<String>>> getAllTripManagers({String? agencyId}) =>
      _trips.getAllTripManagers(agencyId: agencyId);
  Future<void> assignTripManager(String tripId, String userId, {required String agencyId}) =>
      _trips.assignTripManager(tripId, userId, agencyId: agencyId);
  Future<void> removeTripManager(String tripId, String userId, {required String agencyId}) =>
      _trips.removeTripManager(tripId, userId, agencyId: agencyId);

  // ---------------------------------------------------------------- oteller ve odalar
  Future<List<HotelModel>> getHotels() => _hotels.getHotels();
  Future<List<HotelModel>> getHotelsByAgency(String agencyId) => _hotels.getHotelsByAgency(agencyId);
  Future<List<HotelModel>> getHotelsByTrip(String agencyId, String tripId) => _hotels.getHotelsByTrip(agencyId, tripId);
  Future<HotelModel?> getHotelById(String id) => _hotels.getHotelById(id);
  Future<String> createHotel(HotelModel hotel) => _hotels.createHotel(hotel);
  Future<void> updateHotel(HotelModel hotel) => _hotels.updateHotel(hotel);
  Future<void> deleteHotel(String hotelId, {String? agencyId}) => _hotels.deleteHotel(hotelId, agencyId: agencyId);
  Future<List<RoomModel>> getRooms() => _rooms.getRooms();
  Future<List<RoomModel>> getRoomsByAgency(String agencyId) => _rooms.getRoomsByAgency(agencyId);
  Future<List<RoomModel>> getRoomsByHotel(String agencyId, String hotelId) => _rooms.getRoomsByHotel(agencyId, hotelId);
  Future<RoomModel?> getRoomById(String id) => _rooms.getRoomById(id);
  Future<String> createRoom(RoomModel room) => _rooms.createRoom(room);
  Future<void> updateRoom(RoomModel room) => _rooms.updateRoom(room);
  Future<void> deleteRoom(String roomId, {String? agencyId}) => _rooms.deleteRoom(roomId, agencyId: agencyId);

  // ---------------------------------------------------------------- etkinlikler
  Future<List<EventModel>> getEventsByAgency(String agencyId, {DateTime? from, DateTime? to}) =>
      _events.getEventsByAgency(agencyId, from: from, to: to);
  Future<List<EventModel>> getEventsByTrips(String agencyId, Iterable<String> tripIds, {DateTime? day}) =>
      _events.getEventsByTrips(agencyId, tripIds, day: day);
  Future<List<EventModel>> getEventsByDate(String agencyId, DateTime day) => _events.getEventsByDate(agencyId, day);
  Future<String> createEvent(EventModel event) => _events.createEvent(event);
  Future<void> updateEvent(EventModel event) => _events.updateEvent(event);
  Future<void> deleteEvent(String id) => _events.deleteEvent(id);

  // ---------------------------------------------------------------- döviz
  void clearCache() => _currencies.clearCache();
  Future<List<CurrencyModel>> getCurrencies() => _currencies.getCurrencies();
  Future<List<CurrencyModel>> getCurrenciesByAgency(String agencyId, {bool forceRefresh = false}) =>
      _currencies.getCurrenciesByAgency(agencyId, forceRefresh: forceRefresh);
  Future<String> createCurrency(CurrencyModel c) => _currencies.createCurrency(c);
  Future<void> updateCurrency(CurrencyModel c) => _currencies.updateCurrency(c);
  Future<void> deleteCurrency(String id) => _currencies.deleteCurrency(id);

  // ---------------------------------------------------------------- ezan vakitleri
  Future<PrayerTimeModel> getPrayerTimeMekkeByToday() => _prayers.getPrayerTimeMekkeByToday();
  Future<PrayerTimeModel> getPrayerTimeMedineByToday() => _prayers.getPrayerTimeMedineByToday();
  static String formatDateToYMD(DateTime d) => PrayerTimeRepository.formatDateToYMD(d);

  // ---------------------------------------------------------------- bildirimler
  Future<List<NotificationModel>> getNotificationsByAgency(String agencyId, {int limit = 3}) =>
      _notifications.getNotificationsByAgency(agencyId, limit: limit);
  Future<List<NotificationModel>> getNotificationsByTrips(
    String agencyId,
    Iterable<String> tripIds, {
    int limit = 50,
  }) => _notifications.getNotificationsByTrips(agencyId, tripIds, limit: limit);
  Future<List<NotificationModel>> getLastNotifications({int limit = 3}) =>
      _notifications.getLastNotifications(limit: limit);
  Future<void> createNotifications({
    required String title,
    required String message,
    required String agencyId,
    List<String> userTokens = const [],
    String? tripId,
  }) => _notifications.createNotifications(
    title: title,
    message: message,
    agencyId: agencyId,
    userTokens: userTokens,
    tripId: tripId,
  );
}
