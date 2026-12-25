import '../models/room_model.dart';
import 'firebase_room_repository.dart';

/// Odalar (`rooms`).
abstract class RoomRepository {
  static RoomRepository instance = FirebaseRoomRepository();

  /// Yalnız global yöneticiler. Oda numarasına göre sıralı.
  Future<List<RoomModel>> getRooms();

  Future<List<RoomModel>> getRoomsByAgency(String agencyId);

  /// Otelin odaları (rehber de okuyabilir).
  Future<List<RoomModel>> getRoomsByHotel(String agencyId, String hotelId);

  Future<RoomModel?> getRoomById(String id);

  Future<String> createRoom(RoomModel room);

  Future<void> updateRoom(RoomModel room);

  /// Odayı siler: kullanıcıların oda atamaları da kaldırılır.
  Future<void> deleteRoom(String roomId, {String? agencyId});
}
