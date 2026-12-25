import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_utils.dart';

/// Firestore `sos_alerts/{id}` belgesi. Kurallar: firestore.rules → match /sos_alerts.
///
/// Alanlar: uid, agency_id, user_name, user_tel, trip_id, trip_name, hotel_name,
/// status (active | resolved), latitude, longitude, accuracy, location_at,
/// created_at, updated_at, acked_by, acked_by_name, acked_at,
/// resolved_by, resolved_by_name, resolved_at, resolution (found | cancelled | resolved).
class SosAlert {
  static const collection = 'sos_alerts';
  static const statusActive = 'active';
  static const statusResolved = 'resolved';

  final String id;
  final String uid;
  final String agencyId;
  final String userName;
  final String userTel;
  final String tripId;
  final String tripName;
  final String hotelName;
  final String status;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final DateTime? locationAt;
  final DateTime? createdAt;
  final String? ackedBy;
  final String? ackedByName;
  final DateTime? ackedAt;
  final String? resolvedBy;
  final String? resolvedByName;
  final String? resolution;
  final String sosType;
  final int? battery;

  /// İnternetsiz ağdan (Bluetooth/yerel ağ) gelip bir rehber tarafından taşındıysa.
  final String? relayedByName;

  /// Belge henüz sunucuya ulaşmadı (çevrimdışı kuyrukta).
  final bool pending;

  const SosAlert({
    required this.id,
    required this.uid,
    required this.agencyId,
    required this.userName,
    required this.userTel,
    required this.tripId,
    required this.tripName,
    required this.hotelName,
    required this.status,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.locationAt,
    this.createdAt,
    this.ackedBy,
    this.ackedAt,
    this.ackedByName,
    this.resolvedBy,
    this.resolvedByName,
    this.resolution,
    this.sosType = 'lost',
    this.battery,
    this.relayedByName,
    this.pending = false,
  });

  bool get isActive => status == statusActive;
  bool get hasLocation => latitude != null && longitude != null;
  bool get isAcked => (ackedBy ?? '').isNotEmpty;

  String? get mapsUrl => hasLocation ? sosMapsUrl(latitude!, longitude!) : null;

  factory SosAlert.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      SosAlert.fromMap(doc.id, doc.data() ?? const {}, pending: doc.metadata.hasPendingWrites);

  /// Firestore belgesi ya da API DTO'su (`/v1/sos`, aynı alan adları; tarihler ISO metni).
  factory SosAlert.fromMap(String id, Map<String, dynamic> d, {bool pending = false}) {
    double? num_(Object? v) => v is num ? v.toDouble() : null;
    String? str(Object? v) => v?.toString();
    return SosAlert(
      id: id,
      uid: toStr(d['uid']),
      agencyId: toStr(d['agency_id']),
      userName: toStr(d['user_name']),
      userTel: toStr(d['user_tel']),
      tripId: toStr(d['trip_id']),
      tripName: toStr(d['trip_name']),
      hotelName: toStr(d['hotel_name']),
      status: toStr(d['status'], statusActive),
      latitude: num_(d['latitude']),
      longitude: num_(d['longitude']),
      accuracy: num_(d['accuracy']),
      locationAt: toDateTime(d['location_at']),
      createdAt: toDateTime(d['created_at']),
      ackedBy: str(d['acked_by']),
      ackedAt: toDateTime(d['acked_at']),
      ackedByName: str(d['acked_by_name']),
      resolvedBy: str(d['resolved_by']),
      resolvedByName: str(d['resolved_by_name']),
      resolution: str(d['resolution']),
      sosType: toStr(d['sos_type'], 'lost'),
      battery: d['battery'] is num ? (d['battery'] as num).toInt() : null,
      relayedByName: str(d['relayed_by_name']),
      pending: pending,
    );
  }
}

/// Google Maps konum bağlantısı (SMS ve bildirimlerde).
String sosMapsUrl(double lat, double lng) =>
    'https://maps.google.com/?q=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
