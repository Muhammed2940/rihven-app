import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/agency_model.dart';
import 'agency_repository.dart';

class FirebaseAgencyRepository implements AgencyRepository {
  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('agencies');

  @override
  Future<List<AgencyModel>> getAgencies() async {
    final snap = await _col.orderBy('name').get();
    return snap.docs.map(AgencyModel.fromFirestore).toList();
  }

  @override
  Future<AgencyModel?> getAgencyById(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? AgencyModel.fromFirestore(doc) : null;
  }

  @override
  Future<String> createAgency(AgencyModel agency) async {
    final ref = _col.doc();
    await ref.set(agency.toFirestore(isNew: true));
    return ref.id;
  }

  @override
  Future<void> updateAgency(String id, Map<String, dynamic> fields) =>
      _col.doc(id).update({...fields, 'updated_at': FieldValue.serverTimestamp()});

  /// Belge SİLİNMEZ: kişiler, seferler ve oteller orfan kalıp erişime devam ederdi.
  /// Acente pasife alınır; giriş `PlatformSettingsService.isAgencyInactive` ile engellenir.
  @override
  Future<void> deleteAgency(String id) => updateAgency(id, {'is_active': false});
}
