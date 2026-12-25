import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/currency_model.dart';
import 'currency_repository.dart';

class FirebaseCurrencyRepository with CurrencyMemoryCache implements CurrencyRepository {
  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('currencies');

  @override
  Future<List<CurrencyModel>> getCurrencies() async {
    final c = cached<List<CurrencyModel>>('currencies');
    if (c != null) return c;
    final snap = await _col.orderBy('name').get();
    final list = snap.docs.map(CurrencyModel.fromFirestore).toList();
    putCache('currencies', list);
    return list;
  }

  @override
  Future<List<CurrencyModel>> getCurrenciesByAgency(String agencyId, {bool forceRefresh = false}) async {
    final key = 'currencies_$agencyId';
    if (!forceRefresh) {
      final c = cached<List<CurrencyModel>>(key);
      if (c != null) return c;
    }
    final snap = await _col.where('agency_id', isEqualTo: agencyId).orderBy('name').get();
    final list = snap.docs.map(CurrencyModel.fromFirestore).toList();
    putCache(key, list);
    return list;
  }

  @override
  Future<String> createCurrency(CurrencyModel c) async {
    final ref = _col.doc();
    await ref.set(c.toFirestore(isNew: true));
    clearCache();
    return ref.id;
  }

  @override
  Future<void> updateCurrency(CurrencyModel c) async {
    await _col.doc(c.id).update(c.toFirestore());
    clearCache();
  }

  @override
  Future<void> deleteCurrency(String id) async {
    await _col.doc(id).delete();
    clearCache();
  }
}
