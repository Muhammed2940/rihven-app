import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:umrerehberim/common/services/exchange_rate_service.dart';

/// Ağ sahte: birincil ExchangeRate-API, yedek fawazahmed0 (jsDelivr → pages.dev).
void main() {
  late DateTime now;
  late List<String> urls;
  late bool erDown, cdnDown, allDown;
  late ExchangeRateService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 31, 12);
    urls = [];
    erDown = cdnDown = allDown = false;
    service = ExchangeRateService.test(
      clock: () => now,
      client: MockClient((request) async {
        final url = '${request.url}';
        urls.add(url);
        final er = url.contains('er-api');
        if (allDown || (er && erDown) || (cdnDown && url.contains('jsdelivr'))) return http.Response('', 500);
        if (er) {
          return http.Response(jsonEncode({'rates': {'TRY': 40, 'SAR': 4, 'EUR': 0.8, 'GBP': 0.5}}), 200);
        }
        // Dünkü dosyada 1 USD = 32 TL, güncelde 40 TL → %25 artış.
        final usdTry = url.contains('latest') ? 40 : 32;
        return http.Response(
          jsonEncode({'date': '2026-12-31', 'usd': {'try': usdTry, 'sar': 4, 'eur': 0.8, 'gbp': 0.5}}),
          200,
        );
      }),
    );
  });

  int erCalls() => urls.where((u) => u.contains('er-api')).length;
  void advance() => now = now.add(const Duration(hours: 2));

  test('birincil kaynak, çapraz SAR kuru ve atıf', () async {
    final r = await service.fetch();
    expect(r.needsAttribution, isTrue);
    expect({for (final x in r.tryRates) x.code: x.value}, {'USD': 40, 'EUR': 50, 'GBP': 80, 'SAR': 10});
    expect(r.sarRates.last.value, closeTo(0.1, 1e-9));
  });

  test('günlük değişim dünkü dosyadan hesaplanır', () async {
    final r = await service.fetch();
    expect(r.tryRates.first.changePct, closeTo(25, 1e-9));
    expect(urls.last, contains('@2026-12-30/'));
  });

  test('60 dakika içinde yeniden istek atılmaz', () async {
    await service.fetch();
    final count = urls.length;
    now = now.add(const Duration(minutes: 59));
    await service.fetch();
    expect(urls.length, count);
    advance();
    await service.fetch();
    expect(erCalls(), 2);
  });

  test('birincil düşünce yedek; jsDelivr de düşünce pages.dev', () async {
    erDown = cdnDown = true;
    final r = await service.fetch();
    expect(r.needsAttribution, isFalse);
    expect(r.tryRates.first.value, 40);
    expect(urls, contains('https://latest.currency-api.pages.dev/v1/currencies/usd.json'));
  });

  test('tüm kaynaklar düşünce önbellek döner, birincil saatte bir denenir', () async {
    await service.fetch();
    allDown = true;
    advance();
    expect((await service.fetch()).tryRates.first.value, 40);
    final calls = erCalls();
    await service.fetch();
    expect(erCalls(), calls);
  });

  test('önbellek de yoksa hata fırlatır', () async {
    allDown = true;
    await expectLater(service.fetch(), throwsException);
  });
}
