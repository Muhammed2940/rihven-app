import '../../../core/backend/api_client.dart';

/// API modunda esnaf hesabı (yalnız süper admin; API_SOZLESME §P3.1):
/// `POST /v1/shops/{id}/merchant-account {pin?}`, `POST …/reset {pin?}`, `DELETE …`.
/// Sunucu `users` satırını (esnaf, shop_id), PIN'i ve `shops.owner_uid`/`merchant_code`'u tek işlemde yazar,
/// denetim kaydını kendisi tutar. PIN sıfırlama aynı hesapta yeni PIN'dir ve esnafın oturumlarını kapatır.
class ApiMerchantAccount {
  ApiMerchantAccount({ApiClient? client}) : _client = client;

  static ApiMerchantAccount instance = ApiMerchantAccount();

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static String _path(String shopId) => '/shops/${Uri.encodeComponent(shopId)}/merchant-account';

  static ({String uid, String code, String pin}) _out(Object? res) {
    final j = ApiClient.asMap(res);
    final r = (uid: '${j['uid'] ?? ''}', code: '${j['merchant_code'] ?? ''}', pin: '${j['pin'] ?? ''}');
    if (r.uid.isEmpty || r.code.isEmpty || r.pin.isEmpty) throw const ApiException('bad_response');
    return r;
  }

  static Map<String, Object?> _body(String? pin) => {if (pin != null && pin.trim().isNotEmpty) 'pin': pin.trim()};

  Future<({String uid, String code, String pin})> create(String shopId, {String? pin}) async =>
      _out(await _api.post(_path(shopId), body: _body(pin)));

  Future<({String uid, String code, String pin})> resetPin(String shopId, {String? pin}) async =>
      _out(await _api.post('${_path(shopId)}/reset', body: _body(pin)));

  Future<void> close(String shopId) => _api.delete(_path(shopId));
}
