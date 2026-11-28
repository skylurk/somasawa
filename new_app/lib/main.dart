import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/header_scaffold.dart';
import 'data/doc_store.dart';
import 'data/firebase_backend.dart';
import 'data/local_repositories.dart';
import 'data/providers.dart';
import 'data/teaching_providers.dart';
import 'dev/dev_seed.dart';
import 'firebase_options.dart';
import 'router.dart';

/// Which backend to run on.
///
/// - `firebase` (default): the live "somasawa" project.
/// - `emulator`: Firebase emulators on this computer, for testing.
/// - `local`: no server, made-up accounts stored on the phone. Debug only.
///
/// Choose with `flutter run --dart-define=BACKEND=local`.
const backendName = String.fromEnvironment('BACKEND', defaultValue: 'firebase');

/// Host the emulators run on. 10.0.2.2 is "this computer" as seen from the
/// Android emulator.
const emulatorHost = String.fromEnvironment(
  'EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (backendName == 'local') {
    if (!kDebugMode) {
      runApp(const _NoBackendApp());
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final backend = LocalDevBackend(prefs: prefs, seedJson: devSeedJson);
    final store = LocalDocStore(prefs);
    await backend.seedStudentsInto(store);
    runApp(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(backend),
          schoolRepositoryProvider.overrideWithValue(backend),
          docStoreProvider.overrideWithValue(store),
        ],
        child: const SomaSawaApp(),
      ),
    );
    return;
  }

  try {
    await Firebase.initializeApp(options: platformFirebaseOptions);
    if (backendName == 'emulator') {
      await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
    }
    // Keep a copy of everything read on the phone so the app works offline.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } catch (e) {
    debugPrint('Firebase not available: $e');
    runApp(const _NoBackendApp());
    return;
  }

  final backend = FirebaseBackend(
    authEmulator: backendName == 'emulator'
        ? (host: emulatorHost, port: 9099)
        : null,
  );
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(backend),
        schoolRepositoryProvider.overrideWithValue(backend),
        docStoreProvider.overrideWithValue(FirestoreDocStore()),
      ],
      child: const SomaSawaApp(),
    ),
  );
}

class SomaSawaApp extends ConsumerWidget {
  const SomaSawaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'SomaSawa',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    routerConfig: ref.watch(routerProvider),
    // A narrow browser window keeps the phone shape, centred. A wide one
    // gets the desktop layout (see `isWideLayout`).
    builder: (context, child) => kIsWeb && !isWideLayout(context)
        ? ColoredBox(
            color: const Color(0xFFE7ECEC),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ClipRect(child: child),
              ),
            ),
          )
        : child!,
  );
}

/// Shown when the app cannot reach any backend it is allowed to use.
class _NoBackendApp extends StatelessWidget {
  const _NoBackendApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: AppTheme.light(),
    home: const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'SomaSawa could not start. Please close the app and open it again.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
