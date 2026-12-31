import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Kurtarma: eski sunucudan (kapandı) bir zamanlar indirilmiş dua görsellerini
/// uygulamanın kendi dış klasörüne kopyalar (`Android/data/<paket>/files/dua_yedek/`).
/// Bu klasör yalnız bu uygulamaya ve USB hata ayıklamayla bağlı bilgisayara açıktır;
/// izin istemez, kullanıcıya bir şey göstermez. Görseller kurtarıldıktan sonra kaldırılacak.
class DuaGorselYedek {
  static const _klasorler = ['tavaf_dualari', 'say_dualari'];

  static Future<void> disariKopyala() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dis = await getExternalStorageDirectory();
      if (dis == null) return;
      for (final ad in _klasorler) {
        final kaynak = Directory('${docs.path}/$ad');
        if (!await kaynak.exists()) continue;
        final hedef = Directory('${dis.path}/dua_yedek/$ad');
        await for (final e in kaynak.list()) {
          if (e is! File) continue;
          final dosya = e.uri.pathSegments.last;
          if (dosya.endsWith('.part') || dosya.endsWith('.asset')) continue;
          if (await e.length() == 0) continue;
          final h = File('${hedef.path}/$dosya');
          if (await h.exists() && await h.length() == await e.length()) continue;
          await hedef.create(recursive: true);
          await e.copy(h.path);
        }
      }
    } catch (e) {
      debugPrint('Dua görsel yedeği alınamadı: $e');
    }
  }
}
