import '../../../core/backend/backend_config.dart';
import 'api_arkadas_backend.dart';
import 'firestore_arkadas_backend.dart';
import 'mesaj_models.dart';

/// Arkadaş isteği ('bekliyor') ya da arkadaşlık ('kabul'): ilişkisel karşılığı
/// `arkadasliklar(a, b, isteyen, durum)` tablosunda bir satır. Her zaman [a] < [b].
class Arkadaslik {
  const Arkadaslik({
    required this.id,
    required this.a,
    required this.b,
    required this.adlar,
    required this.isteyen,
    required this.kabul,
  });

  final String id;
  final String a;
  final String b;
  final Map<String, String> adlar;
  final String isteyen;
  final bool kabul;

  String digeri(String ben) => a == ben ? b : a;
  String digerAd(String ben) => adlar[digeri(ben)] ?? '';

  /// Bana gelen, henüz yanıtlamadığım istek.
  bool gelenIstek(String ben) => !kabul && isteyen != ben;
}

/// Arkadaş kodundan bulunan kişi.
typedef KodSahibi = ({String uid, String ad, String kod});

/// [ArkadasBackend.istekGonder] sonucu.
enum IstekSonucu { gonderildi, kabulEdildi, zatenArkadas, zatenGonderildi }

/// Profilde ad olmadığı için kod/istek oluşturulamıyor.
class AdEksik implements Exception {}

/// Arkadaş kodu ve arkadaşlık işlemleri. Ekranlar yalnız bu arayüzü kullanır. Firestore ya da
/// PHP API ([ApiArkadasBackend]); seçim `BackendConfig` (`BACKEND_API_FEATURES=arkadas`).
abstract class ArkadasBackend {
  static ArkadasBackend instance = BackendConfig.pick<ArkadasBackend>(
    BackendFeature.arkadas,
    firebase: FirestoreArkadasBackend.new,
    api: ApiArkadasBackend.new,
  );

  /// Karışan karakterler yok (0/O, 1/I/L). Sunucu kurallarındaki desenle aynı.
  static const alfabe = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const kodUzunlugu = 8;

  /// Kullanıcının yazdığı kodu sadeleştirir (boşluk/tire silinir, büyük harf).
  static String sadelestir(String girdi) => girdi.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// "ABCD 2345": okunması kolay yazım.
  static String bicimle(String kod) => kod.length == kodUzunlugu ? '${kod.substring(0, 4)} ${kod.substring(4)}' : kod;

  /// İki kullanıcının arkadaş sohbetinin kimliği.
  static String sohbetId(String x, String y) {
    final l = [x, y]..sort();
    return 'ar_${l[0]}_${l[1]}';
  }

  /// Kullanıcının kodu; yoksa oluşturur.
  Future<String> kodum(String uid);

  /// Eski kodu iptal edip yenisini üretir.
  Future<String> yeniKod(String uid);

  /// Koda ait kişi; yoksa null.
  Future<KodSahibi?> ara(String kod);

  Future<IstekSonucu> istekGonder(String ben, KodSahibi hedef);

  Future<void> kabulEt(String id);

  /// Reddetme, isteği geri çekme ve arkadaşlıktan çıkarma.
  Future<void> sil(String id);

  /// Kullanıcının bütün istek ve arkadaşlıkları (canlı).
  Stream<List<Arkadaslik>> arkadasliklar(String uid);

  /// Arkadaş sohbetleri (canlı, en yeni üstte).
  Stream<List<Sohbet>> sohbetler(String uid);

  /// Bu sohbetin arkadaşlığı sürüyor mu (yeni mesaj yazılabilir mi)?
  Stream<bool> arkadasMi(String sohbetId);

  /// Arkadaşla sohbeti yoksa açar; kimliğini döndürür.
  Future<String> sohbetAc(String ben, Arkadaslik a);

  /// Hesap silinirken: arkadaş kodu ve arkadaşlıklar kaldırılır.
  Future<void> hesapVerileriniSil(String uid);
}
