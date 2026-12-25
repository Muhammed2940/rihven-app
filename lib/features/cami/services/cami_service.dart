import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../../core/providers/locale_provider.dart';
import '../data/cami_bilgi_repository.dart';
import '../models/cami.dart';

/// En yakın camiler ve cami ayrıntıları.
/// - Cami konumu, adı, adresi, kadın bölümü, tuvalet, engelli erişimi: OpenStreetMap (Overpass API).
/// - Çevredeki otopark, kütüphane/okuma salonu, Kur'an kursu, gençlik merkezi, vakıf/dernek:
///   aynı kaynakta caminin etrafında ayrı bir sorgu.
/// - Tarihçe ve fotoğraf: OSM'deki `wikipedia` etiketi varsa Vikipedi özeti.
/// - Vakıf iletişim/IBAN gibi OSM'de olmayanlar: `cami_bilgileri` (CamiBilgiRepository: Firebase ya da API; yönetici girer,
///   kullanıcı `cami_bilgi_onerileri`ne öneri gönderir).
class CamiService {
  CamiService._();
  static final instance = CamiService._();

  // Sorgu kullanıcının konumunu içerir: yalnız AB sunucuları (overpass-api.de Almanya, kumi.systems Avusturya). Politikada
  // "OpenStreetMap Overpass (AB)" olarak geçmeli; yeni sunucu eklenirse metin de güncellenmeli.
  static const _sunucular = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];
  static const _ua = 'Rihven/1.0 (com.hekzapot.umrerehberim)';

  // Aynı oturumda tekrar sorgu atmamak için basit bellek önbelleği.
  final _tesisCache = <String, List<CamiTesis>>{};
  final _wikiCache = <String, WikiOzet?>{};

  Future<Position> konum() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw const CamiKonumHatasi(servisKapali: true);
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      throw const CamiKonumHatasi(servisKapali: false);
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      rethrow;
    }
  }

  /// [lat],[lng] çevresindeki camiler, yakından uzağa. Az sonuç çıkarsa yarıçapı büyütür.
  Future<List<Cami>> yakinCamiler(double lat, double lng) async {
    List<Cami> sonuc = const [];
    for (final r in const [1500, 4000, 10000]) {
      final q =
          '[out:json][timeout:25];'
          'nwr(around:$r,$lat,$lng)[amenity=place_of_worship][religion=muslim];'
          'out center tags 150;';
      final els = await _overpass(q);
      sonuc = [
        for (final e in els)
          if (_cami(e) case final c?) c.copyWith(mesafe: Geolocator.distanceBetween(lat, lng, c.lat, c.lng)),
      ]..sort((a, b) => a.mesafe.compareTo(b.mesafe));
      if (sonuc.length >= 5) break;
    }
    return sonuc;
  }

  static Cami? _cami(Map<String, dynamic> e) {
    final p = _nokta(e);
    if (p == null) return null;
    final tags = _tags(e);
    return Cami(
      id: '${e['type']}_${e['id']}',
      ad: tags['name:tr'] ?? tags['name'] ?? '',
      lat: p.$1,
      lng: p.$2,
      tags: tags,
    );
  }

  /// Caminin çevresindeki tesisler (türlerine göre yakından uzağa).
  Future<List<CamiTesis>> cevreTesisleri(Cami c) async {
    final hit = _tesisCache[c.id];
    if (hit != null) return hit;
    final a = '${c.lat},${c.lng}';
    final q =
        '[out:json][timeout:25];('
        'nwr(around:400,$a)[amenity=parking];'
        'nwr(around:600,$a)[amenity=library];'
        'nwr(around:600,$a)[name~"[Kk]ütüphane|KÜTÜPHANE|[Oo]kuma [Ss]alonu|OKUMA SALONU|[Kk]itap [Kk]afe"];'
        'nwr(around:800,$a)[name~"[Kk]ur.?[aâ]n [Kk]urs|KUR.?[AÂ]N KURS|[Hh]afızlık|HAFIZLIK"];'
        'nwr(around:1500,$a)[name~"[Gg]ençlik [Mm]erkez|GENÇLİK MERKEZ"];'
        'nwr(around:1500,$a)[community_centre=youth_centre];'
        'nwr(around:500,$a)[name~"[Vv]akf|VAKF|[Dd]erne[gğ]|DERNE[GĞ]"];'
        'nwr(around:300,$a)[amenity=toilets];'
        'nwr(around:300,$a)[amenity~"^(drinking_water|fountain|water_point)\$"];'
        ');out center tags;';
    final els = await _overpass(q);
    final gorulen = <String>{};
    final out = <CamiTesis>[];
    for (final e in els) {
      final key = '${e['type']}_${e['id']}';
      if (key == c.id || !gorulen.add(key)) continue;
      final p = _nokta(e);
      if (p == null) continue;
      final t = _tags(e);
      final tur = tesisTuru(t);
      if (tur == null) continue;
      out.add(
        CamiTesis(
          tur: tur,
          ad: t['name'],
          lat: p.$1,
          lng: p.$2,
          mesafe: Geolocator.distanceBetween(c.lat, c.lng, p.$1, p.$2),
          ek: tur == TesisTuru.otopark ? _otoparkEk(t) : null,
        ),
      );
    }
    out.sort((x, y) {
      final k = x.tur.index - y.tur.index;
      return k != 0 ? k : x.mesafe.compareTo(y.mesafe);
    });
    _tesisCache[c.id] = out;
    return out;
  }

  /// OSM etiketlerinden tesis türü (ad desenleri, tür etiketinden önce gelir).
  @visibleForTesting
  static TesisTuru? tesisTuru(Map<String, String> t) {
    final ad = (t['name'] ?? '').toLowerCase();
    if (RegExp(r"kur.?[aâ]n kurs|hafızlık").hasMatch(ad)) return TesisTuru.kuranKursu;
    if (ad.contains('gençlik merkez') || t['community_centre'] == 'youth_centre') return TesisTuru.genclikMerkezi;
    if (t['amenity'] == 'library' || RegExp(r'kütüphane|okuma salonu|kitap kafe').hasMatch(ad)) {
      return TesisTuru.kutuphane;
    }
    if (RegExp(r'vakf|derne[gğ]').hasMatch(ad)) return TesisTuru.vakifDernek;
    switch (t['amenity']) {
      case 'parking':
        return TesisTuru.otopark;
      case 'toilets':
        return TesisTuru.tuvalet;
      case 'drinking_water' || 'fountain' || 'water_point':
        return TesisTuru.cesme;
    }
    return null;
  }

  static String? _otoparkEk(Map<String, String> t) {
    final parts = <String>[
      if (t['fee'] == 'no') l10n.camiParkFree else if (t['fee'] == 'yes') l10n.camiParkPaid,
      if (t['parking'] == 'multi-storey')
        l10n.camiParkMulti
      else if (t['parking'] == 'underground')
        l10n.camiParkUnderground,
      if (int.tryParse(t['capacity'] ?? '') case final n?) l10n.camiParkCapacity(n),
      if (t['access'] == 'private' || t['access'] == 'customers') l10n.camiParkPrivate,
    ];
    return parts.isEmpty ? null : parts.join(' • ');
  }

  Future<List<Map<String, dynamic>>> _overpass(String q) async {
    Object? sonHata;
    for (final url in _sunucular) {
      try {
        final r = await http
            .post(Uri.parse(url), headers: {'User-Agent': _ua}, body: {'data': q})
            .timeout(const Duration(seconds: 30));
        if (r.statusCode != 200) {
          sonHata = 'HTTP ${r.statusCode}';
          continue;
        }
        final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        return [
          for (final e in (d['elements'] as List? ?? const []))
            if (e is Map<String, dynamic>) e,
        ];
      } catch (e) {
        sonHata = e;
      }
    }
    throw Exception('Overpass: $sonHata');
  }

  static (double, double)? _nokta(Map<String, dynamic> e) {
    final la = e['lat'] ?? (e['center'] as Map?)?['lat'];
    final ln = e['lon'] ?? (e['center'] as Map?)?['lon'];
    if (la is num && ln is num) return (la.toDouble(), ln.toDouble());
    return null;
  }

  static Map<String, String> _tags(Map<String, dynamic> e) => {
    for (final x in ((e['tags'] as Map?) ?? const {}).entries) '${x.key}': '${x.value}',
  };

  // ---------------------------------------------------------------- Vikipedi

  /// OSM `wikipedia` etiketi ("tr:Süleymaniye Camii") için kısa özet ve görsel.
  Future<WikiOzet?> wikipedia(Cami c) async {
    final tag = c.tag('wikipedia');
    if (tag == null) return null;
    if (_wikiCache.containsKey(tag)) return _wikiCache[tag];
    final i = tag.indexOf(':');
    final dil = i > 0 && i <= 3 ? tag.substring(0, i) : 'tr';
    final baslik = (i > 0 && i <= 3 ? tag.substring(i + 1) : tag).replaceAll(' ', '_');
    WikiOzet? sonuc;
    try {
      final r = await http
          .get(
            Uri.parse('https://$dil.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(baslik)}'),
            headers: {'User-Agent': _ua},
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final ozet = '${d['extract'] ?? ''}'.trim();
        if (ozet.isNotEmpty) {
          sonuc = WikiOzet(
            ozet: ozet,
            gorsel: (d['thumbnail'] as Map?)?['source'] as String?,
            url: ((d['content_urls'] as Map?)?['mobile'] as Map?)?['page'] as String?,
          );
        }
      }
    } catch (e) {
      debugPrint('Vikipedi: $e');
    }
    _wikiCache[tag] = sonuc;
    return sonuc;
  }

  // ---------------------------------------------------------------- cami bilgileri (Firebase ya da API)
  CamiBilgiRepository get _repo => CamiBilgiRepository.instance;

  Stream<CamiBilgisi?> bilgiIzle(String camiId) => _repo.bilgiIzle(camiId);

  /// Yönetici: bilgiyi doğrudan yayınlar.
  Future<void> bilgiKaydet(Cami c, CamiBilgisi b) => _repo.bilgiKaydet(c, b);

  /// Kullanıcı: yönetici onayına öneri gönderir.
  Future<void> oneriGonder(Cami c, CamiBilgisi b) => _repo.oneriGonder(c, b);

  /// Yönetici: bu caminin bekleyen önerileri.
  Stream<List<CamiOnerisi>> onerileriIzle(String camiId) => _repo.onerileriIzle(camiId);

  /// Yönetici: öneriyi yayınlar ve siler.
  Future<void> oneriyiUygula(Cami c, CamiOnerisi o) => _repo.oneriyiUygula(c, o);

  Future<void> oneriyiSil(CamiOnerisi o) => _repo.oneriyiSil(o);
}

class CamiKonumHatasi implements Exception {
  const CamiKonumHatasi({required this.servisKapali});
  final bool servisKapali;
}

class WikiOzet {
  const WikiOzet({required this.ozet, this.gorsel, this.url});
  final String ozet;
  final String? gorsel;
  final String? url;
}
