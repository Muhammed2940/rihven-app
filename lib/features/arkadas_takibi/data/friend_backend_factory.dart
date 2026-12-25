import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/backend/backend_config.dart';
import '../../../core/backend/session_store.dart';
import 'api_friend_backend.dart';
import 'firebase_friend_backend.dart';
import 'friend_backend.dart';

/// Arkadaş Takibi sunucu uygulamasının seçimi: Firebase RTDB ya da PHP API
/// (`BACKEND=api` ya da `BACKEND_API_FEATURES=friendE2e`).
class FriendBackends {
  FriendBackends._();

  static bool get _api => BackendConfig.usesApi(BackendFeature.friendE2e);

  /// Oturumdaki kullanıcının sunucu kimliği (yoksa boş).
  static String currentUid() {
    try {
      return _api ? (SessionStore.instance.uid ?? '') : (FirebaseAuth.instance.currentUser?.uid ?? '');
    } catch (_) {
      return '';
    }
  }

  /// [uid] boşsa çevrimiçi işlemler devre dışı.
  static FriendBackend create(String uid) {
    if (uid.isEmpty) return const NoFriendBackend();
    return _api ? ApiFriendBackend() : FirebaseFriendBackend();
  }
}
