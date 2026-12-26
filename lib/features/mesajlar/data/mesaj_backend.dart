import '../../../core/backend/backend_config.dart';
import '../../auth/models/user_model.dart';
import 'api_mesaj_backend.dart';
import 'firestore_mesaj_backend.dart';
import 'mesaj_models.dart';

/// Mesajlaşmanın veri erişimi. [MesajService] (okunmamış rozeti, yerel bildirim) ve ekranlar yalnız
/// bu arayüzü kullanır. Firestore ([FirestoreMesajBackend]) ya da PHP API ([ApiMesajBackend],
/// `/v1/sohbetler`); seçim `BackendConfig` (`BACKEND=api` ya da `BACKEND_API_FEATURES=mesajlar`).
abstract class MesajBackend {
  static MesajBackend instance = BackendConfig.pick<MesajBackend>(
    BackendFeature.mesajlar,
    firebase: FirestoreMesajBackend.new,
    api: ApiMesajBackend.new,
  );

  /// Oturum kapandı (dinleyiciler durdurulur; aynı kullanıcı yeniden girince yeniden kurulur).
  Stream<void> oturumKapandi();

  /// Acente grubu (yoksa null).
  Stream<Sohbet?> grup(String agencyId);

  /// Tek sohbet (yoksa ya da okunamıyorsa null).
  Stream<Sohbet?> sohbet(String sohbetId);

  /// Acenteli kullanıcının üyesi olduğu bütün iki kişilik sohbetler (dm + arkadaş), en yeni üstte.
  Stream<List<Sohbet>> uyesiOldugum(String uid);

  /// Arkadaş sohbetleri, en yeni üstte.
  Stream<List<Sohbet>> arkadasSohbetleri(String uid);

  /// Son [limit] mesaj, en yeni üstte.
  Stream<List<Mesaj>> mesajlar(String sohbetId, {int limit = 200});

  /// Acente grubu yoksa oluşturur.
  Future<void> grubuHazirla(String agencyId);

  /// Birebir sohbeti yoksa açar; kimliğini döndürür.
  Future<String> dmAc({
    required String ben,
    required String benAd,
    required String diger,
    required String digerAd,
    required String agencyId,
  });

  /// [id] verilirse mesaj bu kimlikle yazılır (internetsiz gönderilip sonradan sunucuya çıkan
  /// mesaj: alıcıda ağdan gelen kopyayla aynı kimlik, iki kez görünmez). [yazildi] o zamanki saat.
  Future<void> gonder({
    required String sohbetId,
    required String ben,
    required String benAd,
    required String metin,
    double? lat,
    double? lng,
    required String onizleme,
    String? id,
    DateTime? yazildi,
  });

  Future<void> okundu(String sohbetId, String ben);

  Future<void> sil(String sohbetId, String mesajId);

  /// Birebir başlatılabilecek kişiler (yeni sohbet seçicisi): acente admini/genel yönetici kendi
  /// acentesini, rehber atandığı hacıları; herkes kendi rehberini görür. Esnaf ve kendisi hariç.
  Future<List<UserModel>> kisiler(UserModel ben);
}
