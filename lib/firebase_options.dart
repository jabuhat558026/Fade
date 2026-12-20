import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static const googleServerClientId =
      '823112217856-r2ja0o7id32kd7n3nqikp6793lhksreg.apps.googleusercontent.com';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }

    throw UnsupportedError(
      'Firebase is configured only for Android and web in this project.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB81PmkGTmMf3LQqniZC7VRUzdAm6MYb40',
    appId: '1:823112217856:web:8c347ac80ec32bc61e6fe5',
    authDomain: 'fade-75313.firebaseapp.com',
    messagingSenderId: '823112217856',
    projectId: 'fade-75313',
    storageBucket: 'fade-75313.firebasestorage.app',
    measurementId: 'G-XKB76J1GFX',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCoedrHh0HAy9OUoYjDCWIferqFayZmrhU',
    appId: '1:823112217856:android:91e23573661c86cf1e6fe5',
    messagingSenderId: '823112217856',
    projectId: 'fade-75313',
    storageBucket: 'fade-75313.firebasestorage.app',
  );
}
