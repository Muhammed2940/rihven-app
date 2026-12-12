import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:http/http.dart' as http;

/// Model yok ve internet de yok: çeviri yapılamıyor.
class CeviriPaketiYok implements Exception {
  const CeviriPaketiYok();
}

/// Çeviri motoru.
///
/// 1) İnternet varsa Google çevirisi (bulut; telefondaki modelden belirgin şekilde daha doğru).
/// 2) Yoksa cihazdaki ML Kit modeli (bir kez indirilir, ~30 MB/dil; internetsiz çalışır).
/// Dini metinlerde (hutbe) "sermon" → "khutbah" ön işlemiyle Türkçede "vaaz" değil "hutbe" çıkar.
///
/// Diller kısa kodlarla: 'tr', 'en', 'ar'.
class CeviriMotoru {
  CeviriMotoru._();

  static final CeviriMotoru instance = CeviriMotoru._();

  final _modeller = OnDeviceTranslatorModelManager();
  final Map<String, OnDeviceTranslator> _cevirmenler = {};

  static TranslateLanguage dil(String kod) => switch (kod) {
        'tr' => TranslateLanguage.turkish,
        'ar' => TranslateLanguage.arabic,
        _ => TranslateLanguage.english,
      };

  /// İki dilin cihaz modeli de var mı (internetsiz çeviri hazır mı)?
  Future<bool> hazirMi(String kaynak, String hedef) async {
    try {
      for (final k in {kaynak, hedef}) {
        if (!await _modeller.isModelDownloaded(dil(k).bcpCode)) return false;
      }
      return true;
    } catch (e) {
      debugPrint('CeviriMotoru.hazirMi: $e');
      return false;
    }
  }

  /// Eksik cihaz modellerini indirir (bir kez). Ağ yoksa hata fırlatır.
  Future<void> hazirla(String kaynak, String hedef, {bool yalnizWifi = false}) async {
    for (final k in {kaynak, hedef}) {
      final kod = dil(k).bcpCode;
      if (!await _modeller.isModelDownloaded(kod)) {
        final ok = await _modeller.downloadModel(kod, isWifiRequired: yalnizWifi);
        if (!ok) throw StateError('Model indirilemedi: $kod');
      }
    }
  }

  Future<bool> modeliSil(String kod) => _modeller.deleteModel(dil(kod).bcpCode);

  Future<bool> modelVarMi(String kod) => _modeller.isModelDownloaded(dil(kod).bcpCode);

  /// Metni çevirir: önce çevrimiçi, olmazsa cihaz modeli. İkisi de yoksa [CeviriPaketiYok].
  Future<String> cevir(String metin, String kaynak, String hedef, {bool dini = false}) async {
    if (metin.trim().isEmpty || kaynak == hedef) return metin;
    final girdi = (dini && kaynak == 'en') ? _hutbeTerimleri(metin) : metin;
    try {
      return await _cevrimici(girdi, kaynak, hedef);
    } catch (e) {
      debugPrint('CeviriMotoru çevrimiçi olmadı, cihaz modeli: $e');
    }
    if (!await hazirMi(kaynak, hedef)) throw const CeviriPaketiYok();
    final anahtar = '$kaynak>$hedef';
    final c = _cevirmenler[anahtar] ??= OnDeviceTranslator(sourceLanguage: dil(kaynak), targetLanguage: dil(hedef));
    return c.translateText(girdi);
  }

  static String _hutbeTerimleri(String s) => s
      .replaceAll('Sermons', 'Khutbahs')
      .replaceAll('sermons', 'khutbahs')
      .replaceAll('Sermon', 'Khutbah')
      .replaceAll('sermon', 'khutbah');

  /// Google çevirisi (uzun metin satır sınırlarından bölünür).
  Future<String> _cevrimici(String metin, String kaynak, String hedef) async {
    final parcalar = <String>[];
    var tampon = StringBuffer();
    for (final satir in metin.split('\n')) {
      if (tampon.length + satir.length > 1500 && tampon.isNotEmpty) {
        parcalar.add(tampon.toString());
        tampon = StringBuffer();
      }
      if (tampon.isNotEmpty) tampon.write('\n');
      tampon.write(satir);
    }
    if (tampon.isNotEmpty) parcalar.add(tampon.toString());

    final sonuc = StringBuffer();
    for (final p in parcalar) {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx',
        'sl': kaynak,
        'tl': hedef,
        'dt': 't',
        'q': p,
      });
      final r = await http.get(uri, headers: {'User-Agent': 'Mozilla/5.0'}).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
      final d = jsonDecode(utf8.decode(r.bodyBytes)) as List;
      if (sonuc.isNotEmpty) sonuc.write('\n');
      for (final x in (d[0] as List)) {
        sonuc.write((x as List)[0] ?? '');
      }
    }
    final s = sonuc.toString().trim();
    if (s.isEmpty) throw const FormatException('boş çeviri');
    return s;
  }

  Future<void> kapat() async {
    for (final c in _cevirmenler.values) {
      await c.close();
    }
    _cevirmenler.clear();
  }
}
