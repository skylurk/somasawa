import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Android and iOS read their Firebase settings from the files Google
/// provides (`google-services.json`, `GoogleService-Info.plist`). A browser
/// has no such file, so the web app's settings live here. These values
/// identify the project; they are not secrets. Access is decided by sign-in
/// and the security rules.
const _web = FirebaseOptions(
  apiKey: 'AIzaSyDS_Iw0hkyTa_O8gF2t3qX_ZbII46XNWdg',
  authDomain: 'somasawa.firebaseapp.com',
  projectId: 'somasawa',
  storageBucket: 'somasawa.firebasestorage.app',
  messagingSenderId: '484315227354',
  appId: '1:484315227354:web:af9504a06cc5df4112b1e3',
);

/// Null on phones, where the native file is used.
FirebaseOptions? get platformFirebaseOptions => kIsWeb ? _web : null;
