import '../models/agency_model.dart';
import 'firebase_agency_repository.dart';

/// Acenteler (`agencies`). Okuma kurala göre, yazma yalnız süper admin.
abstract class AgencyRepository {
  static AgencyRepository instance = FirebaseAgencyRepository();

  /// Ada göre sıralı.
  Future<List<AgencyModel>> getAgencies();

  Future<AgencyModel?> getAgencyById(String id);

  /// Yeni acentenin kimliğini döner.
  Future<String> createAgency(AgencyModel agency);

  Future<void> updateAgency(String id, Map<String, dynamic> fields);

  /// Kalıcı silme yoktur: acente pasife alınır (`is_active: false`).
  Future<void> deleteAgency(String id);
}
