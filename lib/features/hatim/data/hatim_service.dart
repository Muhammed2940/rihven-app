import '../../auth/models/user_model.dart';
import '../models/hatim_group.dart';
import '../models/hatim_part.dart';
import 'hatim_backend.dart';

export 'hatim_backend.dart' show HatimException;

/// Toplu Hatim veri katmanı (ekranların kullandığı yüz). Yazılan her alan tool/HATIM_SEMA.md
/// sözleşmesine uyar; asıl iş [HatimBackend] uygulamasında (Firestore ya da PHP API). Bütün
/// hatalar çevrilmiş [HatimException] olarak gelir.
class HatimService {
  HatimService({HatimBackend? backend}) : _backend = backend;

  final HatimBackend? _backend;
  HatimBackend get _b => _backend ?? HatimBackend.instance;

  /// Kuralla / sunucuyla aynı süreler (firestore.rules TOPLU HATİM, HatimService.php).
  static const createCooldown = Duration(seconds: 60);
  static const rejoinCooldown = Duration(seconds: 30);
  static const minReadTime = Duration(seconds: 60);

  Stream<List<HatimGroup>> myGroups(String uid) => _b.myGroups(uid);

  Stream<List<HatimGroup>> discover(String uid, String? agencyId) => _b.discover(uid, agencyId);

  Stream<HatimGroup?> group(String gid) => _b.group(gid);

  Stream<Map<int, HatimPart>> parts(String gid, int round) => _b.parts(gid, round);

  /// Yeni grup; oluşan gid'i döner. Hız sınırı: aynı kişi 60 sn'de bir grup açar.
  Future<String> create({
    required UserModel me,
    required String name,
    required String niyet,
    required String unit,
    required bool isPublic,
    DateTime? deadline,
  }) => _b.create(me: me, name: name, niyet: niyet, unit: unit, isPublic: isPublic, deadline: deadline);

  Future<void> join(HatimGroup g, UserModel me) => _b.join(g, me);

  Future<void> leave(HatimGroup g, UserModel me) => _b.leave(g, me);

  /// Sahip: ad, niyet, hedef tarih, görünürlük. Tarih kaldırılırsa alan silinir.
  Future<void> edit(HatimGroup g, {required String name, required String niyet, required bool isPublic, DateTime? deadline}) =>
      _b.edit(g, name: name, niyet: niyet, isPublic: isPublic, deadline: deadline);

  /// Sahip, genel yönetici veya grubun acentesinin admini.
  Future<void> delete(HatimGroup g) => _b.delete(g);

  /// Sahip (veya admin), grup tamamlanmışken yeni tur başlatır.
  Future<void> startNewRound(HatimGroup g, UserModel me) => _b.startNewRound(g, me);

  /// Parça alır; başkası aldıysa ya da kota dolduysa [HatimException].
  Future<void> takePart(String gid, int n, UserModel me) => _b.takePart(gid, n, me);

  /// Alınmış (bitmemiş) parçayı boşa çıkarır.
  Future<void> releasePart(HatimGroup g, HatimPart p, UserModel me) => _b.releasePart(g, p, me);

  /// "Bitirdim": alındıktan en az 60 sn sonra; aynı parça iki kez sayılmaz.
  Future<void> markDone(String gid, int n, UserModel me) => _b.markDone(gid, n, me);

  /// Sahip (veya genel admin) bir üyeyi çıkarır; üyenin bu turdaki alınmış parçaları boşalır.
  Future<void> kick(HatimGroup g, String uid, UserModel me) => _b.kick(g, uid, me);

  /// Bireysel hesap silme için temizlik. SIKI: başarısızsa [HatimException]; çağıran hesabı silmez.
  Future<void> cleanupForAccountDeletion(UserModel me) => _b.cleanupForAccountDeletion(me);
}
