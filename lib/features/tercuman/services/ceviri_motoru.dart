import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/backend/backend_config.dart';
import '../../../core/config/servis_config.dart';
import '../data/hazir_cumleler.dart' show Cinsiyet;
import 'hazir_eslesme.dart';
import 'terim_sozlugu.dart';

/// Cihaz modeli yok (ve başka kaynak da yok): paket indirilmeli.
class CeviriPaketiYok implements Exception {
  const CeviriPaketiYok();
}

/// Güvenilir bir çeviri üretilemedi; kullanıcı hazır cümlelere yönlendirilir.
class CeviriYapilamadi implements Exception {
  const CeviriYapilamadi();
}

enum CeviriKaynagi { hazir, sunucu, cihaz }

typedef CeviriSonucu = ({String metin, CeviriKaynagi kaynak});

/// Çeviri motoru. Sıra:
/// 1) Hazır cümle tam eşleşmesi (insan çevirisi),
/// 2) Worker `POST /ceviri` (yalnız [kCeviriUrl] verilmişse),
/// 3) cihazdaki ML Kit modeli (bir kez indirilir, ~30 MB/dil; internetsiz çalışır).
/// 2 ve 3'te dini terimler sözlükle korunur ([TerimKorumasi]).
///
/// Worker `/ceviri` sözleşmesi:
/// ```
/// POST <CEVIRI_URL>   Content-Type: application/json
///                     authorization: Bearer <Firebase kimlik jetonu> (oturum yoksa istek yok)
/// {"q": "⟦T1⟧ nerede başlar?", "source": "tr", "target": "ar"}
/// 200 {"ceviri": "أين يبدأ ⟦T1⟧؟"}
/// ```
/// `q` en çok 3000 karakter; diller 'tr' | 'en' | 'ar'. `⟦Tn⟧` yer tutucuları aynen
/// korunmalıdır. 200 dışı yanıtta uygulama cihaz modeline düşer. Metin saklanmaz/loglanmaz.
///
/// Diller kısa kodlarla: 'tr', 'en', 'ar'.
class CeviriMotoru {
  CeviriMotoru._()
      : _ceviriUrl = kCeviriUrl,
        _client = null,
        _jetonAl = _firebaseJetonu,
        _cihazTest = null,
        _hazirTest = null;

  /// Ağ ve cihaz modeli sahte verilerek sıra/geri düşüş denemesi.
  @visibleForTesting
  CeviriMotoru.test({
    required Future<String> Function(String, String, String) cihaz,
    Future<bool> Function(String, String)? hazir,
    String ceviriUrl = '',
    http.Client? client,
    Future<String?> Function()? jeton,
  })  : _ceviriUrl = ceviriUrl,
        _client = client,
        _jetonAl = jeton ?? (() async => null),
        _cihazTest = cihaz,
        _hazirTest = hazir;

  static final CeviriMotoru instance = CeviriMotoru._();

  final String _ceviriUrl;
  final http.Client? _client;
  final Future<String?> Function() _jetonAl;
  final Future<String> Function(String, String, String)? _cihazTest;
  final Future<bool> Function(String, String)? _hazirTest;

  late final _modeller = OnDeviceTranslatorModelManager();
  final Map<String, OnDeviceTranslator> _cevirmenler = {};

  static TranslateLanguage dil(String kod) => switch (kod) {
        'tr' => TranslateLanguage.turkish,
        'ar' => TranslateLanguage.arabic,
        _ => TranslateLanguage.english,
      };

  /// İki dilin cihaz modeli de var mı (internetsiz çeviri hazır mı)?
  Future<bool> hazirMi(String kaynak, String hedef) async {
    if (_hazirTest != null) return _hazirTest(kaynak, hedef);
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

  /// [cevirAyrintili] sonucunun yalnız metni.
  Future<String> cevir(String metin, String kaynak, String hedef, {bool dini = false}) async =>
      (await cevirAyrintili(metin, kaynak, hedef, dini: dini)).metin;

  /// Metni çevirir ve sonucun hangi kaynaktan geldiğini bildirir. Model yoksa
  /// [CeviriPaketiYok], sonuç anlamsızsa [CeviriYapilamadi]. [dini] (hutbe gibi uzun
  /// metin) ise anlamsız blok yerine orijinali döner, tüm metin boşa gitmez.
  Future<CeviriSonucu> cevirAyrintili(String metin, String kaynak, String hedef, {bool dini = false}) async {
    if (metin.trim().isEmpty || kaynak == hedef) return (metin: metin, kaynak: CeviriKaynagi.hazir);

    final (konusan, muhatap) = await _cinsiyetler();
    final hazir = hazirCeviri(metin, kaynak, hedef, konusan: konusan, muhatap: muhatap);
    if (hazir != null) return (metin: hazir, kaynak: CeviriKaynagi.hazir);

    // Harf içermeyen girdi (sayı, noktalama) çevrilmez.
    if (!_harf.hasMatch(metin)) return (metin: metin, kaynak: CeviriKaynagi.hazir);

    final jeton = _ceviriUrl.isEmpty ? null : await _jeton();
    if (jeton != null) {
      try {
        final s = await _terimli(metin, kaynak, hedef, (m, k, h) => _sunucu(m, k, h, jeton));
        return (metin: s, kaynak: CeviriKaynagi.sunucu);
      } catch (e) {
        debugPrint('CeviriMotoru sunucu olmadı, cihaz modeli: ${e.runtimeType}');
      }
    }

    if (!await hazirMi(kaynak, hedef)) throw const CeviriPaketiYok();
    try {
      return (metin: await _terimli(metin, kaynak, hedef, _cihaz), kaynak: CeviriKaynagi.cihaz);
    } on CeviriYapilamadi {
      if (dini) return (metin: metin, kaynak: CeviriKaynagi.cihaz);
      rethrow;
    }
  }

  /// Terimleri koruyarak çevirir; yer tutucu bozulursa terimsiz çeviriye döner.
  Future<String> _terimli(
    String metin,
    String kaynak,
    String hedef,
    Future<String> Function(String, String, String) motor,
  ) async {
    final koruma = TerimKorumasi.koru(metin, kaynak, hedef);
    if (!koruma.bos) {
      final s = koruma.yerineKoy(await motor(koruma.metin, kaynak, hedef));
      if (s != null && anlamli(metin, s, hedef)) return s.trim();
    }
    // İngilizce hutbede "sermon" Türkçeye "vaaz" diye çevrilmesin.
    final girdi = kaynak == 'en'
        ? metin.replaceAll('Sermon', 'Khutbah').replaceAll('sermon', 'khutbah')
        : metin;
    final s = await motor(girdi, kaynak, hedef);
    if (!anlamli(metin, s, hedef)) throw const CeviriYapilamadi();
    return s.trim();
  }

  static final _harf = RegExp(r'\p{L}', unicode: true);
  static final _arapHarf = RegExp('[\u0621-\u064A]');

  /// Kullanıcıya gösterilmeyecek sonuçlar: boş, harfsiz, yanlış alfabede, yer tutucu
  /// kalıntılı ya da uzun cümlenin aynen geri gelmesi.
  @visibleForTesting
  static bool anlamli(String girdi, String sonuc, String hedef) {
    final s = sonuc.trim();
    if (s.isEmpty || !_harf.hasMatch(s) || s.contains('⟦') || s.contains('⟧')) return false;
    final harfler = _harf.allMatches(s).length;
    final arap = _arapHarf.allMatches(s).length;
    if (hedef == 'ar' ? arap == 0 : arap * 2 > harfler) return false;
    final g = girdi.trim();
    return !(g.split(RegExp(r'\s+')).length >= 3 && g.toLowerCase() == s.toLowerCase());
  }

  /// Worker Firebase kimlik jetonu ister. API kipinde Firebase oturumu yoktur.
  static Future<String?> _firebaseJetonu() async {
    if (BackendConfig.usesApi(BackendFeature.auth)) return null;
    return FirebaseAuth.instance.currentUser?.getIdToken();
  }

  /// Oturum yoksa ya da jeton alınamazsa null: sunucu adımı atlanır.
  Future<String?> _jeton() async {
    try {
      return await _jetonAl().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('CeviriMotoru jeton: ${e.runtimeType}');
      return null;
    }
  }

  Future<String> _sunucu(String metin, String kaynak, String hedef, String jeton) async {
    final c = _client ?? http.Client();
    try {
      final r = await c
          .post(
            Uri.parse(_ceviriUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': kUserAgent,
              'authorization': 'Bearer $jeton',
            },
            body: jsonEncode({'q': metin, 'source': kaynak, 'target': hedef}),
          )
          .timeout(const Duration(seconds: 10));
      // 422: yer tutucu sunucuda bozuldu; boş dönüş terimsiz denemeyi başlatır.
      if (r.statusCode == 422) return '';
      if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
      return (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['ceviri'] as String;
    } finally {
      if (_client == null) c.close();
    }
  }

  Future<String> _cihaz(String metin, String kaynak, String hedef) async {
    try {
      if (_cihazTest != null) return await _cihazTest(metin, kaynak, hedef);
      final c = _cevirmenler['$kaynak>$hedef'] ??=
          OnDeviceTranslator(sourceLanguage: dil(kaynak), targetLanguage: dil(hedef));
      return await c.translateText(metin).timeout(const Duration(seconds: 30));
    } catch (e) {
      debugPrint('CeviriMotoru cihaz modeli: ${e.runtimeType}');
      throw const CeviriYapilamadi();
    }
  }

  /// Tercüman ekranında seçilen hitap şekli (hazır cümlenin Arapça kalıbı).
  Future<(Cinsiyet, Cinsiyet)> _cinsiyetler() async {
    try {
      final p = await SharedPreferences.getInstance();
      Cinsiyet c(String k) => p.getString(k) == 'kadin' ? Cinsiyet.kadin : Cinsiyet.erkek;
      return (c('tercuman_konusan'), c('tercuman_muhatap'));
    } catch (_) {
      return (Cinsiyet.erkek, Cinsiyet.erkek);
    }
  }

  Future<void> kapat() async {
    for (final c in _cevirmenler.values) {
      await c.close();
    }
    _cevirmenler.clear();
  }
}
