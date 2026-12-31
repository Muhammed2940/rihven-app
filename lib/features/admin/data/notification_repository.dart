import '../../auth/models/user_model.dart';
import '../models/notification_model.dart';
import 'firebase_notification_repository.dart';

/// Duyurular (`notifications`). API'de `POST /notifications` kaydı, push kuyruğunu ve `rt_events`
/// olayını tek işlemde yazar.
/// Duyuruları misafir kurallarıyla okuyacak kişinin uid'i; personel (genel yönetici, acente admini,
/// rehber) için null: acentenin tüm duyuruları tek sorguyla okunur.
String? duyuruMisafirUid(UserModel u) => u.isGlobalAdmin || u.isAgencyAdmin || u.isRehber ? null : u.id;

abstract class NotificationRepository {
  static NotificationRepository instance = FirebaseNotificationRepository();

  /// En yeni üstte.
  /// [misafirUid]: personel olmayan okur ([duyuruMisafirUid]); yalnız genel ve kendine yazılmış
  /// duyurular istenir (kurallar başkasının kişisel duyurusunu okutmaz).
  Future<List<NotificationModel>> getNotificationsByAgency(String agencyId, {int limit = 3, String? misafirUid});

  /// Rehber: yalnız verilen seferlere giden duyurular (en yeni üstte).
  Future<List<NotificationModel>> getNotificationsByTrips(String agencyId, Iterable<String> tripIds, {int limit = 50});

  /// Yalnız süper admin (acente filtresi yok).
  Future<List<NotificationModel>> getLastNotifications({int limit = 3});

  /// Duyuruyu kaydeder. [userTokens] boşsa acentenin genel duyurusu olarak tek kayıt atılır.
  /// [tripId] verilirse yalnız o seferdeki misafirlerin telefonunda bildirim olur.
  Future<void> createNotifications({
    required String title,
    required String message,
    required String agencyId,
    List<String> userTokens = const [],
    String? tripId,
  });
}
