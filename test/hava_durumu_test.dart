import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:umrerehberim/core/config/servis_config.dart';
import 'package:umrerehberim/features/home/services/hava_durumu_service.dart';

void main() {
  final ham = File('test/fixtures/met_locationforecast.json').readAsStringSync();
  final simdi = DateTime.utc(2026, 12, 31, 9, 30);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('symbol_code eşlemesi', () {
    expect(havaKodu('clearsky_day'), 0);
    expect(havaKodu('fair_night'), 1);
    expect(havaKodu('partlycloudy_day'), 2);
    expect(havaKodu('cloudy'), 3);
    expect(havaKodu('fog'), 45);
    expect(havaKodu('lightrain'), 51);
    expect(havaKodu('heavyrain'), 61);
    expect(havaKodu('lightrainshowers_day'), 80);
    expect(havaKodu('lightsleet'), 71);
    expect(havaKodu('heavysnowshowers_night'), 71);
    expect(havaKodu('rainandthunder'), 95);
  });

  test('MET yanıtı: anlık değerler ve Riyad gününe göre min/max', () {
    final s = SehirHavasi.fromMet(jsonDecode(ham) as Map<String, dynamic>, simdi);
    expect(s.sicaklik, 28.0);
    expect(s.nem, 40);
    expect(s.ruzgar, closeTo(18, 0.001)); // 5 m/s
    expect(s.kod, 2);
    expect(s.gunduz, isTrue);
    expect(s.hissedilen, closeTo(hissedilenSicaklik(28, 40, 5), 0.001));
    expect(s.gunler.length, 3);
    expect(s.gunler[0].max, 30.5);
    expect(s.gunler[0].min, 21.0);
    expect(s.gunler[0].uv, 7.0);
    // 1 Ocak: 02:00 yerel kaydı dahil; 21:00'de başlayan 6 saatlik dilim sayılmaz.
    expect(s.gunler[1].max, 29.0);
    expect(s.gunler[1].min, 18.0);
    expect(s.gunler[1].kod, 80);
    expect(s.gunler[2].kod, 95);
    expect(s.gunler[2].uv, isNull);
    final tekrar = SehirHavasi.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
    expect(tekrar.gunler[2].uv, isNull);
    expect(tekrar.gunler[0].max, 30.5);
  });

  test('User-Agent, 30 dk önbellek, If-Modified-Since, 304 ve çevrimdışı', () async {
    final istekler = <http.Request>[];
    var durum = 200;
    final c = MockClient((r) async {
      istekler.add(r);
      if (durum == -1) throw const SocketException('yok');
      return http.Response(durum == 200 ? ham : '', durum, headers: {
        'last-modified': 'Thu, 31 Dec 2026 09:00:00 GMT',
        'expires': 'Thu, 31 Dec 2026 10:10:00 GMT',
      });
    });
    final ilk = await HavaDurumuService.getir(client: c, simdi: simdi, veriUrl: null);
    expect(ilk!.mekke.sicaklik, 28.0);
    expect(istekler.length, 2);
    expect(istekler.first.headers['User-Agent'], kUserAgent);
    expect(istekler.first.headers.containsKey('If-Modified-Since'), isFalse);

    // Expires dolmadan (35 dk sonra) istek yok.
    await HavaDurumuService.getir(client: c, simdi: simdi.add(const Duration(minutes: 35)));
    expect(istekler.length, 2);

    durum = 304;
    final sonra = simdi.add(const Duration(hours: 1));
    final ayni = await HavaDurumuService.getir(client: c, simdi: sonra);
    expect(istekler.length, 4);
    expect(istekler.last.headers['If-Modified-Since'], 'Thu, 31 Dec 2026 09:00:00 GMT');
    expect(ayni!.cekildi.isAtSameMomentAs(sonra), isTrue);

    durum = -1;
    final eski = await HavaDurumuService.getir(client: c, simdi: simdi.add(const Duration(hours: 5)));
    expect(eski!.cekildi.isAtSameMomentAs(sonra), isTrue);
  });

  test('Worker /veri önceliklidir, hata verirse MET', () async {
    final sehir = {
      'sicaklik': 25,
      'nem': 30,
      'ruzgar': 10,
      'sembol': 'fair_day',
      'gunler': [
        {'tarih': '2026-12-31', 'max': 30, 'min': 20, 'sembol': 'fog', 'uv': null},
      ],
    };
    var workerCalisiyor = true;
    final adresler = <String>[];
    final c = MockClient((r) async {
      adresler.add(r.url.host);
      if (r.url.host != 'w.example') return http.Response(ham, 200);
      if (!workerCalisiyor) return http.Response('', 404);
      return http.Response(
          jsonEncode({'guncellendi': '2026-12-31T09:00:00Z', 'hava': {'mekke': sehir, 'medine': sehir}}), 200);
    });
    final w = await HavaDurumuService.getir(client: c, simdi: simdi, veriUrl: 'https://w.example/veri');
    expect(adresler, ['w.example']);
    expect(w!.medine.gunler.single.kod, 45);

    SharedPreferences.setMockInitialValues({});
    workerCalisiyor = false;
    adresler.clear();
    await HavaDurumuService.getir(client: c, simdi: simdi, veriUrl: 'https://w.example/veri');
    expect(adresler, ['w.example', 'api.met.no', 'api.met.no']);
  });

  test('uygulama sürümü pubspec ile aynı', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $kUygulamaSurumu+'));
  });
}
