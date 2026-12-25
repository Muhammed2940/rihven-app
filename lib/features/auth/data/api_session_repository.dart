import '../../../core/backend/api_client.dart';
import '../../../core/services/session_loader.dart' show SessionData;
import '../../../core/utils/ezan_hesap.dart';
import '../../admin/models/currency_model.dart';
import '../../admin/models/hotel_model.dart';
import '../../admin/models/notification_model.dart';
import '../../admin/models/room_model.dart';
import '../../admin/models/trip_model.dart';
import '../../home/data/prayer_time_repository.dart';
import '../../home/models/prayer_time_model.dart';
import '../models/user_model.dart';
import 'api_auth_service.dart';
import 'session_repository.dart';

/// Oturum verisi tek çağrıda: `GET /v1/me/bootstrap` (API_SOZLESME §3.3). Sonuç Firebase
/// modundakiyle aynı [SessionData]'dır; `LocalCacheService` aynı anahtarlarla önbelleğe yazar.
class ApiSessionRepository implements SessionRepository {
  ApiSessionRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  @override
  Future<SessionData> load(UserModel user) async {
    // Firebase modundaki gibi: adminler, rehber ve esnaf yalnız kullanıcıyla açılır.
    if (user.isAdmin || user.isRehber || user.isMerchant) {
      return SessionData(user: user, lastUpdate: DateTime.now());
    }
    final j = await _api.getMap('/me/bootstrap');
    return fromBootstrap(j, fallbackUser: user);
  }

  /// Bootstrap yanıtını eşler (test edilebilsin diye ayrı).
  static SessionData fromBootstrap(Map<String, dynamic> j, {UserModel? fallbackUser}) {
    final me = j['me'] is Map ? ApiMe.fromJson(Map<String, dynamic>.from(j['me'] as Map)) : null;
    final user = me?.user ?? fallbackUser;
    if (user == null) throw const ApiException('bad_response');

    Map<String, dynamic>? sub(Object? city, String key) {
      if (city is! Map) return null;
      final v = city[key];
      return v is Map ? Map<String, dynamic>.from(v) : null;
    }

    T? model<T>(Map<String, dynamic>? m, T Function(Map<String, dynamic>) f) => m == null ? null : f(m);

    final mekke = j['mekke'], medine = j['medine'];
    final prayers = j['prayer_times'] is Map ? j['prayer_times'] as Map : const {};
    final currencies = ApiClient.asList(j['currencies'] ?? const []);
    final notifications = ApiClient.asList(j['notifications'] ?? const []);
    final agencyId = user.agencyId;

    return SessionData(
      user: user,
      mekkeTrip: model(sub(mekke, 'trip'), TripModel.fromJson),
      medineTrip: model(sub(medine, 'trip'), TripModel.fromJson),
      mekkeHotel: model(sub(mekke, 'hotel'), HotelModel.fromJson),
      medineHotel: model(sub(medine, 'hotel'), HotelModel.fromJson),
      mekkeOda: model(sub(mekke, 'room'), RoomModel.fromJson),
      medineOda: model(sub(medine, 'room'), RoomModel.fromJson),
      mekkePrayer: _prayer(EzanSehri.mekke, prayers['mekke']),
      medinePrayer: _prayer(EzanSehri.medine, prayers['medine']),
      // Yanıtta agency_id olmayabilir; modeller acente kapsamını önbellekte de taşısın.
      currencies: [
        for (final c in currencies) CurrencyModel.fromJson({'agency_id': agencyId, ...c}),
      ],
      notifications: [
        for (final n in notifications) NotificationModel.fromJson({'agency_id': agencyId, ...n}),
      ],
      lastUpdate: DateTime.now(),
    );
  }

  /// Vakitler cihazda hesaplanır; sunucudaki kayıt yalnız elle düzeltmedir (§3.3). Sunucu
  /// alanları: `day` = tarih (yyyy-MM-dd), `gun` = gün adı.
  static PrayerTimeModel _prayer(EzanSehri sehir, Object? override) {
    final hesap = PrayerTimeModel.hesapla(sehir, EzanHesap.suudiBugun());
    if (override is! Map) return hesap;
    final o = Map<String, dynamic>.from(override);
    final m = PrayerTimeModel.fromJson({...o, 'date': o['day'], 'day': o['gun'] ?? ''});
    return PrayerTimeRepository.applyOverride(hesap, m);
  }
}
