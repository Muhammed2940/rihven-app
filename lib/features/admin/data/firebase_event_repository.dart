import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/event_model.dart';
import 'event_repository.dart';

class FirebaseEventRepository extends EventRepository {
  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('events');

  @override
  Future<List<EventModel>> getEventsByAgency(String agencyId, {DateTime? from, DateTime? to}) async {
    Query<Map<String, dynamic>> q = _col.where('agency_id', isEqualTo: agencyId);
    if (from != null) q = q.where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(EventRepository.dayStart(from)));
    if (to != null) {
      q = q.where('date', isLessThan: Timestamp.fromDate(EventRepository.dayStart(to).add(const Duration(days: 1))));
    }
    final snap = await q.orderBy('date').get();
    final list = snap.docs.map(EventModel.fromFirestore).toList();
    list.sort(EventRepository.compareEvents);
    return list;
  }

  /// `agency_id` + `trip_id` eşitliği; tarih süzmesi ve sıralama istemcide, bileşik indeks gerekmez.
  @override
  Future<List<EventModel>> getEventsByTrips(String agencyId, Iterable<String> tripIds, {DateTime? day}) async {
    final out = <EventModel>[];
    for (final t in tripIds.toSet()) {
      final snap = await _col.where('agency_id', isEqualTo: agencyId).where('trip_id', isEqualTo: t).get();
      out.addAll(snap.docs.map(EventModel.fromFirestore));
    }
    final list = day == null
        ? out
        : out
              .where((e) => e.date != null && EventRepository.dayStart(e.date!) == EventRepository.dayStart(day))
              .toList();
    list.sort(EventRepository.compareEvents);
    return list;
  }

  @override
  Future<String> createEvent(EventModel event) async {
    final ref = _col.doc();
    await ref.set(event.toFirestore(isNew: true));
    return ref.id;
  }

  @override
  Future<void> updateEvent(EventModel event) => _col.doc(event.id).update(event.toFirestore());

  @override
  Future<void> deleteEvent(String id) => _col.doc(id).delete();
}
