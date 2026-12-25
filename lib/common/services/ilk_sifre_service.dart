import '../../core/backend/api_client.dart';
import '../../core/utils/firestore_utils.dart';

/// Dağıtılmayı bekleyen ilk PIN/şifre (yalnız kendi sunucumuzda: `GET|DELETE /v1/ilk-sifreler`).
/// Sunucu şifreyi saklarken şifreler; acente admini yalnız kendi misafir/rehberlerininkini görür.
class IlkSifre {
  const IlkSifre({
    required this.uid,
    required this.userName,
    required this.userType,
    required this.loginId,
    required this.secret,
    this.expiresAt,
  });

  final String uid;
  final String userName;
  final String userType;
  final String loginId;
  final String secret;
  final DateTime? expiresAt;

  factory IlkSifre.fromMap(Map<String, dynamic> m) => IlkSifre(
        uid: toStr(m['user_id']),
        userName: toStr(m['user_name']),
        userType: toStr(m['user_type']),
        loginId: toStr(m['login_id']),
        secret: toStr(m['sifre']),
        expiresAt: toDateTime(m['expires_at']),
      );
}

class IlkSifreService {
  IlkSifreService({ApiClient? client}) : _client = client;
  static final instance = IlkSifreService();

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  Future<List<IlkSifre>> liste() async => [for (final m in await _api.getList('/ilk-sifreler')) IlkSifre.fromMap(m)];

  Future<void> kaldir(String uid) => _api.delete('/ilk-sifreler/${Uri.encodeComponent(uid)}');
}
