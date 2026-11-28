import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth_repository.dart';
import '../../data/providers.dart';
import '../../domain/models/models.dart';

/// Who is signed in. `null` data means signed out; loading means the saved
/// session is still being restored at start-up.
class AuthController extends AsyncNotifier<Educator?> {
  @override
  Future<Educator?> build() =>
      ref.watch(authRepositoryProvider).restoreSession();

  /// Throws [AuthException] when refused; state is left signed out.
  Future<void> signIn(String username, String password) async {
    final educator = await ref
        .read(authRepositoryProvider)
        .signIn(username: username.trim(), password: password);
    state = AsyncData(educator);
  }

  Future<void> setNewPassword(String newPassword) async {
    final educator = await ref
        .read(authRepositoryProvider)
        .setNewPassword(newPassword);
    state = AsyncData(educator);
  }

  Future<void> updateContact({String? email, String? phone}) async {
    final educator = await ref
        .read(authRepositoryProvider)
        .updateContact(email: email, phone: phone);
    state = AsyncData(educator);
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const AsyncData(null);
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, Educator?>(
  AuthController.new,
);

/// The signed-in educator, or null for the brief moment between signing out
/// and the router leaving the signed-in screens. Screens return an empty box
/// in that case rather than throwing.
final currentEducatorProvider = Provider<Educator?>(
  (ref) => ref.watch(authControllerProvider).value,
);

/// Schools the signed-in educator may see, sorted by name.
final mySchoolsProvider = FutureProvider<List<School>>((ref) {
  final educator = ref.watch(authControllerProvider).value;
  if (educator == null) return const [];
  return ref.watch(schoolRepositoryProvider).schoolsFor(educator);
});

/// True when the signed-in person has admin access (see
/// [AuthRepository.isAdmin]).
final isAdminProvider = FutureProvider<bool>((ref) {
  if (ref.watch(authControllerProvider).value == null) return false;
  return ref.watch(authRepositoryProvider).isAdmin();
});

/// Positions the signed-in person may give someone. Only an admin may make
/// a program coordinator.
final assignableRolesProvider = Provider<List<Role>>((ref) {
  final admin = ref.watch(isAdminProvider).value ?? false;
  return [
    for (final r in Role.values)
      if (admin || r != Role.programCoordinator) r,
  ];
});

String authFailureMessage(AuthFailure failure) => switch (failure) {
  AuthFailure.wrongCredentials => 'Username or password is incorrect.',
  AuthFailure.inactiveAccount =>
    'This account is inactive. Ask your program coordinator for help.',
  AuthFailure.weakPassword => 'Use at least 8 characters.',
  AuthFailure.offline =>
    'You need an internet connection the first time you log in.',
};
