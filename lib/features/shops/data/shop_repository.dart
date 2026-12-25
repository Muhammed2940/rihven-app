import '../models/shop_model.dart';
import 'firebase_shop_repository.dart';

/// Anlaşmalı dükkanlar (`shops`). Firebase: [FirebaseShopRepository]; API: `ApiShopRepository`
/// (`/v1/shops*`, API_SOZLESME §7.1). Seçim `esnaf_providers.dart` içinde.
abstract class ShopRepository {
  static ShopRepository instance = FirebaseShopRepository();

  /// Misafir: kendi acentesinin ve tüm acentelere açık aktif dükkanlar.
  Future<List<ShopModel>> forGuest(String? agencyId);

  /// Yönetici paneli. Süper admin acente seçmediyse ([agencyId] null) hepsini görür.
  Future<List<ShopModel>> forAdmin({required bool isSuper, String? agencyId});

  /// Tek dükkan (esnaf ana ekranı). Yoksa null yayar.
  Stream<ShopModel?> watchShop(String id);

  /// Kaydeder; yeni dükkan için id döner. Denetim kaydı yazılır.
  Future<String> save(ShopModel shop);

  Future<void> setActive(String id, bool active, {String name = ''});

  Future<void> delete(String id, {String name = ''});

  /// Sürükle-bırak sonrası sıra.
  Future<void> saveOrder(List<ShopModel> ordered);

  /// Acente adı ('' = bilinmiyor).
  Future<String> agencyName(String? agencyId);

  /// Esnaf hesabı bağlantısı: `owner_uid` (null = hesap yok) ve giriş kodu.
  Future<void> setMerchantAccount(String shopId, {required String? ownerUid, String? merchantCode});

  /// Süper admin için acente listesi (id, ad), ada göre sıralı.
  Future<List<({String id, String name})>> agencies();

  /// Esnafın kendi dükkanında değiştirebildiği vitrin alanları.
  Future<void> updateMerchantInfo(
    String shopId, {
    required String description,
    required String workingHours,
    required String phone,
    required String whatsapp,
    required String logoBase64,
  });

  /// Görüntülenme sayacı (+1). Ateşle-unut; hatalar çağırana iletilir.
  Future<void> recordView(String shopId);
}
