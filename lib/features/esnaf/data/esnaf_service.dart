import '../../auth/models/user_model.dart';
import '../esnaf_config.dart';
import '../models/coupon.dart';
import '../models/point_adjustment.dart';
import '../models/shop_review.dart';
import '../models/shop_token.dart';
import '../models/shop_transaction.dart';
import 'esnaf_repository.dart';

/// Esnaf paneli ve cüzdan: ekranların kullandığı giriş noktası. Veri erişimi
/// [EsnafRepository.instance] üzerinden (Firebase ya da PHP API, `esnaf_providers.dart`).
/// Saf hesap yardımcıları (ad kısaltma, bakiye formülü, hesap tablosu) burada kalır.
class EsnafService {
  EsnafService._();
  static final instance = EsnafService._();

  EsnafRepository get _repo => EsnafRepository.instance;

  /// Oturumdaki kullanıcının uid'i (kasiyer kaydı için; API modunda sunucu kendisi yazar).
  String get currentUid => _repo.currentUid;

  // ------------------------------------------------------------------ misafir
  /// "Ayşe Demir" → "Ayşe D." (esnaf misafirin tam adını görmez).
  static String shortName(String full) {
    final parts = full.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'Misafir';
    if (parts.length == 1) return parts.first;
    return '${parts.sublist(0, parts.length - 1).join(' ')} ${parts.last.characters1}.';
  }

  /// Yeni tek kullanımlık kod üretir.
  Future<ShopToken> createToken({
    required UserModel guest,
    String agencyName = '',
    String tripName = '',
    int pointsAvailable = 0,
    String couponId = '',
  }) =>
      _repo.createToken(
        guest: guest,
        agencyName: agencyName,
        tripName: tripName,
        pointsAvailable: pointsAvailable,
        couponId: couponId,
      );

  /// Misafir ekranı kodu dinler: esnaf kullanınca `used` true olur.
  Stream<ShopToken?> watchToken(String id) => _repo.watchToken(id);

  Stream<ShopTransaction?> watchTransaction(String id) => _repo.watchTransaction(id);

  /// Misafirin tüm alışverişleri (yeniden eskiye).
  Stream<List<ShopTransaction>> guestTransactions(String guestUid) => _repo.guestTransactions(guestUid);

  /// Puan bakiyesi = alışverişler (kazanılan − harcanan, iptaller hariç)
  /// + süper adminin elle yaptığı puan hareketleri (`point_adjustments`).
  Future<int> guestPointsBalance(String guestUid) => _repo.guestPointsBalance(guestUid);

  /// Bakiye formülü tek yerde: işlem puanları + elle hareketler.
  static int balanceOf(Iterable<ShopTransaction> txs, Iterable<PointAdjustment> adjustments) =>
      TransactionSummary.of(txs).pointsBalance + adjustments.fold<int>(0, (s, a) => s + a.points);

  /// Misafirin elle puan hareketleri (yeniden eskiye).
  Stream<List<PointAdjustment>> guestAdjustments(String guestUid) => _repo.guestAdjustments(guestUid);

  /// Yeniden eskiye sıralama (tarihsiz kayıt en üstte).
  static int newestFirst(PointAdjustment a, PointAdjustment b) =>
      (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100));

  // ------------------------------------------------------------------ kupon (misafir)
  /// Misafirin şu an kullanabileceği kuponlar: aktif, acentesine açık, tarih içinde,
  /// tükenmemiş ve daha önce kullanmadığı. [shopId] verilirse yalnız o dükkanda geçerli olanlar.
  Future<List<Coupon>> usableCoupons(UserModel guest, {String? shopId}) => _repo.usableCoupons(guest, shopId: shopId);

  // ------------------------------------------------------------------ değerlendirme
  /// Misafirin verdiği değerlendirmeler (işlem id → değerlendirme).
  Stream<Map<String, ShopReview>> guestReviews(String guestUid) => _repo.guestReviews(guestUid);

  /// Dükkanın aldığı değerlendirmeler (esnaf yalnız kendi dükkanını okur).
  Stream<Map<String, ShopReview>> shopReviews(String shopId) => _repo.shopReviews(shopId);

  /// Bir kez yazılır (belge id = işlem id); ikinci deneme reddedilir.
  Future<void> submitReview(ShopReview review) => _repo.submitReview(review);

  // ------------------------------------------------------------------ esnaf
  /// QR'dan okunan kodu getirir. Bulunamazsa null.
  Future<ShopToken?> fetchToken(String id) => _repo.fetchToken(id);

  /// Kupon belgesi (esnaf okuyabilir). Yoksa null.
  Future<Coupon?> fetchCoupon(String code) => _repo.fetchCoupon(code);

  /// İşlemi kaydeder ve kodu "kullanıldı" yapar; KAYDEDİLEN işlemi döner (API modunda tutarlar
  /// sunucuda hesaplanır). Kod daha önce kullanıldıysa `permission-denied` / `already-exists`.
  Future<ShopTransaction> recordTransaction({
    required ShopToken token,
    required ShopTransaction tx,
    Coupon? coupon,
  }) =>
      _repo.recordTransaction(token: token, tx: tx, coupon: coupon);

  Future<void> cancelTransaction(String id, String reason) => _repo.cancelTransaction(id, reason);

  /// Dükkanın işlemleri; [from] verilirse o andan sonrası.
  Stream<List<ShopTransaction>> shopTransactions(String shopId, {DateTime? from, int limit = 300}) =>
      _repo.shopTransactions(shopId, from: from, limit: limit);

  // ------------------------------------------------------------------ yönetici
  /// Acentenin misafirlerinin anlaşmalı esnaftaki harcamaları ('' = tüm acenteler).
  Future<List<ShopTransaction>> agencyTransactions(String agencyId, {DateTime? from}) =>
      _repo.agencyTransactions(agencyId, from: from);

  /// Hesap tutarı hesabı: brüt → mağaza indirimi → kupon indirimi → ödenecek;
  /// puanla ödemede puan karşılığı. Kupon yoksa [coupon] null. (API modunda kayıt sunucunun
  /// aynı formülle hesapladığı tutarla yapılır; bu yalnız ekrandaki önizlemedir.)
  static ({double discount, double couponDiscount, double payable, int pointsSpent, int pointsEarned}) calculate({
    required double gross,
    required int discountPercent,
    required String method,
    required int pointsAvailable,
    Coupon? coupon,
  }) {
    final discount = _round2(gross * discountPercent / 100);
    final afterShop = _round2(gross - discount);
    final couponDiscount = coupon == null ? 0.0 : coupon.discountFor(gross: gross, afterShopDiscount: afterShop);
    var payable = _round2(afterShop - couponDiscount);
    if (payable < 0) payable = 0;
    if (method == PaymentMethod.points) {
      // Kuruş üzerinden tam sayı hesap (sunucuyla aynı: 1 puan = 5 kuruş).
      final cents = (payable * 100).round();
      final per = (EsnafConfig.pointValueSar * 100).round();
      final need = (cents + per - 1) ~/ per;
      return (discount: discount, couponDiscount: couponDiscount, payable: payable, pointsSpent: need, pointsEarned: 0);
    }
    return (
      discount: discount,
      couponDiscount: couponDiscount,
      payable: payable,
      pointsSpent: 0,
      pointsEarned: EsnafConfig.pointsFor(payable),
    );
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}

extension on String {
  /// İlk karakter (Türkçe/Arapça karakterler dahil güvenli).
  String get characters1 => isEmpty ? '' : String.fromCharCode(runes.first);
}
