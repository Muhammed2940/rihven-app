import '../../../core/backend/backend_config.dart';
import '../../auth/models/user_model.dart';
import '../models/hatim_group.dart';
import '../models/hatim_part.dart';
import 'api_hatim_backend.dart';
import 'firestore_hatim_backend.dart';

/// Kullanıcıya gösterilecek, çevrilmiş hata.
class HatimException implements Exception {
  final String message;
  const HatimException(this.message);
  @override
  String toString() => message;
}

/// Toplu Hatim veri erişimi. Ekranlar [HatimService] üzerinden kullanır. Firestore
/// ([FirestoreHatimBackend]) ya da PHP API ([ApiHatimBackend], `/v1/hatim`); seçim
/// `BackendConfig` (`BACKEND_API_FEATURES=hatim`). Bütün hatalar [HatimException] olarak gelir.
abstract class HatimBackend {
  static HatimBackend instance = BackendConfig.pick<HatimBackend>(
    BackendFeature.hatim,
    firebase: FirestoreHatimBackend.new,
    api: ApiHatimBackend.new,
  );

  /// Üyesi olduğum gruplar, `updated_at` azalan.
  Stream<List<HatimGroup>> myGroups(String uid);

  /// Keşfet: herkese açık gruplar + acentemin grupları; üyesi olduklarım hariç.
  Stream<List<HatimGroup>> discover(String uid, String? agencyId);

  Stream<HatimGroup?> group(String gid);

  /// Verilen turun parçaları, parça numarasına göre.
  Stream<Map<int, HatimPart>> parts(String gid, int round);

  Future<String> create({
    required UserModel me,
    required String name,
    required String niyet,
    required String unit,
    required bool isPublic,
    DateTime? deadline,
  });

  Future<void> join(HatimGroup g, UserModel me);

  Future<void> leave(HatimGroup g, UserModel me);

  Future<void> edit(HatimGroup g, {required String name, required String niyet, required bool isPublic, DateTime? deadline});

  Future<void> delete(HatimGroup g);

  Future<void> startNewRound(HatimGroup g, UserModel me);

  Future<void> takePart(String gid, int n, UserModel me);

  Future<void> releasePart(HatimGroup g, HatimPart p, UserModel me);

  Future<void> markDone(String gid, int n, UserModel me);

  Future<void> kick(HatimGroup g, String uid, UserModel me);

  /// Hesap silinirken: alınmış parçalarım bırakılır; sahibi olduğum gruplar silinir, diğerlerinden ayrılırım.
  Future<void> cleanupForAccountDeletion(UserModel me);

  /// Herkese açık grubu şikayet eder (sebepler: `HatimModerasyon.sebepler`).
  Future<void> report({
    required String reporterUid,
    required String groupId,
    required String groupName,
    required String ownerUid,
    required String sebep,
    String not = '',
  });
}
