import 'package:flutter/foundation.dart';

import '../../auth/models/user_model.dart';
import '../../shops/data/shop_repository.dart';

/// Esnaf görüntülenme sayacı: misafir bir dükkanın detayını açınca
/// `shops/{id}.view_count` tam olarak +1 artar (Firebase: kurallar yalnız +1'e izin verir; API: sunucu
/// kişi+dükkan başına 10 dakikada bir sayar).
/// Uygulama oturumu başına dükkan başına en fazla bir kez; ateşle-unut, hatalar yutulur.
class ShopViewCounter {
  static final Set<String> _seen = {};

  static void record(String shopId, UserModel? user) {
    if (shopId.isEmpty || user == null || user.userType != UserType.misafir) return;
    if (!_seen.add(shopId)) return;
    ShopRepository.instance.recordView(shopId).catchError((Object e) => debugPrint('ShopViewCounter: $e'));
  }
}
