import '../domain/models/models.dart';

/// Why a sign-in or password change was refused. The UI turns these into
/// messages; repositories never return user-facing text.
enum AuthFailure { wrongCredentials, inactiveAccount, weakPassword, offline }

class AuthException implements Exception {
  const AuthException(this.failure);
  final AuthFailure failure;

  @override
  String toString() => 'AuthException(${failure.name})';
}

/// Sign-in and session handling.
///
/// The app only talks to this interface. [LocalAuthRepository] backs it with
/// made-up accounts during development; the Firebase implementation replaces
/// it once the project exists, with no change to screens.
abstract interface class AuthRepository {
  /// The educator signed in on this phone, or null. Must work offline.
  Future<Educator?> restoreSession();

  /// Throws [AuthException] when refused.
  Future<Educator> signIn({required String username, required String password});

  /// Replaces a temporary password and clears [Educator.mustChangePassword].
  Future<Educator> setNewPassword(String newPassword);

  /// Updates the signed-in educator's own contact details.
  Future<Educator> updateContact({String? email, String? phone});

  Future<void> signOut();

  /// Whether the signed-in person has the separate "admin" access, which
  /// alone may add, change or remove program coordinators. It is not a
  /// position: someone can be an admin, a coordinator, both or neither.
  Future<bool> isAdmin();
}

/// Why a program coordinator's change to schools or accounts was refused.
enum AdminFailure {
  usernameTaken,
  weakPassword,
  offline,

  /// The backend does not let the app create logins.
  signUpDisabled,
  notAllowed,
}

class AdminException implements Exception {
  const AdminException(this.failure);
  final AdminFailure failure;

  @override
  String toString() => 'AdminException(${failure.name})';
}

/// How many schools each position is tied to: one for teachers and lead
/// teachers, one or more for mentors, none for program coordinators.
String? schoolAssignmentError(Role role, List<String> schoolIds) =>
    switch (role) {
      Role.teacher ||
      Role.leadTeacher => schoolIds.length == 1 ? null : 'Select one school.',
      Role.mentor => schoolIds.isEmpty ? 'Select at least one school.' : null,
      Role.programCoordinator => null,
    };

/// Schools and the people directory. The second half is for program
/// coordinators only; the security rules refuse it to anyone else.
abstract interface class SchoolRepository {
  /// Schools the given educator is allowed to see, sorted by name.
  Future<List<School>> schoolsFor(Educator educator);

  /// Active educators other than [educator], sorted by name. Used for
  /// @tagging; later backends should narrow this to people the educator
  /// works with.
  Future<List<Educator>> colleaguesOf(Educator educator);

  /// Every school, including inactivated ones, sorted by name.
  Future<List<School>> allSchools();

  /// Creates the school when its id is empty, otherwise updates it.
  /// Schools are inactivated, never deleted.
  Future<School> saveSchool(School school);

  /// Every educator, including inactivated ones, sorted by name.
  Future<List<Educator>> allEducators();

  /// Creates a login and profile. The id of [draft] is ignored. The new
  /// person must choose their own password at first login.
  /// Throws [AdminException] when refused.
  Future<Educator> createEducator(Educator draft, {required String password});

  /// Updates name, contact details, position, schools and active state.
  Future<Educator> updateEducator(Educator educator);
}

/// Shared rule so every backend enforces the same minimum.
bool isAcceptablePassword(String password) => password.trim().length >= 8;
