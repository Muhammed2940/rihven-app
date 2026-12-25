import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/backend/backend_config.dart';
import '../cami/data/api_cami_bilgi_repository.dart';
import '../cami/data/cami_bilgi_repository.dart';
import '../cami/data/firebase_cami_bilgi_repository.dart';
import '../cuma/data/api_content_repository.dart';
import '../cuma/data/content_repository.dart';
import '../cuma/data/firebase_content_repository.dart';
import '../paketler/data/api_paket_repository.dart';
import '../paketler/data/firebase_paket_repository.dart';
import '../paketler/data/paket_repository.dart';
import 'data/api_prayer_time_repository.dart';
import 'data/firebase_prayer_time_repository.dart';
import 'data/prayer_time_repository.dart';

/// Ana sayfa ve P2 içeriğinin arka uç seçimi: ezan düzeltmeleri, içerik belgeleri (cuma, canli),
/// cami bilgileri, paket fiyatları. (Duyuru/etkinlik/döviz: `admin_providers.dart`.)
void configureHomeRepositories() {
  PrayerTimeRepository.instance = BackendConfig.pick<PrayerTimeRepository>(
    BackendFeature.prayerTimes,
    firebase: FirebasePrayerTimeRepository.new,
    api: ApiPrayerTimeRepository.new,
  );
  ContentRepository.instance = BackendConfig.pick<ContentRepository>(
    BackendFeature.content,
    firebase: FirebaseContentRepository.new,
    api: ApiContentRepository.new,
  );
  CamiBilgiRepository.instance = BackendConfig.pick<CamiBilgiRepository>(
    BackendFeature.cami,
    firebase: FirebaseCamiBilgiRepository.new,
    api: ApiCamiBilgiRepository.new,
  );
  PaketRepository.instance = BackendConfig.pick<PaketRepository>(
    BackendFeature.paketler,
    firebase: FirebasePaketRepository.new,
    api: ApiPaketRepository.new,
  );
}

List<SingleChildWidget> homeRepositoryProviders() => [
  Provider<PrayerTimeRepository>.value(value: PrayerTimeRepository.instance),
  Provider<ContentRepository>.value(value: ContentRepository.instance),
  Provider<CamiBilgiRepository>.value(value: CamiBilgiRepository.instance),
  Provider<PaketRepository>.value(value: PaketRepository.instance),
];
