import 'package:geolocator/geolocator.dart';

import '../../../core/backend/backend_config.dart';
import '../mesh/sos_mesh.dart';
import '../models/sos_alert.dart';
import 'api_sos_backend.dart';
import 'firestore_sos_backend.dart';

/// Tek bir SOS uyarısının anlık durumu. [alert] null ise belge yok; [serverConfirmed] bunun
/// sunucudan kesinleştiğini söyler (Firestore çevrimdışı kuyruğunda yeni belge yerelde henüz görünmeyebilir).
class SosAlertState {
  const SosAlertState(this.alert, {required this.serverConfirmed});
  final SosAlert? alert;
  final bool serverConfirmed;
}

/// SOS uyarıları (P5). Firestore `sos_alerts` ya da PHP API `/v1/sos`; seçim `BackendConfig`
/// (`BACKEND_API_FEATURES=sos`). Ekranlar [SosRepository] cephesini kullanır.
abstract class SosBackend {
  static SosBackend instance = BackendConfig.pick<SosBackend>(
    BackendFeature.sos,
    firebase: FirestoreSosBackend.new,
    api: ApiSosBackend.new,
  );

  /// Kimlik hemen döner; [committed] sunucu onayını bekler (zaman aşımı çağıranda) ve sunucudaki
  /// gerçek kimliği verir. Kişinin zaten aktif uyarısı varsa API onu döndürür: kimlik [id]'den farklı olabilir.
  ({String id, Future<String> committed}) create({
    required String uid,
    required String agencyId,
    required String userName,
    required String userTel,
    required String tripId,
    required String tripName,
    required String hotelName,
    Position? position,
    String? meshId,
    String? sosType,
    int? battery,
  });

  Future<void> updateLocation(String id, Position? p, {String? sosType, int? battery});

  /// Aracı personel: internetsiz hacının imzası doğrulanmış SOS'unu sunucuya taşır.
  Future<bool> relayFromMesh(
    MeshSosAlert a, {
    required bool cancelled,
    required String agencyId,
    required String staffUid,
    required String staffName,
  });

  Future<void> closeBySelf(String id, {required String uid, required String name, required String resolution});

  Future<void> acknowledge(String id, {required String uid, required String name});

  Future<void> resolveByStaff(String id, {required String uid, required String name});

  /// Misafirin kendi aktif uyarıları (yeniden eskiye).
  Future<List<SosAlert>> myActiveOnce(String uid);

  /// Acentenin aktif uyarıları; [agencyId] null ise (genel admin) hepsi.
  Stream<List<SosAlert>> watchActiveFor(String? agencyId);

  /// Rehber: seferlerinin ve kişi bazlı hacılarının aktif uyarıları.
  Stream<List<SosAlert>> activeForGuide({
    required String agencyId,
    required Iterable<String> tripIds,
    Iterable<String> guestUids = const [],
  });

  Stream<SosAlertState> watchAlert(String id);
}
