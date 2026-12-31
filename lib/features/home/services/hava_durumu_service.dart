import 'dart:convert';
import 'dart:io' show HttpDate;
import 'dart:math' as math;

import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/servis_config.dart';

/// Mekke ve Medine hava durumu. Kaynak: MET Norway (CC BY 4.0).
///
/// Sıra: (1) Worker `GET /veri` (yapılandırılmışsa), (2) doğrudan MET Norway
/// locationforecast/complete (ayırt edici User-Agent, Expires / If-Modified-Since),
/// (3) SharedPreferences'taki son başarılı veri. En az 30 dakika cihaz önbelleği.
///
/// Worker `/veri` sözleşmesi (kimlik doğrulamasız GET, 200 + JSON):
/// ```json
/// {
///   "guncellendi": "2026-12-31T09:00:00Z",
///   "hava": {
///     "mekke": {
///       "sicaklik": 27.4, "nem": 45, "ruzgar": 11.2, "sembol": "partlycloudy_day",
///       "gunler": [
///         {"tarih": "2026-12-31", "max": 31.0, "min": 21.5, "sembol": "clearsky_day", "uv": 6.1}
///       ]
///     },
///     "medine": { "...": "aynı biçim" }
///   }
/// }
/// ```
/// Birimler: °C, nem %, rüzgâr km/sa. `sembol` = MET `symbol_code`. `uv` yoksa null.
/// `tarih` Riyad gününe göre (UTC+3), ilk kayıt bugün, en çok 5 gün. `guncellendi`
/// MET'ten son alınma zamanı; 3 saatten eskiyse uygulama MET'e doğrudan gider.
class HavaDurumuService {
  HavaDurumuService._();

  static const _cacheKey = 'cached_weather';
  static const _tazelik = Duration(minutes: 30);
  static const _workerEnEski = Duration(hours: 3);
  static const _zamanAsimi = Duration(seconds: 12);

  static const _sehirler = {'mekke': (21.4225, 39.8262), 'medine': (24.4672, 39.6111)};

  static Future<HavaDurumu?> getir({http.Client? client, DateTime? simdi, String? veriUrl}) async {
    final an = simdi ?? DateTime.now();
    final ob = await onbellek();
    if (ob != null) {
      final gecen = an.difference(ob.kontrol);
      final suresiDolmadi = ob.gecerlilik != null && an.isBefore(ob.gecerlilik!);
      if (!gecen.isNegative && (gecen < _tazelik || suresiDolmadi)) return ob;
    }
    final c = client ?? http.Client();
    try {
      final yeni = await _workerdan(c, veriUrl ?? kVeriUrl, an) ?? await _mettan(c, ob, an);
      try {
        final p = await SharedPreferences.getInstance();
        await p.setString(_cacheKey, jsonEncode(yeni.toJson()));
      } catch (_) {}
      return yeni;
    } catch (e) {
      debugPrint('HavaDurumuService: $e');
      return ob;
    } finally {
      if (client == null) c.close();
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

  static Future<HavaDurumu?> _workerdan(http.Client c, String? url, DateTime an) async {
    if (url == null) return null;
    try {
      final r = await c.get(Uri.parse(url), headers: {'User-Agent': kUserAgent}).timeout(_zamanAsimi);
      if (r.statusCode != 200) return null;
      final j = (jsonDecode(utf8.decode(r.bodyBytes)) as Map).cast<String, dynamic>();
      final zaman = DateTime.parse(j['guncellendi'] as String).toLocal();
      if (an.difference(zaman) > _workerEnEski) return null;
      final h = (j['hava'] as Map).cast<String, dynamic>();
      return HavaDurumu(
        mekke: SehirHavasi.fromWorker((h['mekke'] as Map).cast<String, dynamic>(), an),
        medine: SehirHavasi.fromWorker((h['medine'] as Map).cast<String, dynamic>(), an),
        cekildi: zaman,
        kontrol: an,
      );
    } catch (e) {
      debugPrint('HavaDurumuService worker: $e');
      return null;
    }
  }

  /// İki şehri MET'ten alır. 304 gelirse eldeki veri geçerli sayılır. Hata fırlatır.
  static Future<HavaDurumu> _mettan(http.Client c, HavaDurumu? eski, DateTime an) async {
    Future<(SehirHavasi, String?, DateTime?)> al(String ad, SehirHavasi? onceki, String? sonDegisim) async {
      final (enlem, boylam) = _sehirler[ad]!;
      final r = await c.get(
        Uri.parse('$kMetNorwayUrl?lat=$enlem&lon=$boylam'),
        headers: {
          'User-Agent': kUserAgent,
          if (onceki != null && sonDegisim != null) 'If-Modified-Since': sonDegisim,
        },
      ).timeout(_zamanAsimi);
      final gecerlilik = _httpTarihi(r.headers['expires']);
      if (r.statusCode == 304 && onceki != null) return (onceki, sonDegisim, gecerlilik);
      // 203: ürün sürümü kullanımdan kalkacak uyarısı; veri yine geçerli.
      if (r.statusCode != 200 && r.statusCode != 203) throw http.ClientException('MET HTTP ${r.statusCode}');
      final j = (jsonDecode(utf8.decode(r.bodyBytes)) as Map).cast<String, dynamic>();
      var yeni = SehirHavasi.fromMet(j, an);
      if (onceki != null) yeni = yeni.gunuKoru(onceki);
      return (yeni, r.headers['last-modified'], gecerlilik);
    }

    final sonuc = await Future.wait([
      al('mekke', eski?.mekke, eski?.sonDegisimMekke),
      al('medine', eski?.medine, eski?.sonDegisimMedine),
    ]);
    final gecerlilikler = [sonuc[0].$3, sonuc[1].$3].nonNulls.toList()..sort();
    return HavaDurumu(
      mekke: sonuc[0].$1,
      medine: sonuc[1].$1,
      cekildi: an,
      kontrol: an,
      gecerlilik: gecerlilikler.isEmpty ? null : gecerlilikler.first,
      sonDegisimMekke: sonuc[0].$2,
      sonDegisimMedine: sonuc[1].$2,
    );
  }

  static DateTime? _httpTarihi(String? s) {
    if (s == null) return null;
    try {
      return HttpDate.parse(s).toLocal();
    } catch (_) {
      return null;
    }
  }
}

class HavaDurumu {
  const HavaDurumu({
    required this.mekke,
    required this.medine,
    required this.cekildi,
    DateTime? kontrol,
    this.gecerlilik,
    this.sonDegisimMekke,
    this.sonDegisimMedine,
  }) : _kontrol = kontrol;

  final SehirHavasi mekke;
  final SehirHavasi medine;

  /// Verinin kaynaktan alındığı an (kartta "son güncelleme").
  final DateTime cekildi;
  final DateTime? _kontrol;

  /// Sunucuya en son ne zaman soruldu (30 dakikalık önbellek).
  DateTime get kontrol => _kontrol ?? cekildi;

  /// MET `Expires`: bu andan önce yeniden istek atılmaz.
  final DateTime? gecerlilik;

  /// MET `Last-Modified` değerleri (If-Modified-Since için).
  final String? sonDegisimMekke;
  final String? sonDegisimMedine;

  factory HavaDurumu.fromJson(Map<String, dynamic> j) {
    DateTime? t(String k) => j[k] == null ? null : DateTime.parse(j[k] as String);
    return HavaDurumu(
      mekke: SehirHavasi.fromJson((j['mekke'] as Map).cast<String, dynamic>()),
      medine: SehirHavasi.fromJson((j['medine'] as Map).cast<String, dynamic>()),
      cekildi: DateTime.parse(j['cekildi'] as String),
      kontrol: t('kontrol'),
      gecerlilik: t('gecerlilik'),
      sonDegisimMekke: j['lmMekke'] as String?,
      sonDegisimMedine: j['lmMedine'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'mekke': mekke.toJson(),
        'medine': medine.toJson(),
        'cekildi': cekildi.toIso8601String(),
        'kontrol': kontrol.toIso8601String(),
        'gecerlilik': gecerlilik?.toIso8601String(),
        'lmMekke': sonDegisimMekke,
        'lmMedine': sonDegisimMedine,
      };
}

class GunlukHava {
  const GunlukHava({required this.tarih, required this.max, required this.min, required this.kod, this.uv});

  final DateTime tarih;
  final double max;
  final double min;
  final int kod;
  final double? uv;

  factory GunlukHava.fromJson(Map<String, dynamic> j) => GunlukHava(
        tarih: DateTime.parse(j['t'] as String),
        max: (j['x'] as num).toDouble(),
        min: (j['n'] as num).toDouble(),
        kod: j['k'] as int,
        uv: (j['u'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {'t': tarih.toIso8601String(), 'x': max, 'n': min, 'k': kod, 'u': uv};
}

/// MET `symbol_code` → karttaki ikon/metin eşlemesinin kullandığı WMO hava kodu.
int havaKodu(String sembol) {
  final s = sembol.split('_').first;
  if (s.contains('thunder')) return 95;
  if (s.contains('snow') || s.contains('sleet')) return 71;
  if (s.contains('rainshowers')) return 80;
  if (s == 'lightrain') return 51;
  if (s.contains('rain')) return 61;
  return switch (s) {
    'clearsky' => 0,
    'fair' => 1,
    'partlycloudy' => 2,
    'fog' => 45,
    _ => 3,
  };
}

/// Hissedilen sıcaklık (Steadman / BoM): sıcaklık °C, nem %, rüzgâr m/s.
double hissedilenSicaklik(double t, num nem, double ruzgarMs) {
  final buhar = nem / 100 * 6.105 * math.exp(17.27 * t / (237.7 + t));
  return t + 0.33 * buhar - 0.70 * ruzgarMs - 4.0;
}

/// Suudi Arabistan saati (yaz saati yok). Dönen değer UTC işaretli "duvar saati"dir.
DateTime _riyad(DateTime t) => t.toUtc().add(const Duration(hours: 3));

bool _gunduzMu(String sembol, DateTime an) {
  if (sembol.endsWith('_day')) return true;
  if (sembol.endsWith('_night')) return false;
  final saat = _riyad(an).hour;
  return saat >= 6 && saat < 18;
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

  /// km/sa.
  final double ruzgar;

  /// WMO hava kodu ([havaKodu]).
  final int kod;
  final bool gunduz;
  final List<GunlukHava> gunler;

  GunlukHava? get bugun => gunler.isEmpty ? null : gunler.first;

  /// MET locationforecast/complete yanıtı. Günlük en yüksek/en düşük ve UV saatlikten
  /// (uzak günlerde 6 saatlik dilimden) hesaplanır; günler Riyad saatine göredir.
  factory SehirHavasi.fromMet(Map<String, dynamic> j, DateTime simdi) {
    final seri = [
      for (final e in (j['properties'] as Map)['timeseries'] as List)
        (
          zaman: DateTime.parse((e as Map)['time'] as String),
          veri: (e['data'] as Map).cast<String, dynamic>(),
        ),
    ];
    Map? blok(Map<String, dynamic> d, String ad) => d[ad] as Map?;
    String? sembolu(Map? b) => (b?['summary'] as Map?)?['symbol_code'] as String?;
    Map anlik(Map<String, dynamic> d) => (d['instant'] as Map)['details'] as Map;

    var guncel = seri.first;
    for (final e in seri) {
      if (e.zaman.isAfter(simdi)) break;
      guncel = e;
    }
    final a = anlik(guncel.veri);
    final sicaklik = (a['air_temperature'] as num).toDouble();
    final nem = ((a['relative_humidity'] as num?) ?? 0).round();
    final ruzgarMs = ((a['wind_speed'] as num?) ?? 0).toDouble();
    final sembol = sembolu(blok(guncel.veri, 'next_1_hours')) ??
        sembolu(blok(guncel.veri, 'next_6_hours')) ??
        sembolu(blok(guncel.veri, 'next_12_hours')) ??
        'cloudy';

    final bugun = _riyad(simdi);
    final ilkGun = DateTime.utc(bugun.year, bugun.month, bugun.day);
    final gunluk = <DateTime, List<({DateTime yerel, Map<String, dynamic> veri})>>{};
    for (final e in seri) {
      final y = _riyad(e.zaman);
      final g = DateTime.utc(y.year, y.month, y.day);
      if (g.isBefore(ilkGun)) continue;
      (gunluk[g] ??= []).add((yerel: y, veri: e.veri));
    }

    final gunler = <GunlukHava>[];
    for (final g in (gunluk.keys.toList()..sort()).take(5)) {
      final sicakliklar = <double>[];
      double? uv;
      String? gunSembolu;
      var uzaklik = 99;
      for (final e in gunluk[g]!) {
        final d = anlik(e.veri);
        sicakliklar.add((d['air_temperature'] as num).toDouble());
        final u = (d['ultraviolet_index_clear_sky'] as num?)?.toDouble();
        if (u != null) uv = math.max(uv ?? 0, u);
        final alti = blok(e.veri, 'next_6_hours');
        // Saatlik veri bittiyse 6 saatlik uçlar; gün sınırını aşan dilim alınmaz.
        if (e.veri['next_1_hours'] == null && e.yerel.hour <= 18) {
          final det = alti?['details'] as Map?;
          for (final k in const ['air_temperature_max', 'air_temperature_min']) {
            final v = det?[k] as num?;
            if (v != null) sicakliklar.add(v.toDouble());
          }
        }
        // Günün simgesi: öğleyi kapsayan 09:00 dilimine en yakın kayıt.
        final s = sembolu(alti) ?? sembolu(blok(e.veri, 'next_1_hours'));
        final fark = (e.yerel.hour - 9).abs();
        if (s != null && fark < uzaklik) {
          uzaklik = fark;
          gunSembolu = s;
        }
      }
      gunler.add(GunlukHava(
        tarih: DateTime(g.year, g.month, g.day),
        max: sicakliklar.reduce(math.max),
        min: sicakliklar.reduce(math.min),
        kod: havaKodu(gunSembolu ?? sembol),
        uv: uv,
      ));
    }

    return SehirHavasi(
      sicaklik: sicaklik,
      hissedilen: hissedilenSicaklik(sicaklik, nem, ruzgarMs),
      nem: nem,
      ruzgar: ruzgarMs * 3.6,
      kod: havaKodu(sembol),
      gunduz: _gunduzMu(sembol, simdi),
      gunler: gunler,
    );
  }

  /// Worker `/veri` içindeki şehir nesnesi.
  factory SehirHavasi.fromWorker(Map<String, dynamic> j, DateTime simdi) {
    final sicaklik = (j['sicaklik'] as num).toDouble();
    final nem = (j['nem'] as num).round();
    final ruzgar = (j['ruzgar'] as num).toDouble();
    final sembol = j['sembol'] as String;
    return SehirHavasi(
      sicaklik: sicaklik,
      hissedilen: hissedilenSicaklik(sicaklik, nem, ruzgar / 3.6),
      nem: nem,
      ruzgar: ruzgar,
      kod: havaKodu(sembol),
      gunduz: _gunduzMu(sembol, simdi),
      gunler: [
        for (final g in j['gunler'] as List)
          GunlukHava(
            tarih: DateTime.parse((g as Map)['tarih'] as String),
            max: (g['max'] as num).toDouble(),
            min: (g['min'] as num).toDouble(),
            kod: havaKodu(g['sembol'] as String),
            uv: (g['uv'] as num?)?.toDouble(),
          ),
      ],
    );
  }

  /// MET yalnız ileriye dönük saatleri verir: akşam bakıldığında bugünün en yüksek
  /// değeri ve UV'si kaybolmasın diye aynı günün önceki kaydıyla birleştirilir.
  SehirHavasi gunuKoru(SehirHavasi onceki) {
    if (gunler.isEmpty) return this;
    final b = gunler.first;
    final e = onceki.gunler.where((g) => DateUtils.isSameDay(g.tarih, b.tarih)).firstOrNull;
    if (e == null) return this;
    return SehirHavasi(
      sicaklik: sicaklik,
      hissedilen: hissedilen,
      nem: nem,
      ruzgar: ruzgar,
      kod: kod,
      gunduz: gunduz,
      gunler: [
        GunlukHava(
          tarih: b.tarih,
          max: math.max(b.max, e.max),
          min: math.min(b.min, e.min),
          kod: b.kod,
          uv: e.uv == null ? b.uv : math.max(e.uv!, b.uv ?? 0),
        ),
        ...gunler.skip(1),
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

