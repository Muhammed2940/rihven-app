import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P7 gerileme koruması: `BACKEND=api` derlemesinde push (FCM) dışında Firebase'e gidilmemeli.
/// Firebase'e doğrudan dokunan her `lib/` dosyası ya bir Firebase uygulamasıdır (adında firebase/
/// firestore/rtdb geçer, yalnız Firebase kipinde seçilir) ya da backend seçicisi içerir
/// (`usesApi`, `ApiAuthService.enabled`, `CcApi.on` …). Bilerek Firebase'de kalanlar [_izinli].
const _firebase = [
  'FirebaseFirestore.instance',
  'FirebaseAuth.instance',
  'FirebaseDatabase.instance',
  'FirebaseStorage.instance',
  'FirebaseFunctions.instance',
];

const _secici = [
  'usesApi',
  'ApiAuthService.enabled',
  'CcApi.on',
  'BackendConfig',
  'useApi',
  '_api',
];

/// Bilerek seçicisiz: yalnız Firebase kipinde çağrılır ya da FCM (her iki kipte) içindir.
const _izinli = {
  'lib/main.dart', // Firebase.initializeApp (FCM için her iki kipte gerekli)
  'lib/common/services/google_auth_service.dart', // Firebase giriş akışı; API kipinde yalnız googleIdToken kullanılır
  'lib/common/services/telsiz_token_provider.dart', // Firebase jeton sağlayıcısı; API kipinde ApiTokenProvider seçilir
  'lib/common/services/firebase_messaging_service.dart', // FCM
  'lib/common/services/notification_topic_service.dart', // FCM topic (API kipinde PushDeviceService.usesTopics=false)
};

void main() {
  test('API kipinde seçicisiz Firebase çağrısı yok', () {
    final ihlal = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final path = f.path.replaceAll('\\', '/');
      if (!path.endsWith('.dart') || _izinli.contains(path)) continue;
      final name = path.split('/').last;
      if (RegExp(r'firebase|firestore|rtdb').hasMatch(name)) continue;
      final src = f.readAsStringSync();
      if (!_firebase.any(src.contains)) continue;
      if (_secici.any(src.contains)) continue;
      ihlal.add(path);
    }
    expect(ihlal, isEmpty, reason: 'Bu dosyalar API kipinde de Firebase\'e gidebilir: ${ihlal.join(', ')}');
  });
}
