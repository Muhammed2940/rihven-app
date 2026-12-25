import 'dart:async';

import '../../../core/backend/api_client.dart';
import '../models/shop_model.dart';
import '../providers/shop_service.dart' show ShopService;
import 'shop_repository.dart';

/// PHP API uygulaması (`/v1/shops*`, API_SOZLESME §7.1). Yetki sunucuda: misafir listesi kendi
/// acentesi + tüm acentelere açık dükkanlarla sınırlıdır; denetim kaydını sunucu yazar.
class ApiShopRepository implements ShopRepository {
  ApiShopRepository({ApiClient? client, this.pollInterval = const Duration(seconds: 30)}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  /// [watchShop] yenileme aralığı (dükkan ayarı nadiren değişir).
  final Duration pollInterval;

  static ShopModel _shop(Map<String, dynamic> m) => ShopModel.fromMap('${m['id'] ?? ''}', m);

  Future<List<ShopModel>> _list(Map<String, Object?> query) async =>
      (await _api.getList('/shops', query: query)).map(_shop).toList()..sort(ShopService.compare);

  @override
  Future<List<ShopModel>> forGuest(String? agencyId) async =>
      (await _list({'active': '1'})).where((s) => s.isActive).toList();

  @override
  Future<List<ShopModel>> forAdmin({required bool isSuper, String? agencyId}) async {
    if (isSuper && (agencyId == null || agencyId.isEmpty)) return _list(const {});
    // Firebase sürümündeki gibi: seçili acente + tüm acentelere açık dükkanlar.
    final results = await Future.wait([
      _list({'agency_id': ShopModel.allAgencies}),
      if (agencyId != null && agencyId.isNotEmpty) _list({'agency_id': agencyId}),
    ]);
    final map = {for (final l in results) for (final s in l) s.id: s};
    return map.values.toList()..sort(ShopService.compare);
  }

  Future<ShopModel?> _get(String id) async {
    try {
      final j = await _api.getMap('/shops/${Uri.encodeComponent(id)}');
      return _shop(ApiClient.asMap(j['shop']));
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Stream<ShopModel?> watchShop(String id) {
    late StreamController<ShopModel?> c;
    Timer? t;
    Future<void> load() async {
      try {
        final s = await _get(id);
        if (!c.isClosed) c.add(s);
      } catch (e, st) {
        if (!c.isClosed) c.addError(e, st);
      }
    }

    c = StreamController<ShopModel?>(
      onListen: () {
        load();
        t = Timer.periodic(pollInterval, (_) => load());
      },
      onCancel: () {
        t?.cancel();
        return c.close();
      },
    );
    return c.stream;
  }

  /// Sunucunun beklediği alanlar (ShopModel.toMap ile aynı adlar).
  static Map<String, Object?> _body(ShopModel s) {
    final m = Map<String, Object?>.from(s.toMap());
    m.removeWhere((k, v) => k == 'created_at' || k == 'updated_at' || k == 'view_count');
    return m;
  }

  @override
  Future<String> save(ShopModel shop) async {
    if (shop.id.isEmpty) {
      final j = ApiClient.asMap(await _api.post('/shops', body: _body(shop)));
      return '${ApiClient.asMap(j['shop'])['id']}';
    }
    await _api.patch('/shops/${Uri.encodeComponent(shop.id)}', body: _body(shop));
    return shop.id;
  }

  @override
  Future<void> setActive(String id, bool active, {String name = ''}) =>
      _api.patch('/shops/${Uri.encodeComponent(id)}', body: {'is_active': active});

  @override
  Future<void> delete(String id, {String name = ''}) => _api.delete('/shops/${Uri.encodeComponent(id)}');

  @override
  Future<void> saveOrder(List<ShopModel> ordered) =>
      _api.put('/shops/order', body: {'ids': [for (final s in ordered) s.id]});

  @override
  Future<String> agencyName(String? agencyId) async {
    if (agencyId == null || agencyId.isEmpty) return '';
    try {
      final j = await _api.getMap('/agencies/${Uri.encodeComponent(agencyId)}');
      final a = j['agency'];
      return a is Map ? '${a['name'] ?? ''}' : '';
    } catch (_) {
      return '';
    }
  }

  @override
  Future<void> setMerchantAccount(String shopId, {required String? ownerUid, String? merchantCode}) =>
      _api.patch('/shops/${Uri.encodeComponent(shopId)}', body: {
        'owner_uid': ownerUid,
        'merchant_code': ?merchantCode,
      });

  @override
  Future<List<({String id, String name})>> agencies() async {
    final list = await _api.getList('/agencies');
    return [
      for (final a in list) (id: '${a['id']}', name: '${a['name'] ?? a['id']}'),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<void> updateMerchantInfo(
    String shopId, {
    required String description,
    required String workingHours,
    required String phone,
    required String whatsapp,
    required String logoBase64,
  }) =>
      _api.patch('/shops/${Uri.encodeComponent(shopId)}', body: {
        'description': description,
        'working_hours': workingHours,
        'phone': phone,
        'whatsapp': whatsapp,
        'logo_base64': logoBase64,
      });

  @override
  Future<void> recordView(String shopId) => _api.post('/shops/${Uri.encodeComponent(shopId)}/view');
}
