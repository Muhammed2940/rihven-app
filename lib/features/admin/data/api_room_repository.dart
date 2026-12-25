import '../../../core/backend/api_client.dart';
import '../models/room_model.dart';
import 'api_data_utils.dart';
import 'room_repository.dart';

/// [RoomRepository]'nin PHP API uygulaması (`/v1/rooms`, API_SOZLESME §7.4). Odanın acentesi otelden gelir.
class ApiRoomRepository implements RoomRepository {
  ApiRoomRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static RoomModel _model(Map<String, dynamic> m) => RoomModel.fromJson(ApiData.localDates(m));

  Map<String, dynamic> _body(RoomModel r) => {
    'hotel_id': r.hotelId,
    'room_number': r.roomNumber,
    'capacity': r.capacity,
    'gender': r.gender,
    'note': r.note,
  };

  @override
  Future<List<RoomModel>> getRooms() async => (await _api.getList('/rooms')).map(_model).toList();

  @override
  Future<List<RoomModel>> getRoomsByAgency(String agencyId) async =>
      (await _api.getList('/rooms', query: {'agency_id': agencyId})).map(_model).toList();

  @override
  Future<List<RoomModel>> getRoomsByHotel(String agencyId, String hotelId) async =>
      (await _api.getList('/rooms', query: {'agency_id': agencyId, 'hotel_id': hotelId})).map(_model).toList();

  @override
  Future<RoomModel?> getRoomById(String id) =>
      ApiData.orNull(() async => _model(ApiData.obj(await _api.get('/rooms/${ApiData.seg(id)}'), 'room')));

  @override
  Future<String> createRoom(RoomModel room) async =>
      ApiData.obj(await _api.post('/rooms', body: _body(room)), 'room')['id'].toString();

  @override
  Future<void> updateRoom(RoomModel room) => _api.patch('/rooms/${ApiData.seg(room.id)}', body: _body(room));

  @override
  Future<void> deleteRoom(String roomId, {String? agencyId}) => _api.delete('/rooms/${ApiData.seg(roomId)}');
}
