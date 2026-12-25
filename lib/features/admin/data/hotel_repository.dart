import '../models/hotel_model.dart';
import 'firebase_hotel_repository.dart';

/// Oteller (`hotels`).
abstract class HotelRepository {
  static HotelRepository instance = FirebaseHotelRepository();

  /// Yalnız global yöneticiler. Ada göre sıralı.
  Future<List<HotelModel>> getHotels();

  Future<List<HotelModel>> getHotelsByAgency(String agencyId);

  /// Seferin otelleri (rehber de okuyabilir).
  Future<List<HotelModel>> getHotelsByTrip(String agencyId, String tripId);

  Future<HotelModel?> getHotelById(String id);

  Future<String> createHotel(HotelModel hotel);

  Future<void> updateHotel(HotelModel hotel);

  /// Oteli siler: odaları ve kullanıcıların otel/oda atamaları da kaldırılır.
  Future<void> deleteHotel(String hotelId, {String? agencyId});
}
