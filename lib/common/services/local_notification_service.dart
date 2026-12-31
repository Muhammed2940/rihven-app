import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/providers/locale_provider.dart';

/// Yerel (cihaz içi) bildirimler. Hem ana isolate'te hem arka plan servisi
/// isolate'inde ayrı ayrı [init] edilmelidir.
class LocalNotificationService {
  LocalNotificationService._();

  /// Duyurular ve FCM mesajları. AndroidManifest'te FCM varsayılan kanalı da bu.
  static const String channelId = 'high_importance_channel';
  static String get channelName => l10n.coreChannelAnnouncements;

  /// Arka plan konum servisinin kalıcı bildirimi.
  static const String locationChannelId = 'location_service_channel';
  static String get locationChannelName => l10n.coreChannelLocation;

  /// SOS – Kayboldum: rehber/yönetici telefonunda en yüksek öncelikli, sesli ve titreşimli
  /// uyarı (lib/features/sos). Kanal ayarı bir kez oluşunca Android'de değiştirilemez.
  static const String sosChannelId = 'sos_alert_channel';
  static const String sosChannelName = 'Acil SOS uyarıları';
  static const String _sosChannelDesc = 'Misafir "Kayboldum" butonuna bastığında yüksek sesli uyarı';
  static final Int64List _sosVibration = Int64List.fromList([0, 800, 400, 800, 400, 800]);

  static final FlutterLocalNotificationsPlugin plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Bildirime dokununca yükü ([showSos] `payload`) alır. FirebaseApi.initNotifications atar.
  static void Function(String payload)? onTap;

  static void _onResponse(NotificationResponse r) {
    final p = r.payload;
    if (p != null && p.isNotEmpty) onTap?.call(p);
  }

  /// Uygulama yerel bildirime dokunularak (kapalıyken) açıldıysa o bildirimin yükü.
  static Future<String?> launchPayload() async {
    try {
      final d = await plugin.getNotificationAppLaunchDetails();
      return d?.didNotificationLaunchApp == true ? d?.notificationResponse?.payload : null;
    } catch (e) {
      debugPrint('LocalNotificationService.launchPayload: $e');
      return null;
    }
  }

  static Future<void> init() async {
    if (_initialized) return;
    try {
      await plugin.initialize(
        onDidReceiveNotificationResponse: _onResponse,
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(AndroidNotificationChannel(
        channelId,
        channelName,
        description: l10n.coreChannelAnnouncementsDesc,
        importance: Importance.high,
      ));
      await android?.createNotificationChannel(AndroidNotificationChannel(
        locationChannelId,
        locationChannelName,
        description: l10n.coreChannelLocationDesc,
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
      ));
      await android?.createNotificationChannel(AndroidNotificationChannel(
        sosChannelId,
        sosChannelName,
        description: _sosChannelDesc,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        vibrationPattern: _sosVibration,
        enableLights: true,
        ledColor: const Color(0xFFC0392B),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ));
      _initialized = true;
    } catch (e) {
      debugPrint('LocalNotificationService.init: $e');
    }
  }

  /// Android 13+ bildirim izni (sistem penceresi).
  static Future<bool> requestPermission() async {
    try {
      final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? true;
    } catch (e) {
      debugPrint('LocalNotificationService.requestPermission: $e');
      return false;
    }
  }

  /// Bildirim gösterir. Aynı [key] ile gösterilen bildirim bir öncekinin yerine geçer
  /// (iki isolate aynı duyuruyu gösterse bile ekranda tek bildirim kalır).
  static Future<void> show(String title, String body, {String? key}) async {
    await init();
    // Acente duyurusu (`notif_<id>`): push'un Android etiketiyle (`duyuru_<id>`, kimlik 0) aynı,
    // arka planda gelen push ile yerel bildirim üst üste gelmez.
    final tag = defaultTargetPlatform == TargetPlatform.android && (key?.startsWith('notif_') ?? false)
        ? 'duyuru_${key!.substring('notif_'.length)}'
        : null;
    final id = tag != null ? 0 : (key ?? '$title|$body|${DateTime.now().millisecondsSinceEpoch}').hashCode & 0x7fffffff;
    try {
      await plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(body),
            tag: tag,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      debugPrint('LocalNotificationService.show: $e');
    }
  }

  /// SOS uyarısı (alarm kategorisi, en yüksek öncelik, kilit ekranında görünür).
  /// Aynı [key] ile tekrar çağrılırsa bildirim güncellenir, ikinci kez ötmez.
  static Future<void> showSos(String title, String body, {required String key, String? payload}) async {
    await init();
    try {
      await plugin.show(
        id: _sosId(key),
        payload: payload,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            sosChannelId,
            sosChannelName,
            channelDescription: _sosChannelDesc,
            tag: key,
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            visibility: NotificationVisibility.public,
            playSound: true,
            enableVibration: true,
            vibrationPattern: _sosVibration,
            audioAttributesUsage: AudioAttributesUsage.alarm,
            color: const Color(0xFF6E1823),
            onlyAlertOnce: true,
            ticker: title,
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
      );
    } catch (e) {
      debugPrint('LocalNotificationService.showSos: $e');
    }
  }

  /// Android'de FCM'in gösterdiği bildirim (etiket = [key], kimlik 0) ile aynı olsun ki
  /// push ve yerel SOS bildirimi üst üste binmesin. iOS'ta etiket yok, anahtardan türetilir.
  static int _sosId(String key) =>
      defaultTargetPlatform == TargetPlatform.android ? 0 : key.hashCode & 0x7fffffff;

  static Future<void> cancelSos(String key) async {
    try {
      await plugin.cancel(id: _sosId(key), tag: key);
    } catch (e) {
      debugPrint('LocalNotificationService.cancelSos: $e');
    }
  }

  /// [show] ile aynı [key] verilen bildirimi kaldırır.
  static Future<void> cancelKey(String key) async {
    try {
      await plugin.cancel(id: key.hashCode & 0x7fffffff);
    } catch (e) {
      debugPrint('LocalNotificationService.cancelKey: $e');
    }
  }
}
