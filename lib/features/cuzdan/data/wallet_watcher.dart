import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../common/services/local_notification_service.dart';
import '../../../core/providers/locale_provider.dart';
import '../../esnaf/data/esnaf_repository.dart';
import '../../esnaf/models/shop_transaction.dart';
import '../widgets/cuzdan_widgets.dart';

/// Uygulama açıkken misafirin yeni alışverişini dinler ve yerel bildirim gösterir
/// (FCM yok). Yeni işlemler [EsnafRepository.newGuestTransactions] ile gelir (Firebase: son işlem
/// dinlenir; API: `user:<uid>` kanalı). Abonelikten önceki kayıtlar bildirilmez.
///
/// QR ekranı ya da cüzdan açıkken ([suppress]) bildirim gösterilmez; o ekranlar
/// işlemi zaten kendileri gösterir.
class WalletWatcher {
  WalletWatcher._();
  static final instance = WalletWatcher._();

  StreamSubscription<ShopTransaction>? _sub;
  int _suppressCount = 0;

  /// Bildirim bastırma: ekran açılınca `suppress(true)`, kapanınca `suppress(false)`.
  void suppress(bool on) {
    _suppressCount += on ? 1 : -1;
    if (_suppressCount < 0) _suppressCount = 0;
  }

  /// Birden çok kez çağrılabilir; oturum değişince dinlemeyi depo kendisi yeniler.
  void start() {
    _sub ??= EsnafRepository.instance.newGuestTransactions().listen(
      (tx) {
        if (tx.isCancelled || _suppressCount > 0) return;
        _notify(tx);
      },
      onError: (Object e) => debugPrint('WalletWatcher: $e'),
    );
  }

  void _notify(ShopTransaction tx) {
    final t = l10n;
    final amount = formatSar(tx.amountNet);
    final body = tx.pointsSpent > 0
        ? t.cuzdanNotifSpent(tx.shopName, amount, tx.pointsSpent)
        : t.cuzdanNotifEarned(tx.shopName, amount, tx.pointsEarned);
    LocalNotificationService.show(t.cuzdanSuccessTitle, body, key: 'shop_tx_${tx.id}');
  }
}
