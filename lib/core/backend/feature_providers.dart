import 'package:provider/single_child_widget.dart';

import '../../features/admin/admin_providers.dart';
import '../../features/auth/auth_providers.dart';
import '../../features/esnaf/esnaf_providers.dart';
import '../../features/home/home_providers.dart';

/// Tüm özelliklerin repository seçimi ve provider kaydı tek yerde (`docs/POSTGRES_GECIS.md` §8).
///
/// `main.dart` yalnız [configureBackends] ve [featureProviders]'ı çağırır. Yeni bir özellik
/// arayüze alınınca kendi `features/<x>/<x>_providers.dart` dosyası yazılır ve buraya bir satır
/// eklenir; `main.dart`'a dokunulmaz.
///
/// Repository'ler hem `XRepository.instance` (bağlamsız kod: provider'lar, servisler) hem de
/// `context.read<XRepository>()` ile erişilebilir; ikisi aynı nesnedir.
void configureBackends() {
  configureAuthRepositories();
  configureAdminRepositories();
  configureHomeRepositories();
  configureEsnafRepositories();
}

/// [configureBackends]'ten SONRA çağrılmalı.
List<SingleChildWidget> featureProviders() => [
  ...authRepositoryProviders(),
  ...adminRepositoryProviders(),
  ...homeRepositoryProviders(),
  ...esnafRepositoryProviders(),
];
