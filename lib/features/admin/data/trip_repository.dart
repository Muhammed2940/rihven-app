import '../models/trip_model.dart';
import 'firebase_trip_repository.dart';

/// Seferler (`trips`) ve sefer yöneticileri/rehberleri (`trip_managers`).
abstract class TripRepository {
  static TripRepository instance = FirebaseTripRepository();

  /// Yalnız global yöneticiler. Başlangıç tarihine göre sıralı.
  Future<List<TripModel>> getTrips();

  Future<List<TripModel>> getTripsByAgency(String agencyId);

  Future<TripModel?> getTripById(String id);

  Future<String> createTrip(TripModel trip);

  Future<void> updateTrip(TripModel trip);

  /// Seferi siler: kullanıcı atamaları ve sefer yöneticisi kayıtları da kaldırılır.
  Future<void> deleteTrip(String tripId, {String? agencyId});

  // ---------------------------------------------------------------- sefer yöneticileri
  Future<List<String>> getTripManagerIds(String tripId, {String? agencyId});

  /// trip_id -> [user_id] eşlemesi.
  Future<Map<String, List<String>>> getAllTripManagers({String? agencyId});

  /// Sefere yönetici/rehber atar (kayıt kimliği `${tripId}_${userId}`). Varsa dokunulmaz.
  Future<void> assignTripManager(String tripId, String userId, {required String agencyId});

  Future<void> removeTripManager(String tripId, String userId, {required String agencyId});
}
