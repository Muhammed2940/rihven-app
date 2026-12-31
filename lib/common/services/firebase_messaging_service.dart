import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../core/providers/locale_provider.dart';
import '../../core/utils/firebase_init.dart';
import '../../features/sos/sos_open.dart';
import 'genel_push_service.dart';
import 'local_notification_service.dart';

/// Uygulama kapalıyken gelen bildirim. Üst düzey (top-level) olmalı.
/// `notification` içeren FCM mesajlarını Android sistemi kendisi gösterir
/// (kanal: AndroidManifest'teki `high_importance_channel`).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await ensureFirebaseInitialized();
  debugPrint('Arka plan bildirimi: ${message.notification?.title}');
}

/// FCM izin, token ve topic işlemleri.
///
/// Sunucu yok: Firebase konsolundaki Messaging kampanyaları `agency_<id>` /
/// `trip_<id>` topic'lerine gönderilir. Ön planda gelen mesaj yerel bildirim olarak gösterilir.
class FirebaseApi {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Ön plan dinleyicisini kurar. Android'de bildirim izni konum izin akışında
  /// (girişten sonra) istenir; iki izin penceresi çakışmasın diye burada istenmez.
  Future<void> initNotifications({void Function(RemoteMessage)? onForegroundMessage}) async {
    LocalNotificationService.onTap = SosOpen.fromPayload;
    await LocalNotificationService.init();
    await _listenTaps();
    if (defaultTargetPlatform != TargetPlatform.android) {
      await _messaging.requestPermission(alert: true, badge: true, sound: true);
      await _messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    }
    FirebaseMessaging.onMessage.listen((m) {
      // SOS: uygulama açıkken SosWatcher sesli bildirimi zaten gösteriyor.
      if (m.data['kind'] == 'sos') return;
      final n = m.notification;
      if (n != null && defaultTargetPlatform == TargetPlatform.android) {
        // Genel bildirim: uygulama açıkken GenelBildirimWatcher da aynı kaydı gösterir; aynı
        // anahtar verilince ekranda tek bildirim kalır.
        final genelId = m.data['genel_id'];
        final key = genelId is String && genelId.isNotEmpty ? 'genel_$genelId' : 'fcm_${m.messageId}';
        LocalNotificationService.show(n.title ?? l10n.appTitle, n.body ?? '', key: key);
      }
      onForegroundMessage?.call(m);
    });
    // Genel bildirim (Rıhven merkezinden herkese): giriş türünden bağımsız, girişsiz kullanıcı
    // dahil herkes abone. Çıkışta kaldırılmaz (NotificationTopicService.unsubscribeAll dokunmaz).
    try {
      await _messaging.subscribeToTopic(GenelPushService.topic).timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('genel konusuna abone olunamadı: $e');
    }
  }

  /// SOS bildirimine dokunma: push (arka planda / kapalıyken) ve yerel bildirim.
  Future<void> _listenTaps() async {
    void fromMessage(RemoteMessage m) {
      final id = m.data['sos_id'];
      if (m.data['kind'] == 'sos' && id is String) SosOpen.open(id);
    }

    try {
      FirebaseMessaging.onMessageOpenedApp.listen(fromMessage);
      SosOpen.fromPayload(await LocalNotificationService.launchPayload());
      final first = await _messaging.getInitialMessage().timeout(const Duration(seconds: 5));
      if (first != null) fromMessage(first);
    } catch (e) {
      debugPrint('Bildirim dokunma dinleyicisi: $e');
    }
  }

  Future<String?> getFcmToken() async {
    try {
      return await _messaging.getToken();
    } catch (e) {
      debugPrint('FCM token alınamadı: $e');
      return null;
    }
  }

  Future<void> subscribe(String topic) => _messaging.subscribeToTopic(topic);
  Future<void> unsubscribe(String topic) => _messaging.unsubscribeFromTopic(topic);
}
