import 'package:provider/single_child_widget.dart';

import '../../core/backend/backend_config.dart';
import '../shops/data/api_shop_repository.dart';
import '../shops/data/firebase_shop_repository.dart';
import '../shops/data/shop_repository.dart';
import 'data/api_esnaf_repository.dart';
import 'data/esnaf_repository.dart';
import 'data/firebase_esnaf_repository.dart';

/// P3 (esnaf, dükkan, cüzdan) depo seçimi. `configureBackends()` açılışta bir kez çağırır.
/// Ekranlar [ShopRepository.instance] / [EsnafRepository.instance] tekillerini `ShopService` ve
/// `EsnafService` üzerinden kullanır; Provider ağacına ayrıca bir şey eklenmez.
void configureEsnafRepositories() {
  ShopRepository.instance = BackendConfig.pick<ShopRepository>(
    BackendFeature.shops,
    firebase: FirebaseShopRepository.new,
    api: ApiShopRepository.new,
  );
  EsnafRepository.instance = BackendConfig.pick<EsnafRepository>(
    BackendFeature.esnaf,
    firebase: FirebaseEsnafRepository.new,
    api: ApiEsnafRepository.new,
  );
}

/// Provider ağacına eklenecek bir şey yok (tekiller yeter); kayıt deseni için boş liste.
List<SingleChildWidget> esnafRepositoryProviders() => const [];
