import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/cuma_bilgisi.dart';

/// `content/cuma` okuma/yazma. Okuma: oturum açmış herkes; yazma: süper admin.
class CumaService {
  CumaService._();

  static DocumentReference<Map<String, dynamic>> get _doc =>
      FirebaseFirestore.instance.collection('content').doc('cuma');

  /// Canlı bilgi. Okunamazsa (girişsiz kullanım, ağ yok) boş bilgi döner.
  static Stream<CumaBilgisi> izle() => _doc
      .snapshots()
      .map((s) => CumaBilgisi.fromMap(s.data()))
      .handleError((Object _) {});

  static Future<void> kaydet(CumaSehir sehir, CumaSehirBilgisi bilgi) => _doc.set({
        sehir.name: bilgi.toMap(),
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
}
