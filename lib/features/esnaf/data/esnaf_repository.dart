import '../../auth/models/user_model.dart';
import '../models/coupon.dart';
import '../models/point_adjustment.dart';
import '../models/shop_review.dart';
import '../models/shop_token.dart';
import '../models/shop_transaction.dart';
import 'firebase_esnaf_repository.dart';

/// Esnaf paneli ve misafir cüzdanı verisi: tek kullanımlık QR kodu, alışveriş kaydı, iptal, puan,
/// kupon, değerlendirme. Firebase: [FirebaseEsnafRepository] (kurallar `firestore.rules`);
/// API: `ApiEsnafRepository` (`/v1/shop-*`, `/v1/me/wallet`; hesap SUNUCUDA). Seçim `esnaf_providers.dart`.
abstract class EsnafRepository {
  static EsnafRepository instance = FirebaseEsnafRepository();

  /// Oturumdaki kullanıcının uid'i ('' = yok).
  String get currentUid;

  // ---------------------------------------------------------------- misafir
  /// Yeni tek kullanımlık kod. API modunda ad kısaltma, acente adı ve puan bakiyesini sunucu yazar.
  Future<ShopToken> createToken({
    required UserModel guest,
    String agencyName = '',
    String tripName = '',
    int pointsAvailable = 0,
    String couponId = '',
  });

  /// Misafir ekranı kodu dinler: esnaf kullanınca `used` true olur.
  Stream<ShopToken?> watchToken(String id);

  Stream<ShopTransaction?> watchTransaction(String id);

  /// Misafirin tüm alışverişleri (yeniden eskiye).
  Stream<List<ShopTransaction>> guestTransactions(String guestUid);

  /// Puan bakiyesi = alışverişler (kazanılan − harcanan, iptaller hariç) + elle puan hareketleri.
  Future<int> guestPointsBalance(String guestUid);

  /// Misafirin elle puan hareketleri (yeniden eskiye).
  Stream<List<PointAdjustment>> guestAdjustments(String guestUid);

  /// Misafirin şu an kullanabileceği kuponlar ([shopId] verilirse o dükkanda geçerli olanlar).
  Future<List<Coupon>> usableCoupons(UserModel guest, {String? shopId});

  /// Oturumdaki misafirin YENİ alışverişleri (abonelikten sonra açılanlar; ilk görüntü yayılmaz).
  /// Uygulama içi bildirim (`WalletWatcher`) için.
  Stream<ShopTransaction> newGuestTransactions();

  // ---------------------------------------------------------------- değerlendirme
  Stream<Map<String, ShopReview>> guestReviews(String guestUid);

  Stream<Map<String, ShopReview>> shopReviews(String shopId);

  /// Bir kez yazılır (kimlik = işlem id); ikinci deneme reddedilir.
  Future<void> submitReview(ShopReview review);

  // ---------------------------------------------------------------- esnaf
  /// QR'dan okunan kod. Bulunamazsa null.
  Future<ShopToken?> fetchToken(String id);

  /// Kupon (esnaf okuyabilir). Yoksa null.
  Future<Coupon?> fetchCoupon(String code);

  /// İşlemi kaydeder ve kodu "kullanıldı" yapar. Dönen kayıt KAYDEDİLEN işlemdir: API modunda
  /// indirim, kupon, net ve puan sunucuda hesaplanır, [tx] içindeki hesap alanları yok sayılır.
  Future<ShopTransaction> recordTransaction({required ShopToken token, required ShopTransaction tx, Coupon? coupon});

  Future<void> cancelTransaction(String id, String reason);

  /// Dükkanın işlemleri; [from] verilirse o andan sonrası.
  Stream<List<ShopTransaction>> shopTransactions(String shopId, {DateTime? from, int limit = 300});

  // ---------------------------------------------------------------- yönetici
  /// Acentenin misafirlerinin harcamaları ('' = tüm acenteler: süper admin ve muhasebe).
  Future<List<ShopTransaction>> agencyTransactions(String agencyId, {DateTime? from});
}
