import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers/locale_provider.dart';

/// Tek bir kur satırı: 1 [code] = [value] ([quote] cinsinden).
class LiveRate {
  final String code; // USD, EUR, GBP, SAR, TRY
  final String flag;
  final double value;

  /// Önceki kapanışa göre yüzde değişim (bilinmiyorsa null).
  final double? changePct;

  const LiveRate({required this.code, required this.flag, required this.value, this.changePct});

  /// Para biriminin seçili dildeki adı (dil değişince güncel kalır).
  String get name => switch (code) {
        'USD' => l10n.coreCurrencyUsd,
        'EUR' => l10n.coreCurrencyEur,
        'GBP' => l10n.coreCurrencyGbp,
        'SAR' => l10n.coreCurrencySar,
        'TRY' => l10n.coreCurrencyTry,
        _ => code,
      };
}

/// Türkiye (₺) ve Suudi Arabistan (﷼) piyasa kurları.
class LiveRates {
  final List<LiveRate> tryRates; // 1 döviz = x ₺
  final List<LiveRate> sarRates; // 1 döviz = x SAR
  final DateTime updatedAt;
  final String source;

  /// Kurlar ExchangeRate-API'den geldiyse ekranda atıf zorunlu.
  final bool needsAttribution;

  const LiveRates({
    required this.tryRates,
    required this.sarRates,
    required this.updatedAt,
    required this.source,
    this.needsAttribution = false,
  });
}

/// Günlük döviz kurları. Sunucu/anahtar gerekmez.
///
/// 1. ExchangeRate-API açık erişim (günlük, USD bazlı; ticari kullanım serbest, atıf zorunlu,
///    saatte birden sık istek atılmaz).
/// 2. Yedek: fawazahmed0 exchange-api (CC0): jsDelivr, o da olmazsa Cloudflare adresi.
/// Günlük değişim, fawazahmed0'ın son iki günlük dosyasından hesaplanır (aynı kaynak içinde).
/// SAR/TRY = USD/TRY ÷ USD/SAR. Son başarılı sonuç SharedPreferences'ta saklanır ve en az
/// 60 dakika yeniden istek atılmaz (çevrimdışı gösterim de bundan).
class ExchangeRateService {
  ExchangeRateService._({http.Client? client, DateTime Function()? clock})
      : _client = client ?? http.Client(),
        _now = clock ?? DateTime.now;
  static final instance = ExchangeRateService._();

  @visibleForTesting
  ExchangeRateService.test({required http.Client client, required DateTime Function() clock})
      : this._(client: client, clock: clock);

  final http.Client _client;
  final DateTime Function() _now;

  static const _cacheKey = 'cached_live_rates';
  static const _erTryKey = 'live_rates_er_try'; // son ExchangeRate-API denemesi
  static const _minInterval = Duration(minutes: 60);
  static const _headers = {'User-Agent': 'RIHVEN'};
  static const _timeout = Duration(seconds: 10);

  static const _flags = {
    'USD': '🇺🇸',
    'EUR': '🇪🇺',
    'GBP': '🇬🇧',
    'SAR': '🇸🇦',
    'TRY': '🇹🇷',
  };

  Future<LiveRates> fetch() async {
    final p = await SharedPreferences.getInstance();
    final now = _now();
    bool recent(int? ms) =>
        ms != null && now.difference(DateTime.fromMillisecondsSinceEpoch(ms)).abs() < _minInterval;

    final fresh = await _read(p);
    if (fresh != null && recent(fresh.fetched)) return fresh.rates(cached: false);

    ({Map<String, double> usd, DateTime time})? current;
    var fromEr = false;
    ({Map<String, double> usd, DateTime time})? daily;
    if (!recent(p.getInt(_erTryKey))) {
      await p.setInt(_erTryKey, now.millisecondsSinceEpoch);
      try {
        current = await _fromExchangeRateApi();
        fromEr = true;
      } catch (e) {
        debugPrint('ExchangeRate-API hatası: $e');
      }
    }
    try {
      daily = await _fromCurrencyApi('latest');
    } catch (e) {
      debugPrint('Yedek döviz hatası: $e');
    }
    current ??= daily;

    if (current != null) {
      var changes = const <String, double?>{};
      if (daily != null) {
        try {
          final d = daily.time;
          final prev = await _fromCurrencyApi(_ymd(DateTime.utc(d.year, d.month, d.day - 1)));
          changes = _changes(daily.usd, prev.usd);
        } catch (e) {
          debugPrint('Dünkü kur alınamadı: $e');
        }
      }
      final result = _build(
        usd: current.usd,
        changes: changes,
        updatedAt: current.time,
        source: fromEr ? 'ExchangeRate-API (${l10n.coreRatesDaily})' : 'Currency API (${l10n.coreRatesDaily})',
        needsAttribution: fromEr,
      );
      await _save(p, result, now);
      return result;
    }
    final cached = await loadCached();
    if (cached != null) return cached;
    throw Exception(l10n.coreRatesFetchFailed);
  }

  Future<Map<String, dynamic>> _getJson(String url) async {
    final res = await _client.get(Uri.parse(url), headers: _headers).timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// 1 USD = ? (yalnız kullanılan kodlar; eksik ya da sıfır olan varsa hata).
  static Map<String, double> _pick(Map<dynamic, dynamic> rates, String Function(String) key) => {
        for (final c in ['TRY', 'SAR', 'EUR', 'GBP'])
          c: switch (rates[key(c)]) {
            final num v when v > 0 => v.toDouble(),
            _ => throw FormatException('kur yok: $c'),
          },
      };

  // ------------------------------------------------------------------ ExchangeRate-API
  Future<({Map<String, double> usd, DateTime time})> _fromExchangeRateApi() async {
    final j = await _getJson('https://open.er-api.com/v6/latest/USD');
    final ts = (j['time_last_update_unix'] as num?)?.toInt();
    return (
      usd: _pick(j['rates'] as Map, (c) => c),
      time: ts == null ? _now() : DateTime.fromMillisecondsSinceEpoch(ts * 1000),
    );
  }

  // ------------------------------------------------------------------ Yedek (fawazahmed0)
  /// [tag]: 'latest' ya da 'yyyy-mm-dd'.
  Future<({Map<String, double> usd, DateTime time})> _fromCurrencyApi(String tag) async {
    Map<String, dynamic> j;
    try {
      j = await _getJson('https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@$tag/v1/currencies/usd.json');
    } catch (_) {
      j = await _getJson('https://$tag.currency-api.pages.dev/v1/currencies/usd.json');
    }
    return (
      usd: _pick(j['usd'] as Map, (c) => c.toLowerCase()),
      time: DateTime.tryParse('${j['date']}') ?? _now(),
    );
  }

  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// TRY karşılıklarının yüzde değişimi.
  static Map<String, double?> _changes(Map<String, double> now, Map<String, double> prev) {
    double tryOf(Map<String, double> m, String c) => c == 'USD' ? m['TRY']! : m['TRY']! / m[c]!;
    return {
      for (final c in ['USD', 'EUR', 'GBP', 'SAR']) c: (tryOf(now, c) / tryOf(prev, c) - 1) * 100,
    };
  }

  // ------------------------------------------------------------------ ortak
  LiveRates _build({
    required Map<String, double> usd,
    required Map<String, double?> changes,
    required DateTime updatedAt,
    required String source,
    required bool needsAttribution,
  }) {
    LiveRate rate(String code, double v, double? ch) =>
        LiveRate(code: code, flag: _flags[code]!, value: v, changePct: ch);

    final usdTry = usd['TRY']!;
    final sarTry = usdTry / usd['SAR']!;
    double toTry(String c) => c == 'USD' ? usdTry : (c == 'SAR' ? sarTry : usdTry / usd[c]!);

    final tryRates = [for (final c in ['USD', 'EUR', 'GBP', 'SAR']) rate(c, toTry(c), changes[c])];
    // SAR karşılıkları: 1 döviz = (dövizTRY / sarTRY) SAR. TL için 100 ₺ yerine 1 ₺ gösterilir.
    final sarRates = [
      for (final c in ['USD', 'EUR', 'GBP']) rate(c, toTry(c) / sarTry, null),
      rate('TRY', 1 / sarTry, null),
    ];
    return LiveRates(
      tryRates: tryRates,
      sarRates: sarRates,
      updatedAt: updatedAt,
      source: source,
      needsAttribution: needsAttribution,
    );
  }

  Future<void> _save(SharedPreferences p, LiveRates r, DateTime fetched) async {
    try {
      List<Map<String, dynamic>> enc(List<LiveRate> l) =>
          [for (final x in l) {'code': x.code, 'value': x.value, 'change': x.changePct}];
      await p.setString(
        _cacheKey,
        jsonEncode({
          'try': enc(r.tryRates),
          'sar': enc(r.sarRates),
          'updated': r.updatedAt.millisecondsSinceEpoch,
          'source': r.source,
          'attribution': r.needsAttribution,
          'fetched': fetched.millisecondsSinceEpoch,
        }),
      );
    } catch (e) {
      debugPrint('Döviz önbelleği yazılamadı: $e');
    }
  }

  Future<({int? fetched, LiveRates Function({required bool cached}) rates})?> _read(SharedPreferences p) async {
    try {
      final s = p.getString(_cacheKey);
      if (s == null) return null;
      final j = jsonDecode(s) as Map<String, dynamic>;
      List<LiveRate> dec(List l) => [
            for (final x in l.cast<Map<String, dynamic>>())
              LiveRate(
                code: x['code'] as String,
                flag: _flags[x['code']]!,
                value: (x['value'] as num).toDouble(),
                changePct: (x['change'] as num?)?.toDouble(),
              ),
          ];
      final tryRates = dec(j['try'] as List), sarRates = dec(j['sar'] as List);
      final updatedAt = DateTime.fromMillisecondsSinceEpoch(j['updated'] as int);
      return (
        fetched: j['fetched'] as int?,
        rates: ({required bool cached}) => LiveRates(
              tryRates: tryRates,
              sarRates: sarRates,
              updatedAt: updatedAt,
              source: cached ? '${j['source']} • ${l10n.coreRatesCached}' : '${j['source']}',
              needsAttribution: j['attribution'] == true,
            ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<LiveRates?> loadCached() async =>
      (await _read(await SharedPreferences.getInstance()))?.rates(cached: true);
}
