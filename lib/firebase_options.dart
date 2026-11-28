// Firebase yapılandırması. Android: android/app/google-services.json ile aynı değerler.
// iOS: Firebase'deki iOS uygulaması (com.hekzapot.umrerehberim) — GoogleService-Info.plist değerleri.
// `flutterfire configure --project=umrerehberim-cc99e --platforms=android,ios` ile yeniden üretilebilir.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    if (defaultTargetPlatform == TargetPlatform.iOS) return ios;
    throw UnsupportedError('Umre Rehberim yalnızca Android ve iOS için yapılandırıldı.');
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA8X1JQfgxHrhtnEgfqVVK8Lktw9ga7AHI',
    appId: '1:1067107936961:android:30ece9897e1fd7918e0240',
    messagingSenderId: '1067107936961',
    projectId: 'umrerehberim-cc99e',
    storageBucket: 'umrerehberim-cc99e.firebasestorage.app',
    databaseURL: 'https://umrerehberim-cc99e-default-rtdb.firebaseio.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDbHchM-3RvwMHX5AodAu5c-iuCJ8fS5nU',
    appId: '1:1067107936961:ios:d2bcb8d0addf8ba08e0240',
    messagingSenderId: '1067107936961',
    projectId: 'umrerehberim-cc99e',
    storageBucket: 'umrerehberim-cc99e.firebasestorage.app',
    databaseURL: 'https://umrerehberim-cc99e-default-rtdb.firebaseio.com',
    iosClientId: '1067107936961-u5kh79v538h909h3hhetrbkj3tg0k0ua.apps.googleusercontent.com',
    iosBundleId: 'com.hekzapot.umrerehberim',
  );
}
