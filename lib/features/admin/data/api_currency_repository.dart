import '../../../core/backend/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../models/currency_model.dart';
import 'currency_repository.dart';

/// `GET/POST /v1/currencies`, `PATCH/DELETE /v1/currencies/{id}` (API_SOZLESME §P2.4).
class ApiCurrencyRepository with CurrencyMemoryCache implements CurrencyRepository {
  ApiCurrencyRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  /// Sunucu `value` alanını sayı döner; model (Firestore'daki gibi) metin tutar: 3.0 -> "3", 3.75 -> "3.75".
  static String valueText(Object? v) {
    if (v is num) return v == v.truncate() ? v.toInt().toString() : v.toString();
    return jsonStr(v);
  }

  static CurrencyModel fromApi(Map<String, dynamic> j) => CurrencyModel.fromMap(jsonStr(j['id']), {
    ...j,
    'value': valueText(j['value']),
    'emoji': j['emoji'] ?? '',
    'created_at': jsonDate(j['created_at']),
    'updated_at': jsonDate(j['updated_at']),
  });

  Future<List<CurrencyModel>> _fetch(String key, Map<String, Object?>? query, {bool force = false}) async {
    if (!force) {
      final c = cached<List<CurrencyModel>>(key);
      if (c != null) return c;
    }
    final list = (await _api.getList('/currencies', query: query)).map(fromApi).toList();
    putCache(key, list);
    return list;
  }

  @override
  Future<List<CurrencyModel>> getCurrencies() => _fetch('currencies', null);

  @override
  Future<List<CurrencyModel>> getCurrenciesByAgency(String agencyId, {bool forceRefresh = false}) =>
      _fetch('currencies_$agencyId', {'agency_id': agencyId}, force: forceRefresh);

  static Map<String, Object?> body(CurrencyModel c) => {
    'name': c.name.trim(),
    'value': c.value.trim(),
    'emoji': c.emoji.trim().isEmpty ? null : c.emoji.trim(),
  };

  @override
  Future<String> createCurrency(CurrencyModel c) async {
    final j = ApiClient.asMap(await _api.post('/currencies', body: {'agency_id': c.agencyId, ...body(c)}));
    clearCache();
    return jsonStr(j['id']);
  }

  @override
  Future<void> updateCurrency(CurrencyModel c) async {
    await _api.patch('/currencies/${Uri.encodeComponent(c.id)}', body: body(c));
    clearCache();
  }

  @override
  Future<void> deleteCurrency(String id) async {
    await _api.delete('/currencies/${Uri.encodeComponent(id)}');
    clearCache();
  }
}
