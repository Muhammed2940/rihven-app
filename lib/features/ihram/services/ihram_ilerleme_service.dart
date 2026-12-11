import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// İhram aşamalarının "Tamamlandım" işaretlerini saklar.
class IhramIlerlemeService {
  IhramIlerlemeService._();

  /// Tamamlanan aşama kimlikleri (liste).
  static const String anahtar = 'ihram_adim';

  /// "Mikata yaklaşınca bildir" tercihi.
  static const String bildirimAnahtari = 'ihram_bildirim';

  static Future<Set<String>> yukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(anahtar) ?? const []).toSet();
    } catch (e) {
      debugPrint('IhramIlerlemeService.yukle: $e');
      return {};
    }
  }

  static Future<void> kaydet(Set<String> tamamlanan) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(anahtar, tamamlanan.toList());
    } catch (e) {
      debugPrint('IhramIlerlemeService.kaydet: $e');
    }
  }

  static Future<bool> bildirimAcikMi() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(bildirimAnahtari) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> bildirimAyarla(bool acik) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(bildirimAnahtari, acik);
    } catch (e) {
      debugPrint('IhramIlerlemeService.bildirimAyarla: $e');
    }
  }
}
