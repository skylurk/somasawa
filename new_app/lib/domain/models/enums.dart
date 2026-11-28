/// Shared enums for the SomaSawa data model.
///
/// Every enum is stored by its [name], so renaming a value is a data
/// migration. Add new values at will; do not rename existing ones.
library;

T enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// The four kinds of educator in the designs.
enum Role {
  teacher('Teacher'),
  leadTeacher('Lead teacher'),
  mentor('Mentor'),
  programCoordinator('Program coordinator');

  const Role(this.label);
  final String label;

  /// Supervisors get the admin area (the building icon on Home).
  bool get isSupervisor => this != Role.teacher;

  /// Lead teachers are tied to one school; mentors to several;
  /// program coordinators see every school.
  bool get seesAllSchools => this == Role.programCoordinator;
}

enum Subject {
  literacy('Literacy'),
  numeracy('Numeracy');

  const Subject(this.label);
  final String label;

  /// Learning levels a student moves through, lowest first.
  List<String> get levels => switch (this) {
    Subject.literacy => const [
      'Beginner',
      'Letter',
      'Word',
      'Paragraph',
      'Story',
    ],
    Subject.numeracy => const [
      'Number recognition',
      'Addition',
      'Subtraction',
      'Multiplication',
      'Division',
    ],
  };
}

enum ClassSession {
  morning('AM'),
  afternoon('PM');

  const ClassSession(this.shortLabel);
  final String shortLabel;
}

enum AttendanceStatus { present, absent }

enum AssessmentKind { baseline, endline, progress }

enum LessonOffStatus { pending, approved, denied }

enum CommentTarget { dailyAgenda, weeklyObjective, schoolReport }

/// How a student is doing against a week's objectives.
enum ProgressStatus {
  behind('Behind'),
  onTrack('On-track'),
  advanced('Advanced');

  const ProgressStatus(this.label);
  final String label;
}
