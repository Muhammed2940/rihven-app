import '../../../core/backend/api_client.dart';
import '../models/trip_model.dart';
import 'api_data_utils.dart';
import 'trip_repository.dart';

/// [TripRepository]'nin PHP API uygulaması (`/v1/trips`, `/v1/trip-managers`, API_SOZLESME §7.4).
/// Silmede kişi atamaları ve yönetici kayıtları sunucuda aynı işlemde temizlenir.
class ApiTripRepository implements TripRepository {
  ApiTripRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static const _dates = ['start_date', 'end_date', 'created_at', 'updated_at'];
  static TripModel _model(Map<String, dynamic> m) => TripModel.fromJson(ApiData.localDates(m, _dates));

  Map<String, dynamic> _body(TripModel t, {bool withAgency = false}) => ApiData.body({
    if (withAgency && (t.agencyId ?? '').isNotEmpty) 'agency_id': t.agencyId,
    'name': t.name,
    'location': t.location,
    'start_date': t.startDate,
    'end_date': t.endDate,
    'note': t.note,
  });

  @override
  Future<List<TripModel>> getTrips() async => (await _api.getList('/trips')).map(_model).toList();

  @override
  Future<List<TripModel>> getTripsByAgency(String agencyId) async =>
      (await _api.getList('/trips', query: {'agency_id': agencyId})).map(_model).toList();

  @override
  Future<TripModel?> getTripById(String id) =>
      ApiData.orNull(() async => _model(ApiData.obj(await _api.get('/trips/${ApiData.seg(id)}'), 'trip')));

  @override
  Future<String> createTrip(TripModel trip) async =>
      ApiData.obj(await _api.post('/trips', body: _body(trip, withAgency: true)), 'trip')['id'].toString();

  @override
  Future<void> updateTrip(TripModel trip) => _api.patch('/trips/${ApiData.seg(trip.id)}', body: _body(trip));

  @override
  Future<void> deleteTrip(String tripId, {String? agencyId}) => _api.delete('/trips/${ApiData.seg(tripId)}');

  // ---------------------------------------------------------------- sefer yöneticileri
  @override
  Future<List<String>> getTripManagerIds(String tripId, {String? agencyId}) async => [
    for (final m in await _api.getList('/trip-managers', query: {'trip_id': tripId, 'agency_id': agencyId}))
      m['user_id'].toString(),
  ];

  @override
  Future<Map<String, List<String>>> getAllTripManagers({String? agencyId}) async {
    final out = <String, List<String>>{};
    for (final m in await _api.getList('/trip-managers', query: {'agency_id': agencyId})) {
      out.putIfAbsent(m['trip_id'].toString(), () => []).add(m['user_id'].toString());
    }
    return out;
  }

  @override
  Future<void> assignTripManager(String tripId, String userId, {required String agencyId}) =>
      _api.post('/trip-managers', body: {'trip_id': tripId, 'user_id': userId, 'agency_id': agencyId});

  @override
  Future<void> removeTripManager(String tripId, String userId, {required String agencyId}) =>
      _api.delete('/trip-managers/${ApiData.seg(tripId)}/${ApiData.seg(userId)}');
}
