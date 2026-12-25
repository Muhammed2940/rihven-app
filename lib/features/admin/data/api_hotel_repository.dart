import '../../../core/backend/api_client.dart';
import '../models/hotel_model.dart';
import 'api_data_utils.dart';
import 'hotel_repository.dart';

/// [HotelRepository]'nin PHP API uygulaması (`/v1/hotels`, API_SOZLESME §7.4).
class ApiHotelRepository implements HotelRepository {
  ApiHotelRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static HotelModel _model(Map<String, dynamic> m) => HotelModel.fromJson(ApiData.localDates(m));

  Map<String, dynamic> _body(HotelModel h, {bool withAgency = false}) => {
    if (withAgency && (h.agencyId ?? '').isNotEmpty) 'agency_id': h.agencyId,
    'trip_id': (h.tripId ?? '').isEmpty ? null : h.tripId,
    'name': h.name,
    'city': h.city,
    'address': h.address,
    'phone': h.phone,
    'capacity': h.capacity,
    'lat': h.latitude,
    'lng': h.longitude,
  };

  @override
  Future<List<HotelModel>> getHotels() async => (await _api.getList('/hotels')).map(_model).toList();

  @override
  Future<List<HotelModel>> getHotelsByAgency(String agencyId) async =>
      (await _api.getList('/hotels', query: {'agency_id': agencyId})).map(_model).toList();

  @override
  Future<List<HotelModel>> getHotelsByTrip(String agencyId, String tripId) async =>
      (await _api.getList('/hotels', query: {'agency_id': agencyId, 'trip_id': tripId})).map(_model).toList();

  @override
  Future<HotelModel?> getHotelById(String id) =>
      ApiData.orNull(() async => _model(ApiData.obj(await _api.get('/hotels/${ApiData.seg(id)}'), 'hotel')));

  @override
  Future<String> createHotel(HotelModel hotel) async =>
      ApiData.obj(await _api.post('/hotels', body: _body(hotel, withAgency: true)), 'hotel')['id'].toString();

  @override
  Future<void> updateHotel(HotelModel hotel) => _api.patch('/hotels/${ApiData.seg(hotel.id)}', body: _body(hotel));

  @override
  Future<void> deleteHotel(String hotelId, {String? agencyId}) => _api.delete('/hotels/${ApiData.seg(hotelId)}');
}
