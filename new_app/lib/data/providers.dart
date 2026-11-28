import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_repository.dart';

/// Both are overridden in `main.dart` with the backend in use, and in tests
/// with fakes. Reading them without an override is a wiring mistake.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw UnimplementedError('authRepositoryProvider not overridden'),
);

final schoolRepositoryProvider = Provider<SchoolRepository>(
  (ref) => throw UnimplementedError('schoolRepositoryProvider not overridden'),
);
