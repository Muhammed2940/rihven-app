import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/backend/backend_config.dart';
import 'data/agency_repository.dart';
import 'data/api_agency_repository.dart';
import 'data/api_currency_repository.dart';
import 'data/api_event_repository.dart';
import 'data/api_hotel_repository.dart';
import 'data/api_notification_repository.dart';
import 'data/api_room_repository.dart';
import 'data/api_trip_repository.dart';
import 'data/currency_repository.dart';
import 'data/event_repository.dart';
import 'data/firebase_agency_repository.dart';
import 'data/firebase_currency_repository.dart';
import 'data/firebase_event_repository.dart';
import 'data/firebase_hotel_repository.dart';
import 'data/firebase_notification_repository.dart';
import 'data/firebase_room_repository.dart';
import 'data/firebase_trip_repository.dart';
import 'data/hotel_repository.dart';
import 'data/notification_repository.dart';
import 'data/room_repository.dart';
import 'data/trip_repository.dart';

/// Acente verisinin (acente, sefer, otel, oda, etkinlik, döviz, duyuru) arka uç seçimi.
/// P1/P2'de API uygulamaları yazıldıkça ilgili satıra `api: ApiXRepository.new` eklenir.
void configureAdminRepositories() {
  AgencyRepository.instance = BackendConfig.pick<AgencyRepository>(
    BackendFeature.agencies,
    firebase: FirebaseAgencyRepository.new,
    api: ApiAgencyRepository.new,
  );
  TripRepository.instance = BackendConfig.pick<TripRepository>(
    BackendFeature.trips,
    firebase: FirebaseTripRepository.new,
    api: ApiTripRepository.new,
  );
  HotelRepository.instance = BackendConfig.pick<HotelRepository>(
    BackendFeature.hotels,
    firebase: FirebaseHotelRepository.new,
    api: ApiHotelRepository.new,
  );
  RoomRepository.instance = BackendConfig.pick<RoomRepository>(
    BackendFeature.rooms,
    firebase: FirebaseRoomRepository.new,
    api: ApiRoomRepository.new,
  );
  EventRepository.instance = BackendConfig.pick<EventRepository>(
    BackendFeature.events,
    firebase: FirebaseEventRepository.new,
    api: ApiEventRepository.new,
  );
  CurrencyRepository.instance = BackendConfig.pick<CurrencyRepository>(
    BackendFeature.currencies,
    firebase: FirebaseCurrencyRepository.new,
    api: ApiCurrencyRepository.new,
  );
  NotificationRepository.instance = BackendConfig.pick<NotificationRepository>(
    BackendFeature.notifications,
    firebase: FirebaseNotificationRepository.new,
    api: ApiNotificationRepository.new,
  );
}

List<SingleChildWidget> adminRepositoryProviders() => [
  Provider<AgencyRepository>.value(value: AgencyRepository.instance),
  Provider<TripRepository>.value(value: TripRepository.instance),
  Provider<HotelRepository>.value(value: HotelRepository.instance),
  Provider<RoomRepository>.value(value: RoomRepository.instance),
  Provider<EventRepository>.value(value: EventRepository.instance),
  Provider<CurrencyRepository>.value(value: CurrencyRepository.instance),
  Provider<NotificationRepository>.value(value: NotificationRepository.instance),
];
