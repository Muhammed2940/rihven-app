import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/backend/backend_config.dart';
import '../admin/data/api_user_repository.dart';
import 'data/api_session_repository.dart';
import 'data/firebase_user_repository.dart';
import 'data/session_repository.dart';
import 'data/user_repository.dart';

/// Kimlik/oturum özelliğinin arka uç seçimi. API uygulaması yazılınca `api:` verilir
/// (ör. `api: ApiUserRepository.new`); `main.dart` değişmez.
void configureAuthRepositories() {
  UserRepository.instance = BackendConfig.pick<UserRepository>(
    BackendFeature.users,
    firebase: FirebaseUserRepository.new,
    api: ApiUserRepository.new,
  );
  SessionRepository.instance = BackendConfig.pick<SessionRepository>(
    BackendFeature.session,
    firebase: PerEntitySessionRepository.new,
    api: ApiSessionRepository.new,
  );
}

List<SingleChildWidget> authRepositoryProviders() => [
  Provider<UserRepository>.value(value: UserRepository.instance),
  Provider<SessionRepository>.value(value: SessionRepository.instance),
];
