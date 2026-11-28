import 'enums.dart';

typedef Json = Map<String, Object?>;

DateTime? parseDate(Object? v) => v is String ? DateTime.tryParse(v) : null;
List<String> stringList(Object? v) =>
    v is List ? v.map((e) => e.toString()).toList() : const [];

class School {
  const School({
    required this.id,
    required this.name,
    this.tscCode,
    this.phone,
    this.zone,
    this.subCounty,
    this.county,
    this.active = true,
  });

  final String id;
  final String name;

  /// Teachers Service Commission code of the school.
  final String? tscCode;
  final String? phone;
  final String? zone;
  final String? subCounty;
  final String? county;

  /// Schools are deactivated, never deleted, so past records stay readable.
  final bool active;

  factory School.fromMap(Json m) => School(
    id: m['id'] as String,
    name: m['name'] as String? ?? '',
    tscCode: m['tscCode'] as String?,
    phone: m['phone'] as String?,
    zone: m['zone'] as String?,
    subCounty: m['subCounty'] as String?,
    county: m['county'] as String?,
    active: m['active'] as bool? ?? true,
  );

  School copyWith({bool? active}) => School(
    id: id,
    name: name,
    tscCode: tscCode,
    phone: phone,
    zone: zone,
    subCounty: subCounty,
    county: county,
    active: active ?? this.active,
  );

  /// "30, Kisumu West, Kisumu" from whichever parts are filled in.
  String get address => [
    zone,
    subCounty,
    county,
  ].where((p) => p != null && p.trim().isNotEmpty).join(', ');

  Json toMap() => {
    'id': id,
    'name': name,
    'tscCode': tscCode,
    'phone': phone,
    'zone': zone,
    'subCounty': subCounty,
    'county': county,
    'active': active,
  };
}

class Educator {
  const Educator({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.schoolIds = const [],
    this.email,
    this.phone,
    this.tscCode,
    this.active = true,
    this.mustChangePassword = false,
  });

  final String id;
  final String username;
  final String firstName;
  final String lastName;
  final Role role;

  /// One school for teachers and lead teachers, several for mentors,
  /// empty for program coordinators (who see all schools).
  final List<String> schoolIds;
  final String? email;
  final String? phone;

  /// Teachers Service Commission code; follows the teacher's school.
  final String? tscCode;
  final bool active;

  /// True while the educator still has the temporary password a coordinator
  /// gave them; the app must send them to "Setting a new password".
  final bool mustChangePassword;

  String get fullName => '$firstName $lastName'.trim();

  Educator copyWith({
    String? firstName,
    String? lastName,
    Role? role,
    List<String>? schoolIds,
    String? email,
    String? phone,
    bool? active,
  }) => Educator(
    id: id,
    username: username,
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    role: role ?? this.role,
    schoolIds: schoolIds ?? this.schoolIds,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    tscCode: tscCode,
    active: active ?? this.active,
    mustChangePassword: mustChangePassword,
  );

  bool canSeeSchool(String schoolId) =>
      role.seesAllSchools || schoolIds.contains(schoolId);

  factory Educator.fromMap(Json m) => Educator(
    id: m['id'] as String,
    username: m['username'] as String? ?? '',
    firstName: m['firstName'] as String? ?? '',
    lastName: m['lastName'] as String? ?? '',
    role: enumByName(Role.values, m['role'], Role.teacher),
    schoolIds: stringList(m['schoolIds']),
    email: m['email'] as String?,
    phone: m['phone'] as String?,
    tscCode: m['tscCode'] as String?,
    active: m['active'] as bool? ?? true,
    mustChangePassword: m['mustChangePassword'] as bool? ?? false,
  );

  Json toMap() => {
    'id': id,
    'username': username,
    'firstName': firstName,
    'lastName': lastName,
    'role': role.name,
    'schoolIds': schoolIds,
    'email': email,
    'phone': phone,
    'tscCode': tscCode,
    'active': active,
    'mustChangePassword': mustChangePassword,
  };
}

class Student {
  const Student({
    required this.id,
    required this.schoolId,
    required this.firstName,
    required this.lastName,
    this.dateOfBirth,
    this.grade,
    this.gender,
    this.active = true,
  });

  final String id;
  final String schoolId;
  final String firstName;
  final String lastName;
  final DateTime? dateOfBirth;

  /// School grade (the programme targets grades 3 to 5).
  final int? grade;
  final String? gender;
  final bool active;

  String get fullName => '$firstName $lastName'.trim();

  factory Student.fromMap(Json m) => Student(
    id: m['id'] as String,
    schoolId: m['schoolId'] as String? ?? '',
    firstName: m['firstName'] as String? ?? '',
    lastName: m['lastName'] as String? ?? '',
    dateOfBirth: parseDate(m['dateOfBirth']),
    grade: (m['grade'] as num?)?.toInt(),
    gender: m['gender'] as String?,
    active: m['active'] as bool? ?? true,
  );

  Json toMap() => {
    'id': id,
    'schoolId': schoolId,
    'firstName': firstName,
    'lastName': lastName,
    'dateOfBirth': dateOfBirth?.toIso8601String(),
    'grade': grade,
    'gender': gender,
    'active': active,
  };
}
