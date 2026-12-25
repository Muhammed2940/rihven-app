import '../models/event_model.dart';
import 'firebase_event_repository.dart';

/// Etkinlik takvimi (`events`).
abstract class EventRepository {
  static EventRepository instance = FirebaseEventRepository();

  /// Acentenin etkinlikleri; [from]/[to] gün olarak dahil. Tarih ve saate göre sıralı.
  Future<List<EventModel>> getEventsByAgency(String agencyId, {DateTime? from, DateTime? to});

  /// Rehber: yalnız verilen seferlerin etkinlikleri. [day] null ise hepsi.
  Future<List<EventModel>> getEventsByTrips(String agencyId, Iterable<String> tripIds, {DateTime? day});

  Future<List<EventModel>> getEventsByDate(String agencyId, DateTime day) =>
      getEventsByAgency(agencyId, from: day, to: day);

  Future<String> createEvent(EventModel event);

  Future<void> updateEvent(EventModel event);

  Future<void> deleteEvent(String id);

  static DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

  static int compareEvents(EventModel a, EventModel b) {
    final c = (a.date ?? DateTime(0)).compareTo(b.date ?? DateTime(0));
    return c != 0 ? c : a.time.compareTo(b.time);
  }
}
