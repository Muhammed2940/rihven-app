import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Mekke ve Medine hava durumu (Open-Meteo: ücretsiz, anahtar gerektirmez).
/// İki şehir tek istekte; sonuç SharedPreferences'ta önbelleklenir (`cached_weather`).
class HavaDurumuService {
  HavaDurumuService._();

  static const _cacheKey = 'cached_weather';
  static const _tazelik = Duration(minutes: 30);
  static const _url = 'https://api.open-meteo.com/v1/forecast'
      '?latitude=21.4225,24.4672&longitude=39.8262,39.6111'
      '&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day'
      '&daily=temperature_2m_max,temperature_2m_min,weather_code,uv_index_max'
      '&timezone=Asia%2FRiyadh&forecast_days=5';

  static Future<HavaDurumu?> getir({bool zorla = false}) async {
    final ob = await onbellek();
    if (!zorla && ob != null && DateTime.now().difference(ob.cekildi) < _tazelik) return ob;
    try {
      final r = await http.get(Uri.parse(_url)).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
      final list = jsonDecode(r.body) as List;
      final yeni = HavaDurumu(
        mekke: SehirHavasi.fromApi((list[0] as Map).cast<String, dynamic>()),
        medine: SehirHavasi.fromApi((list[1] as Map).cast<String, dynamic>()),
        cekildi: DateTime.now(),
      );
      try {
        final p = await SharedPreferences.getInstance();
        await p.setString(_cacheKey, jsonEncode(yeni.toJson()));
      } catch (_) {}
      return yeni;
    } catch (e) {
      debugPrint('HavaDurumuService: $e');
      return ob;
    }
  }

  static Future<HavaDurumu?> onbellek() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_cacheKey);
      return s == null ? null : HavaDurumu.fromJson((jsonDecode(s) as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }
}

class HavaDurumu {
  const HavaDurumu({required this.mekke, required this.medine, required this.cekildi});

  final SehirHavasi mekke;
  final SehirHavasi medine;
  final DateTime cekildi;

  factory HavaDurumu.fromJson(Map<String, dynamic> j) => HavaDurumu(
        mekke: SehirHavasi.fromJson((j['mekke'] as Map).cast<String, dynamic>()),
        medine: SehirHavasi.fromJson((j['medine'] as Map).cast<String, dynamic>()),
        cekildi: DateTime.parse(j['cekildi'] as String),
      );

  Map<String, dynamic> toJson() =>
      {'mekke': mekke.toJson(), 'medine': medine.toJson(), 'cekildi': cekildi.toIso8601String()};
}

class GunlukHava {
  const GunlukHava({required this.tarih, required this.max, required this.min, required this.kod, required this.uv});

  final DateTime tarih;
  final double max;
  final double min;
  final int kod;
  final double uv;

  factory GunlukHava.fromJson(Map<String, dynamic> j) => GunlukHava(
        tarih: DateTime.parse(j['t'] as String),
        max: (j['x'] as num).toDouble(),
        min: (j['n'] as num).toDouble(),
        kod: j['k'] as int,
        uv: (j['u'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'t': tarih.toIso8601String(), 'x': max, 'n': min, 'k': kod, 'u': uv};
}

class SehirHavasi {
  const SehirHavasi({
    required this.sicaklik,
    required this.hissedilen,
    required this.nem,
    required this.ruzgar,
    required this.kod,
    required this.gunduz,
    required this.gunler,
  });

  final double sicaklik;
  final double hissedilen;
  final int nem;
  final double ruzgar;

  /// WMO hava kodu.
  final int kod;
  final bool gunduz;
  final List<GunlukHava> gunler;

  GunlukHava? get bugun => gunler.isEmpty ? null : gunler.first;

  factory SehirHavasi.fromApi(Map<String, dynamic> j) {
    final c = (j['current'] as Map).cast<String, dynamic>();
    final d = (j['daily'] as Map).cast<String, dynamic>();
    final tarihler = (d['time'] as List).cast<String>();
    num n(List l, int i) => (l[i] as num?) ?? 0;
    return SehirHavasi(
      sicaklik: (c['temperature_2m'] as num).toDouble(),
      hissedilen: (c['apparent_temperature'] as num).toDouble(),
      nem: (c['relative_humidity_2m'] as num).round(),
      ruzgar: (c['wind_speed_10m'] as num).toDouble(),
      kod: (c['weather_code'] as num).toInt(),
      gunduz: c['is_day'] == 1,
      gunler: [
        for (var i = 0; i < tarihler.length; i++)
          GunlukHava(
            tarih: DateTime.parse(tarihler[i]),
            max: n(d['temperature_2m_max'] as List, i).toDouble(),
            min: n(d['temperature_2m_min'] as List, i).toDouble(),
            kod: n(d['weather_code'] as List, i).toInt(),
            uv: n(d['uv_index_max'] as List, i).toDouble(),
          ),
      ],
    );
  }

  factory SehirHavasi.fromJson(Map<String, dynamic> j) => SehirHavasi(
        sicaklik: (j['s'] as num).toDouble(),
        hissedilen: (j['h'] as num).toDouble(),
        nem: j['n'] as int,
        ruzgar: (j['r'] as num).toDouble(),
        kod: j['k'] as int,
        gunduz: j['g'] as bool,
        gunler: [for (final g in j['gun'] as List) GunlukHava.fromJson((g as Map).cast<String, dynamic>())],
      );

  Map<String, dynamic> toJson() => {
        's': sicaklik,
        'h': hissedilen,
        'n': nem,
        'r': ruzgar,
        'k': kod,
        'g': gunduz,
        'gun': [for (final g in gunler) g.toJson()],
      };
}
