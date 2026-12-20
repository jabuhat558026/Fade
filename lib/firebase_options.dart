import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static const googleServerClientId =
      '823112217856-r2ja0o7id32kd7n3nqikp6793lhksreg.apps.googleusercontent.com';

  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }

    throw UnsupportedError(
      'Firebase is configured only for Android in this project.',
    );
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCoedrHh0HAy9OUoYjDCWIferqFayZmrhU',
    appId: '1:823112217856:android:91e23573661c86cf1e6fe5',
    messagingSenderId: '823112217856',
    projectId: 'fade-75313',
    storageBucket: 'fade-75313.firebasestorage.app',
  );
}
