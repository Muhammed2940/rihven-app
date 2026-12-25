import '../../../core/backend/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../models/event_model.dart';
import 'event_repository.dart';

/// `GET/POST /v1/events`, `PATCH/DELETE /v1/events/{id}` (API_SOZLESME §P2.3).
/// Yetki sunucuda: rehber yalnız atandığı seferleri ve acente genelini görür.
class ApiEventRepository extends EventRepository {
  ApiEventRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  /// API öğesi -> model (tarihler cihaz saatine çevrilir; Firestore `Timestamp.toDate()` gibi).
  static EventModel fromApi(Map<String, dynamic> j) => EventModel.fromMap(jsonStr(j['id']), {
    ...j,
    'date': jsonDate(j['date']),
    'created_at': jsonDate(j['created_at']),
    'updated_at': jsonDate(j['updated_at']),
  });

  /// [from]/[to] gün olarak dahil: cihazın yerel gün sınırları UTC'ye çevrilip gönderilir.
  static Map<String, Object?> range(DateTime? from, DateTime? to) => {
    if (from != null) 'from': jsonDateOut(EventRepository.dayStart(from)),
    if (to != null) 'to': jsonDateOut(EventRepository.dayStart(to).add(const Duration(days: 1))),
  };

  Future<List<EventModel>> _list(Map<String, Object?> query) async {
    final list = (await _api.getList('/events', query: query)).map(fromApi).toList();
    list.sort(EventRepository.compareEvents);
    return list;
  }

  @override
  Future<List<EventModel>> getEventsByAgency(String agencyId, {DateTime? from, DateTime? to}) =>
      _list({'agency_id': agencyId, ...range(from, to)});

  @override
  Future<List<EventModel>> getEventsByTrips(String agencyId, Iterable<String> tripIds, {DateTime? day}) async {
    final ids = tripIds.where((t) => t.isNotEmpty).toSet();
    if (ids.isEmpty) return [];
    return _list({'agency_id': agencyId, 'trip_id': ids.join(','), ...range(day, day)});
  }

  static Map<String, Object?> body(EventModel e) => {
    'trip_id': (e.tripId ?? '').isEmpty ? null : e.tripId,
    'title': e.title,
    'description': e.description,
    'date': jsonDateOut(e.date),
    'time': e.time.isEmpty ? null : e.time,
    'duration': e.duration,
  };

  @override
  Future<String> createEvent(EventModel event) async {
    final j = ApiClient.asMap(await _api.post('/events', body: {'agency_id': event.agencyId, ...body(event)}));
    return jsonStr(j['id']);
  }

  @override
  Future<void> updateEvent(EventModel event) async {
    await _api.patch('/events/${Uri.encodeComponent(event.id)}', body: body(event));
  }

  @override
  Future<void> deleteEvent(String id) async {
    await _api.delete('/events/${Uri.encodeComponent(id)}');
  }
}
