import '../models/currency_model.dart';
import 'firebase_currency_repository.dart';

/// Döviz kurları (`currencies`). Okumalar 5 dk bellekte tutulur; yazınca önbellek silinir.
abstract class CurrencyRepository {
  static CurrencyRepository instance = FirebaseCurrencyRepository();

  /// Yalnız global yöneticiler.
  Future<List<CurrencyModel>> getCurrencies();

  Future<List<CurrencyModel>> getCurrenciesByAgency(String agencyId, {bool forceRefresh = false});

  Future<String> createCurrency(CurrencyModel c);

  Future<void> updateCurrency(CurrencyModel c);

  Future<void> deleteCurrency(String id);

  void clearCache();
}

/// Uygulamalar arasında ortak 5 dakikalık bellek önbelleği.
mixin CurrencyMemoryCache {
  static final Map<String, Object> _cache = {};
  static final Map<String, DateTime> _at = {};
  static const cacheDuration = Duration(minutes: 5);

  T? cached<T>(String key) {
    final t = _at[key];
    if (t == null || DateTime.now().difference(t) >= cacheDuration) return null;
    return _cache[key] as T?;
  }

  void putCache(String key, Object value) {
    _cache[key] = value;
    _at[key] = DateTime.now();
  }

  void clearCache() {
    _cache.clear();
    _at.clear();
  }
}
