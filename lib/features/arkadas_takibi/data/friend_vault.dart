import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Arkadaş Takibi'nin gizli durumunu (kimlik anahtarı, gönderen anahtarları,
/// arkadaşların anahtarları ve son konumları, davetler) tek parça JSON olarak saklar.
abstract class FriendVaultStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> wipe();
}

/// Android: Keystore ile şifrelenmiş depolama; iOS: Anahtar Zinciri (yalnız bu cihaz,
/// ilk kilit açılıştan sonra erişilebilir: arka planda da okunabilsin diye).
class SecureFriendVaultStorage implements FriendVaultStorage {
  const SecureFriendVaultStorage({this.key = 'arkadas_vault_v1'});

  /// SOS katmanı kendi durumunu ayrı anahtarda tutar ('sos_mesh_v1').
  final String key;
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  @override
  Future<String?> read() => _storage.read(key: key);

  @override
  Future<void> write(String value) => _storage.write(key: key, value: value);

  @override
  Future<void> wipe() => _storage.delete(key: key);
}

/// Testler için bellek içi depolama.
class MemoryFriendVaultStorage implements FriendVaultStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
  @override
  Future<void> wipe() async => value = null;
}
