import '../models/user_model.dart';
import 'firebase_user_repository.dart';

/// Kullanıcı kayıtları (`users`). Ekranlar ve provider'lar yalnız bu arayüzü kullanır; API'ye
/// geçişte `api_user_repository.dart` yazılır ve `auth_providers.dart` içinde seçilir.
///
/// Yetki sunucuda (kurallar / Policy). Misafir ve yönetici sorguları `agency_id` içermelidir
/// (…ByAgency); filtresiz yöntemler yalnız global yöneticiler içindir.
abstract class UserRepository {
  static UserRepository instance = FirebaseUserRepository();

  /// Kullanıcı (belge id'si = Auth uid). Yoksa null.
  Future<UserModel?> getUserById(String id);

  Future<UserModel?> getUserByTc(String tc, {String? agencyId});

  /// Yalnız global yöneticiler.
  Future<List<UserModel>> getAllUsers();

  Future<List<UserModel>> getUsersByAgency(String agencyId);

  /// [user.id] boşsa yeni kimlikle oluşturur; yeni kullanıcılarda id Auth uid'sidir ([isNew]
  /// true verilir ki `created_at` yazılsın). Kaydın kimliğini döner.
  Future<String> createOrUpdateUser(UserModel user, {bool? isNew});

  /// Alanları birleştirerek günceller (`updated_at` sunucuda yazılır).
  Future<void> updateUserFields(String userId, Map<String, dynamic> fields);

  /// Alanları kaldırır (Firestore'da `FieldValue.delete()`, SQL'de NULL).
  Future<void> clearUserFields(String userId, Iterable<String> keys);

  /// [city] 'Mekke' veya 'Medine'. Null değerler atamayı kaldırır.
  Future<void> updateUserAssignments(
    String userId, {
    required String city,
    String? tripId,
    String? hotelId,
    String? roomId,
  });

  Future<void> deleteUser(String userId);

  /// Push jetonu. API'de `POST /push/devices` karşılığıdır (P6).
  Future<void> updateUserFcmToken(String userId, String token);

  /// Çıkışta push jetonunu kaldırır.
  Future<void> logoutUserFcmToken(String userId);
}
