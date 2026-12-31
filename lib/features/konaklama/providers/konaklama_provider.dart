import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../paketler/providers/personal_plan_provider.dart';
import '../data/konaklama_repository.dart';
import '../models/konaklama_model.dart';

/// Kaydın sonucu: cihaza her durumda yazılır.
enum KonaklamaKayit {
  /// Sunucu onayladı.
  tamam,

  /// Yanıt gelmedi (internet yok); Firestore kuyruğundan sonra gönderilir.
  bekliyor,

  /// Sunucu reddetti ya da hata verdi.
  hata,
}

/// Bireysel kullanıcının konaklama/profil bilgisi. Çevrimdışı için SharedPreferences'ta
/// `cached_konaklama_<uid>` anahtarında tutulur; çıkışta ve hesap silmede temizlenir.
class KonaklamaProvider extends ChangeNotifier {
  static const keyPrefix = 'cached_konaklama_';

  String? _uid;
  KonaklamaBilgisi _bilgi = const KonaklamaBilgisi();
  bool _yuklendi = false;
  Future<void>? _yukleme;
  Future<void>? _sunucu;

  /// Her kayıtta artar; geç gelen sunucu yanıtı yeni kaydın üzerine yazmasın.
  int _surum = 0;

  KonaklamaBilgisi get bilgi => _bilgi;

  /// Cihaz kopyası okundu mu? (Okunmadan "otel ekle" kartı gösterilmez.)
  bool get yuklendi => _yuklendi;

  /// Aynı uid için tekrar çağrılırsa ilk yüklemeyi döndürür. build içinden çağrılabilir:
  /// dinleyiciler ilk `await`ten sonra haberdar edilir.
  Future<void> loadFor(String uid) {
    if (_uid == uid) return _yukleme ?? Future.value();
    _uid = uid;
    _bilgi = const KonaklamaBilgisi();
    _yuklendi = false;
    return _yukleme = _yukle(uid);
  }

  /// Cihaz kopyasından sonra sunucu yanıtını da bekler (form boş açılıp eski kaydın
  /// üzerine yazmasın).
  Future<void> sunucuyuBekle(String uid) async {
    await loadFor(uid);
    await _sunucu;
  }

  Future<void> _yukle(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$keyPrefix$uid');
      if (_uid != uid) return;
      if (raw != null) _bilgi = KonaklamaBilgisi.fromJson(jsonDecode(raw));
    } catch (e) {
      debugPrint('Konaklama önbelleği okunamadı: $e');
    }
    if (_uid != uid) return;
    _yuklendi = true;
    notifyListeners();
    // Sunucu beklenmez: ekranlar cihaz kopyasıyla hemen açılır.
    _sunucu = _sunucudanOku(uid);
    unawaited(_sunucu);
  }

  Future<void> _sunucudanOku(String uid) async {
    final surum = _surum;
    try {
      final uzak = await KonaklamaRepository.instance.getir(uid).timeout(const Duration(seconds: 10));
      // Sunucuda kayıt yoksa cihaz kopyası silinmez (henüz gönderilmemiş olabilir).
      if (_uid != uid || uzak == null || surum != _surum) return;
      _bilgi = uzak;
      notifyListeners();
      await _cihazaYaz(uid);
      await _planaYansit(uid, yalnizDolu: true);
    } catch (e) {
      debugPrint('Konaklama sunucudan okunamadı: $e');
    }
  }

  Future<KonaklamaKayit> kaydet(KonaklamaBilgisi yeni) async {
    final uid = _uid;
    if (uid == null) return KonaklamaKayit.hata;
    _surum++;
    _bilgi = yeni;
    notifyListeners();
    await _cihazaYaz(uid);
    await _planaYansit(uid);
    try {
      await KonaklamaRepository.instance.kaydet(uid, yeni).timeout(const Duration(seconds: 10));
      return KonaklamaKayit.tamam;
    } on TimeoutException {
      return KonaklamaKayit.bekliyor;
    } catch (e) {
      debugPrint('Konaklama kaydedilemedi: $e');
      return KonaklamaKayit.hata;
    }
  }

  /// Otel adı ve tarihleri paket ekranlarının okuduğu kişisel plana da yazılır
  /// (ana sayfa/aile takibi). Onaylı Full pakette bunları yönetici belirler; dokunulmaz.
  Future<void> _planaYansit(String uid, {bool yalnizDolu = false}) async {
    try {
      await personalPlan.loadFor(uid);
      if (_uid != uid || personalPlan.isApprovedFull) return;
      CityPlan plan(SehirKonaklama s, CityPlan eski) => CityPlan(
        start: s.giris ?? (yalnizDolu ? eski.start : null),
        end: s.cikis ?? (yalnizDolu ? eski.end : null),
        hotel: s.ad.isNotEmpty || !yalnizDolu ? s.ad : eski.hotel,
      );
      await personalPlan.saveCities(
        mekke: plan(_bilgi.mekke, personalPlan.mekke),
        medine: plan(_bilgi.medine, personalPlan.medine),
      );
    } catch (e) {
      debugPrint('Kişisel plana yansıtılamadı: $e');
    }
  }

  Future<void> _cihazaYaz(String uid) async {
    try {
      await (await SharedPreferences.getInstance()).setString('$keyPrefix$uid', jsonEncode(_bilgi.toJson()));
    } catch (e) {
      debugPrint('Konaklama önbelleğe yazılamadı: $e');
    }
  }

  /// Çıkışta bellekteki veriyi bırakır (yerel anahtarlar LoginProvider'da silinir).
  void clear() {
    _uid = null;
    _yukleme = null;
    _sunucu = null;
    _bilgi = const KonaklamaBilgisi();
    _yuklendi = false;
    notifyListeners();
  }
}

/// Uygulama genelinde tek örnek (personalPlan gibi); main.dart'ta Provider'a da verilir.
final konaklamaProvider = KonaklamaProvider();
