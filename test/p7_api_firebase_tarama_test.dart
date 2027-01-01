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
  'FirebaseCrashlytics.instance',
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

  // P8: seçicisi olsa bile API uygulaması verilmemiş özellik sessizce Firebase'e düşer.
  test('her BackendConfig.pick bir API uygulaması verir', () {
    final eksik = <String>[];
    for (final f in _dartFiles()) {
      final src = f.readAsStringSync();
      for (final m in RegExp(r'BackendConfig\.pick<[^>]+>\(').allMatches(src)) {
        final end = src.indexOf(');', m.end);
        final args = src.substring(m.end, end < 0 ? src.length : end);
        if (!RegExp(r'\bapi\s*:').hasMatch(args)) eksik.add('${_rel(f)}:${_line(src, m.start)}');
      }
    }
    expect(eksik, isEmpty, reason: 'api: verilmemiş seçim (API kipinde Firebase kullanılır): ${eksik.join(', ')}');
  });

  test('main.dart Firebase veri/Crashlytics servislerine doğrudan dokunmaz', () {
    final src = File('lib/main.dart').readAsStringSync();
    for (final t in [..._firebase, 'package:firebase_crashlytics', 'package:cloud_firestore', 'package:firebase_auth']) {
      expect(src.contains(t), isFalse, reason: 'main.dart: $t (CrashReporting / FirebaseArtikTemizligi kullanılmalı)');
    }
  });

  test('Crashlytics yalnız CrashReporting içinde ve API kipinde kapalı', () {
    final disarida = [
      for (final f in _dartFiles())
        if (f.readAsStringSync().contains('FirebaseCrashlytics') && _rel(f) != 'lib/core/utils/crash_reporting.dart')
          _rel(f),
    ];
    expect(disarida, isEmpty);
    final cr = File('lib/core/utils/crash_reporting.dart').readAsStringSync();
    expect(cr.contains('setCrashlyticsCollectionEnabled(false)'), isTrue);
    expect(cr.contains('BackendConfig.isApi'), isTrue);
  });

  test('cloud_functions kullanılmıyor', () {
    expect(File('pubspec.yaml').readAsStringSync().contains('cloud_functions'), isFalse);
    final kullanan = [
      for (final f in _dartFiles())
        if (f.readAsStringSync().contains('package:cloud_functions')) _rel(f),
    ];
    expect(kullanan, isEmpty);
  });
}

Iterable<File> _dartFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

String _rel(File f) => f.path.replaceAll('\\', '/');

int _line(String src, int offset) => '\n'.allMatches(src.substring(0, offset)).length + 1;
