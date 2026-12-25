import 'package:flutter/foundation.dart';

import '../../../common/services/push_device_service.dart';
import '../../../common/services/notification_topic_service.dart';
import '../../admin/models/hotel_model.dart';
import '../../admin/models/room_model.dart';
import '../../admin/models/trip_model.dart';
import '../../auth/models/user_model.dart';
import '../data/rehber_scope.dart';
import '../rehber_strings.dart';
import '../../admin/data/hotel_repository.dart';
import '../../admin/data/room_repository.dart';
import '../../admin/data/trip_repository.dart';

/// Rehber panelinin verisi: atandığı seferler, otelleri, odaları ve hacıları.
///
/// Tüm okumalar rehber kurallarına uygun, tek tek ya da eşitlik filtreli yapılır
/// (bkz. [RehberScope]); acente geneli liste okunmaz.
class RehberProvider extends ChangeNotifier {
  RehberProvider._();

  /// Tek örnek: rehber ekranları `ChangeNotifierProvider.value` ile bunu kullanır
  /// (main.dart'a sağlayıcı eklemeden).
  static final RehberProvider instance = RehberProvider._();

  UserModel? _user;
  List<TripModel> trips = [];
  List<HotelModel> hotels = [];
  List<RoomModel> rooms = [];

  /// Atanmış hacılar (sefer bazlı + kişi bazlı), ada göre sıralı.
  List<UserModel> guests = [];

  /// Kişi bazlı (`rehber_uid`) atanmış hacıların uid'leri.
  Set<String> directGuestIds = {};

  /// Hacılarım ekranında seçili sefer (null: tümü).
  String? selectedTripId;

  bool isLoading = false;
  String? error;
  String? _loadedFor;

  UserModel? get user => _user;
  String get agencyId => _user?.agencyId ?? '';
  Set<String> get tripIds => trips.map((t) => t.id).toSet();

  Future<void> ensureLoaded(UserModel? user) async {
    if (isLoading || (user != null && _loadedFor == user.id)) return;
    await load(user);
  }

  Future<void> refresh() => load(_user);

  Future<void> load(UserModel? user) async {
    _user = user;
    if (user == null || !user.isRehber) return;
    final a = user.agencyId ?? '';
    if (a.isEmpty) {
      error = RehberStrings.noAgency;
      notifyListeners();
      return;
    }
    if (_loadedFor != user.id) {
      // Başka hesabın verisi bir an bile görünmesin.
      trips = [];
      hotels = [];
      rooms = [];
      guests = [];
      directGuestIds = {};
      selectedTripId = null;
    }
    isLoading = true;
    error = null;
    notifyListeners();
    final oldTrips = List.of(RehberScope.lastTripIds);
    try {
      final ids = await RehberScope.tripIds(user.id, a);
      final loadedTrips =
          (await Future.wait(ids.map((id) => _safe(() => TripRepository.instance.getTripById(id))))).whereType<TripModel>().toList()
            ..sort((x, y) => (x.startDate ?? DateTime(2100)).compareTo(y.startDate ?? DateTime(2100)));

      // Hacılar: her seferin Mekke ve Medine ataması + kişi bazlı atananlar.
      final byId = <String, UserModel>{};
      for (final t in ids) {
        for (final g in await _safe(() => RehberScope.tripGuests(t, a)) ?? const <UserModel>[]) {
          byId[g.id] = g;
        }
      }
      final direct = await _safe(() => RehberScope.directGuests(user.id, a)) ?? const <UserModel>[];
      directGuestIds = {for (final g in direct) g.id};
      for (final g in direct) {
        byId[g.id] = g;
      }
      final loadedGuests = byId.values.where((u) => u.userType == UserType.misafir).toList()
        ..sort((x, y) => x.userName.toLowerCase().compareTo(y.userName.toLowerCase()));

      // Oteller: seferin otelleri + hacıların atandığı (sefere bağlanmamış) oteller.
      final hotelMap = <String, HotelModel>{};
      for (final t in ids) {
        for (final h in await _safe(() => HotelRepository.instance.getHotelsByTrip(a, t)) ?? const <HotelModel>[]) {
          hotelMap[h.id] = h;
        }
      }
      final guestHotelIds = {
        for (final g in loadedGuests) ...[g.mekkeOtelId, g.medineOtelId],
      }.whereType<String>().where((id) => id.isNotEmpty && !hotelMap.containsKey(id));
      for (final id in guestHotelIds) {
        final h = await _safe(() => HotelRepository.instance.getHotelById(id));
        if (h != null) hotelMap[h.id] = h;
      }

      // Odalar: otellerin odaları + hacıların atandığı (listede olmayan) odalar.
      final roomMap = <String, RoomModel>{};
      for (final h in hotelMap.keys) {
        for (final r in await _safe(() => RoomRepository.instance.getRoomsByHotel(a, h)) ?? const <RoomModel>[]) {
          roomMap[r.id] = r;
        }
      }
      final guestRoomIds = {
        for (final g in loadedGuests) ...[g.mekkeOdaId, g.medineOdaId],
      }.whereType<String>().where((id) => id.isNotEmpty && !roomMap.containsKey(id));
      for (final id in guestRoomIds) {
        final r = await _safe(() => RoomRepository.instance.getRoomById(id));
        if (r != null) roomMap[r.id] = r;
      }

      trips = loadedTrips;
      guests = loadedGuests;
      hotels = hotelMap.values.toList()..sort((x, y) => x.name.compareTo(y.name));
      rooms = roomMap.values.toList();
      if (selectedTripId != null && !tripIds.contains(selectedTripId)) selectedTripId = null;
      _loadedFor = user.id;

      // Sefer listesi değiştiyse `trip_<id>` topic aboneliklerini güncelle.
      if (!setEquals(oldTrips.toSet(), ids.toSet())) {
        if (PushDeviceService.instance.usesTopics) NotificationTopicService().updateGuideTrips(user, oldTrips, ids).ignore();
      }
    } catch (e) {
      debugPrint('RehberProvider.load: $e');
      error = RehberStrings.loadFailed;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  static Future<T?> _safe<T>(Future<T?> Function() f) async {
    try {
      return await f().timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('RehberProvider: $e');
      return null;
    }
  }

  void selectTrip(String? id) {
    selectedTripId = id;
    notifyListeners();
  }

  // ------------------------------------------------------------ yardımcılar
  TripModel? tripById(String? id) => _first(trips, (t) => t.id == id);
  HotelModel? hotelById(String? id) => _first(hotels, (h) => h.id == id);
  RoomModel? roomById(String? id) => _first(rooms, (r) => r.id == id);

  /// Seferin hacıları (Mekke ya da Medine ataması).
  List<UserModel> guestsOfTrip(String tripId) =>
      guests.where((u) => u.mekkeSeferiId == tripId || u.medineSeferiId == tripId).toList();

  /// Seçili sefere göre hacılar (null: hepsi).
  List<UserModel> get visibleGuests => selectedTripId == null ? guests : guestsOfTrip(selectedTripId!);

  /// Seferin otelleri: `trip_id` bağlı oteller + seferdeki hacıların otelleri.
  List<HotelModel> hotelsOfTrip(String tripId) {
    final ids = <String>{
      for (final h in hotels)
        if (h.tripId == tripId) h.id,
      for (final g in guests) ...[
        if (g.mekkeSeferiId == tripId && (g.mekkeOtelId ?? '').isNotEmpty) g.mekkeOtelId!,
        if (g.medineSeferiId == tripId && (g.medineOtelId ?? '').isNotEmpty) g.medineOtelId!,
      ],
    };
    return hotels.where((h) => ids.contains(h.id)).toList();
  }

  List<RoomModel> roomsOfHotel(String hotelId) {
    final list = rooms.where((r) => r.hotelId == hotelId).toList();
    list.sort((a, b) {
      final na = int.tryParse(a.roomNumber), nb = int.tryParse(b.roomNumber);
      if (na != null && nb != null) return na.compareTo(nb);
      return a.roomNumber.compareTo(b.roomNumber);
    });
    return list;
  }

  List<UserModel> usersInRoom(String roomId) =>
      guests.where((u) => u.mekkeOdaId == roomId || u.medineOdaId == roomId).toList();

  static T? _first<T>(List<T> list, bool Function(T) test) {
    for (final e in list) {
      if (test(e)) return e;
    }
    return null;
  }

  void clear() {
    _user = null;
    trips = [];
    hotels = [];
    rooms = [];
    guests = [];
    directGuestIds = {};
    selectedTripId = null;
    _loadedFor = null;
    error = null;
    notifyListeners();
  }
}
