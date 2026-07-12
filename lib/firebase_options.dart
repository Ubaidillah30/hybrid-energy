// File ini adalah PLACEHOLDER.
// Setelah Anda menjalankan `flutterfire configure` di terminal, file ini akan
// OTOMATIS DITIMPA dengan konfigurasi asli (API key, App ID, dsb) dari
// project Firebase Anda. Anda tidak perlu mengedit file ini secara manual.
//
// Jangan hapus file ini sebelum menjalankan flutterfire configure, karena
// main.dart sudah meng-import DefaultFirebaseOptions dari sini.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions belum dikonfigurasi untuk web. '
        'Jalankan `flutterfire configure` untuk melengkapi.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyB-DjisXED1s10PhTfzXS5psEK4n6i244o',
    appId: '1:609043878684:ios:4ac4c8989382d23374a0d9',
    messagingSenderId: '609043878684',
    projectId: 'hybrid-energy-7e9ea',
    databaseURL: 'https://hybrid-energy-7e9ea-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'hybrid-energy-7e9ea.firebasestorage.app',
    iosBundleId: 'com.example.pompaDashboardApp',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBA7w2BJMBrS4VgkWVymUJTdasfHUaVWro',
    appId: '1:609043878684:android:5dad3689ee4f399f74a0d9',
    messagingSenderId: '609043878684',
    projectId: 'hybrid-energy-7e9ea',
    databaseURL: 'https://hybrid-energy-7e9ea-default-rtdb.asia-southeast1.firebasedatabase.app',
    storageBucket: 'hybrid-energy-7e9ea.firebasestorage.app',
  );
}
