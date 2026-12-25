import '../../../core/backend/api_client.dart';
import '../../../core/utils/ezan_hesap.dart';
import 'prayer_time_repository.dart';

/// Elle düzeltme: `GET /v1/public/prayer-times?city=&day=` (API_SOZLESME §P2.5, girişsiz okunur).
/// Sunucu alanları: `day` = tarih, `gun` = gün adı; Firestore biçimine çevrilip döner
/// (`date` = tarih, `day` = gün adı, `manual: true`). Boş vakit, hesaplananla dolar.
class ApiPrayerTimeRepository extends PrayerTimeRepository {
  ApiPrayerTimeRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static Map<String, dynamic> toFirestoreShape(Map<String, dynamic> o) => {
    for (final k in const ['imsak', 'gunes', 'ogle', 'ikindi', 'aksam', 'yatsi', 'hicri']) k: o[k] ?? '',
    'date': o['day'] ?? '',
    'day': o['gun'] ?? '',
    'manual': true,
  };

  @override
  Future<Map<String, dynamic>?> manualOverride(EzanSehri sehir, DateTime day) async {
    final items = ApiClient.asList(await _api.getCached(
      '/public/prayer-times',
      query: {'city': sehir.name, 'day': PrayerTimeRepository.formatDateToYMD(day)},
      auth: false,
    ));
    return items.isEmpty ? null : toFirestoreShape(items.first);
  }
}
