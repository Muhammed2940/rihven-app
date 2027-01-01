import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../backend/backend_config.dart';

/// Tam API derlemesine (`BACKEND=api`) güncelleyen cihazda eski Firebase derlemesinden kalanlar:
/// kalıcı Firebase Auth oturumu (SDK arka planda jeton yenilemesin) ve Firestore'un diskteki
/// çevrimdışı önbelleği (kişisel veri). İkisi de YEREL işlemdir; Firebase'e istek gitmez.
///
/// Açılışta, Firebase başlatıldıktan sonra ve başka hiçbir Firestore erişiminden önce çağrılır.
/// Firestore önbelleği bir kez temizlenir (`firebase_artik_temizlendi`). Hata fırlatmaz.
class FirebaseArtikTemizligi {
  FirebaseArtikTemizligi._();

  static const doneKey = 'firebase_artik_temizlendi';

  static Future<void> calistir() async {
    if (!BackendConfig.isApi) return;
    try {
      if (FirebaseAuth.instance.currentUser != null) await FirebaseAuth.instance.signOut();
    } catch (e) {
      debugPrint('Eski Firebase oturumu kapatılamadı: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(doneKey) == true) return;
      await FirebaseFirestore.instance.clearPersistence();
      await prefs.setBool(doneKey, true);
    } catch (e) {
      debugPrint('Eski Firestore önbelleği silinemedi: $e');
    }
  }
}
