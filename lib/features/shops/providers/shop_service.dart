import '../data/shop_repository.dart';
import '../models/shop_model.dart';

/// Dükkan işlemleri: ekranların kullandığı giriş noktası. Asıl erişim [ShopRepository.instance]
/// üzerinden yapılır (Firebase ya da PHP API, `esnaf_providers.dart`). Ekranlar değişmeden kalır.
class ShopService {
  ShopService._();
  static final ShopService instance = ShopService._();

  ShopRepository get _repo => ShopRepository.instance;

  /// Sıra: sort_order, sonra ad.
  static int compare(ShopModel a, ShopModel b) {
    final c = a.sortOrder.compareTo(b.sortOrder);
    return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  /// Misafir: kendi acentesinin ve tüm acentelere açık aktif dükkanlar.
  Future<List<ShopModel>> forGuest(String? agencyId) => _repo.forGuest(agencyId);

  /// Yönetici paneli. Süper admin acente seçmediyse ([agencyId] null) hepsini görür.
  Future<List<ShopModel>> forAdmin({required bool isSuper, String? agencyId}) =>
      _repo.forAdmin(isSuper: isSuper, agencyId: agencyId);

  Stream<ShopModel?> watchShop(String id) => _repo.watchShop(id);

  /// Yeni dükkan için id döner.
  Future<String> save(ShopModel shop) => _repo.save(shop);

  Future<void> setActive(String id, bool active, {String name = ''}) => _repo.setActive(id, active, name: name);

  Future<void> delete(String id, {String name = ''}) => _repo.delete(id, name: name);

  /// Sürükle-bırak sonrası sıra numaralarını toplu yazar.
  Future<void> saveOrder(List<ShopModel> ordered) => _repo.saveOrder(ordered);

  /// Acente adı (misafir kendi acentesini okuyabilir).
  Future<String> agencyName(String? agencyId) => _repo.agencyName(agencyId);

  /// Esnaf hesabı bağlantısı: `owner_uid` (null = hesap yok) ve giriş kodu.
  Future<void> setMerchantAccount(String shopId, {required String? ownerUid, String? merchantCode}) =>
      _repo.setMerchantAccount(shopId, ownerUid: ownerUid, merchantCode: merchantCode);

  /// Süper admin için acente listesi (id, ad).
  Future<List<({String id, String name})>> agencies() => _repo.agencies();

  /// Esnafın vitrin alanları (kendi dükkanı).
  Future<void> updateMerchantInfo(
    String shopId, {
    required String description,
    required String workingHours,
    required String phone,
    required String whatsapp,
    required String logoBase64,
  }) =>
      _repo.updateMerchantInfo(
        shopId,
        description: description,
        workingHours: workingHours,
        phone: phone,
        whatsapp: whatsapp,
        logoBase64: logoBase64,
      );
}
