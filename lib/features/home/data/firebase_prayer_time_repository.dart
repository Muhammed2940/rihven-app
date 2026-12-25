import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/ezan_hesap.dart';
import 'prayer_time_repository.dart';

/// Düzeltmeler `mekke_prayer_times/{yyyy-MM-dd}` ve `medine_prayer_times/{yyyy-MM-dd}` belgelerinde.
class FirebasePrayerTimeRepository extends PrayerTimeRepository {
  @override
  Future<Map<String, dynamic>?> manualOverride(EzanSehri sehir, DateTime day) async {
    final col = sehir == EzanSehri.mekke ? 'mekke_prayer_times' : 'medine_prayer_times';
    final doc = await FirebaseFirestore.instance.collection(col).doc(PrayerTimeRepository.formatDateToYMD(day)).get();
    return doc.data();
  }
}
