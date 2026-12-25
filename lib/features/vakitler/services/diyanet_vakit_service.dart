import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../home/models/prayer_time_model.dart';
import '../models/vakit_konumu.dart';

/// Türkiye il/ilçe namaz vakitleri. Kaynak Diyanet İşleri Başkanlığı'nın vakitleri
/// (ezanvakti.emushaf.net aynası, anahtarsız): `/sehirler/2` (81 il), `/ilceler/{ilId}`,
/// `/vakitler/{ilceId}` (bugünden itibaren yaklaşık 30 gün).
///
/// Diyanet merkez ilçeleri tek vakitte birleştirir (ör. Kadıköy, Üsküdar → "İSTANBUL");
/// listede olmayan ilçe için ilin kendi adını taşıyan kayıt kullanılır.
///
/// Her şey SharedPreferences'ta saklanır; internet yokken önbellekteki günler gösterilir.
class DiyanetVakitService {
  DiyanetVakitService._();
  static final instance = DiyanetVakitService._();

  static const _base = 'https://ezanvakti.emushaf.net';
  static const _turkiyeId = '2';
  static const _kSecili = 'ezan_konum_secili';
  static const _kIller = 'diyanet_iller';
  static String _kIlceler(String ilId) => 'diyanet_ilceler_$ilId';
  static String _kVakit(String ilceId) => 'diyanet_vakit_$ilceId';

  /// Seçili konum (yoksa null). Ana sayfa kartı bunu dinler.
  final secili = ValueNotifier<VakitKonumu?>(null);

  /// Seçili konumun bugünkü vakitleri.
  final bugun = ValueNotifier<PrayerTimeModel?>(null);

  bool _basladi = false;

  /// Uygulama açılışında / ana sayfada bir kez çağrılır: seçimi yükler, vakitleri tazeler.
  Future<void> baslat() async {
    if (_basladi) return;
    _basladi = true;
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kSecili);
    if (raw != null) {
      try {
        secili.value = VakitKonumu.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    await yenile();
  }

  Future<void> sec(VakitKonumu k) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kSecili, jsonEncode(k.toJson()));
    secili.value = k;
    bugun.value = null;
    await yenile();
  }

  Future<void> secimiKaldir() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kSecili);
    secili.value = null;
    bugun.value = null;
  }

  /// Bugünün vaktini önbellekten hemen, gerekirse ağdan tazeleyerek yayınlar.
  Future<void> yenile() async {
    final k = secili.value;
    if (k == null) return;
    try {
      final gunler = await vakitler(k.ilceId);
      bugun.value = gunFor(gunler, DateTime.now());
    } catch (e) {
      debugPrint('DiyanetVakitService.yenile: $e');
    }
  }

  // ---------------------------------------------------------------- listeler

  Future<List<VakitYeri>> iller() => _liste(_kIller, '/sehirler/$_turkiyeId', 'SehirAdi', 'SehirID');

  Future<List<VakitYeri>> ilceler(String ilId) => _liste(_kIlceler(ilId), '/ilceler/$ilId', 'IlceAdi', 'IlceID');

  Future<List<VakitYeri>> _liste(String key, String path, String adAlani, String idAlani) async {
    final p = await SharedPreferences.getInstance();
    final cached = p.getString(key);
    if (cached != null) {
      try {
        return _parseYerler(jsonDecode(cached) as List, adAlani, idAlani);
      } catch (_) {}
    }
    final body = await _get(path);
    final list = jsonDecode(body) as List;
    final out = _parseYerler(list, adAlani, idAlani);
    if (out.isNotEmpty) await p.setString(key, body);
    return out;
  }

  static List<VakitYeri> _parseYerler(List list, String adAlani, String idAlani) {
    final out = [
      for (final e in list)
        if (e is Map && e[idAlani] != null) VakitYeri(id: '${e[idAlani]}', ad: turkceBaslik('${e[adAlani]}')),
    ];
    out.sort((a, b) => trKarsilastir(a.ad, b.ad));
    return out;
  }

  // ---------------------------------------------------------------- vakitler

  /// İlçenin günlük vakitleri (tarih sırasıyla). Önbellekte bugünden itibaren en az 5 gün
  /// varsa ağa çıkmaz; ağ hatasında önbellekteki ne varsa döner.
  Future<List<PrayerTimeModel>> vakitler(String ilceId, {bool zorla = false}) async {
    final p = await SharedPreferences.getInstance();
    final key = _kVakit(ilceId);
    List<PrayerTimeModel> cached = const [];
    final raw = p.getString(key);
    if (raw != null) {
      try {
        cached = parseVakitler(jsonDecode(raw) as List);
      } catch (_) {}
    }
    final bugunStr = _tarihStr(DateTime.now());
    final kalan = cached.where((g) => g.date.compareTo(bugunStr) >= 0).length;
    if (!zorla && kalan >= 5) return cached;
    try {
      final body = await _get('/vakitler/$ilceId');
      final fresh = parseVakitler(jsonDecode(body) as List);
      if (fresh.isNotEmpty) {
        await p.setString(key, body);
        return fresh;
      }
    } catch (e) {
      if (cached.isEmpty) rethrow;
      debugPrint('Diyanet vakit ağdan alınamadı, önbellek kullanılıyor: $e');
    }
    return cached;
  }

  static PrayerTimeModel? gunFor(List<PrayerTimeModel> gunler, DateTime t) {
    final s = _tarihStr(t);
    for (final g in gunler) {
      if (g.date == s) return g;
    }
    return null;
  }

  static const _gunler = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

  /// API yanıtını PrayerTimeModel listesine çevirir (testte de kullanılır).
  @visibleForTesting
  static List<PrayerTimeModel> parseVakitler(List list) {
    final out = <PrayerTimeModel>[];
    for (final e in list) {
      if (e is! Map) continue;
      // "18.12.2026"
      final parts = '${e['MiladiTarihKisa'] ?? ''}'.split('.');
      if (parts.length != 3) continue;
      final d = int.tryParse(parts[0]), m = int.tryParse(parts[1]), y = int.tryParse(parts[2]);
      if (d == null || m == null || y == null) continue;
      final t = DateTime(y, m, d);
      out.add(
        PrayerTimeModel(
          date: _tarihStr(t),
          day: _gunler[t.weekday - 1],
          hicri: '${e['HicriTarihUzun'] ?? ''}',
          imsak: '${e['Imsak'] ?? ''}',
          gunes: '${e['Gunes'] ?? ''}',
          ogle: '${e['Ogle'] ?? ''}',
          ikindi: '${e['Ikindi'] ?? ''}',
          aksam: '${e['Aksam'] ?? ''}',
          yatsi: '${e['Yatsi'] ?? ''}',
        ),
      );
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  static String _tarihStr(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  Future<String> _get(String path) async {
    final r = await http.get(Uri.parse('$_base$path')).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return utf8.decode(r.bodyBytes);
  }

  // ---------------------------------------------------------------- GPS

  /// Cihaz konumundan il ve ilçeyi bulur. İzin/servis yoksa veya Türkiye dışındaysa
  /// [KonumBulunamadi] fırlatır.
  Future<VakitKonumu> konumdanBul() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw const KonumBulunamadi(KonumHata.servisKapali);
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      throw const KonumBulunamadi(KonumHata.izinYok);
    }
    final pos =
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)),
        ).catchError((Object _) async {
          final last = await Geolocator.getLastKnownPosition();
          if (last == null) throw const KonumBulunamadi(KonumHata.konumAlinamadi);
          return last;
        });

    final marks = await Geocoding(
      locale: const Locale('tr', 'TR'),
    ).placemarkFromCoordinates(pos.latitude, pos.longitude).catchError((Object _) => <Placemark>[]);
    if (marks.isEmpty) throw const KonumBulunamadi(KonumHata.yerBulunamadi);
    final pm = marks.first;
    if ((pm.isoCountryCode ?? 'TR').toUpperCase() != 'TR') throw const KonumBulunamadi(KonumHata.turkiyeDisi);

    final ilAdi = pm.administrativeArea ?? '';
    final il = eslestir(await iller(), [ilAdi]);
    if (il == null) throw const KonumBulunamadi(KonumHata.yerBulunamadi);
    final ilceList = await ilceler(il.id);
    final ilce =
        eslestir(ilceList, [pm.subAdministrativeArea, pm.locality]) ??
        eslestir(ilceList, [il.ad]) ??
        (ilceList.isNotEmpty ? ilceList.first : null);
    if (ilce == null) throw const KonumBulunamadi(KonumHata.yerBulunamadi);
    return VakitKonumu(ilId: il.id, ilAd: il.ad, ilceId: ilce.id, ilceAd: ilce.ad, gpsIle: true);
  }

  /// Adı adaylardan biriyle (büyük/küçük harf ve Türkçe karakter farkı gözetmeden) eşleşen yer.
  @visibleForTesting
  static VakitYeri? eslestir(List<VakitYeri> yerler, List<String?> adaylar) {
    for (final a in adaylar) {
      if (a == null || a.trim().isEmpty) continue;
      const ekler = {'ili', 'ilcesi', 'province', 'merkez'};
      final n = a.trim().split(RegExp(r'\s+')).map(sadelestir).where((w) => !ekler.contains(w)).join();
      if (n.isEmpty) continue;
      for (final y in yerler) {
        if (sadelestir(y.ad) == n) return y;
      }
    }
    return null;
  }
}

/// İl veya ilçe (Diyanet kimliği + görünen ad).
class VakitYeri {
  const VakitYeri({required this.id, required this.ad});
  final String id;
  final String ad;
}

enum KonumHata { servisKapali, izinYok, konumAlinamadi, yerBulunamadi, turkiyeDisi }

class KonumBulunamadi implements Exception {
  const KonumBulunamadi(this.neden);
  final KonumHata neden;
  @override
  String toString() => 'KonumBulunamadi($neden)';
}

/// "BAŞAKŞEHİR" → "Başakşehir", "AFYONKARAHİSAR" → "Afyonkarahisar".
String turkceBaslik(String s) {
  final kelimeler = s.trim().split(RegExp(r'\s+'));
  return kelimeler
      .map((w) {
        if (w.isEmpty) return w;
        final ilk = w.substring(0, 1);
        final kalan = w.substring(1);
        return _trUpper(ilk) + _trLower(kalan);
      })
      .join(' ');
}

String _trLower(String s) => s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
String _trUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Karşılaştırma için: küçük harf, Türkçe harfler ASCII'ye, boşluk/noktalama yok.
String sadelestir(String s) {
  const map = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};
  final l = _trLower(s);
  final b = StringBuffer();
  for (final ch in l.split('')) {
    final m = map[ch] ?? ch;
    if (RegExp(r'[a-z0-9]').hasMatch(m)) b.write(m);
  }
  return b.toString();
}

/// Türkçe alfabe sırası.
int trKarsilastir(String a, String b) {
  const alfabe = 'abcçdefgğhıijklmnoöprsştuüvyz';
  int rank(String ch) {
    final i = alfabe.indexOf(ch);
    return i < 0 ? 100 + ch.codeUnitAt(0) : i;
  }

  final x = _trLower(a), y = _trLower(b);
  final n = x.length < y.length ? x.length : y.length;
  for (var i = 0; i < n; i++) {
    final c = rank(x[i]) - rank(y[i]);
    if (c != 0) return c;
  }
  return x.length - y.length;
}
