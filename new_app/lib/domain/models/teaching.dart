import 'enums.dart';
import 'people.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// A class a teacher runs for one subject in one term.
/// Teachers create one class per subject (see the set-up tip in the designs).
class SchoolClass {
  const SchoolClass({
    required this.id,
    required this.schoolId,
    required this.teacherId,
    required this.year,
    required this.term,
    required this.startDate,
    required this.subject,
    required this.session,
    this.levels = const [],
    this.termGoal,
    this.studentIds = const [],
    this.weeks = defaultWeeks,
    this.archived = false,
  });

  /// A SomaSawa session runs six weeks; teachers can add extra weeks.
  static const defaultWeeks = 6;

  final String id;
  final String schoolId;
  final String teacherId;
  final int year;

  /// 1, 2 or 3 (Kenyan school year).
  final int term;
  final DateTime startDate;
  final Subject subject;
  final ClassSession session;

  /// Learning levels taught in this class, e.g. Word, Paragraph, Story.
  final List<String> levels;
  final String? termGoal;
  final List<String> studentIds;
  final int weeks;

  /// Archived classes are read-only everywhere.
  final bool archived;

  String get termLabel => 'Term $term, $year';

  /// Title as shown on Home, e.g. "TERM 2, 2023 - LITERACY (AM)".
  String get title =>
      '$termLabel - ${subject.label} (${session.shortLabel})'.toUpperCase();

  /// First day of week [n] (1-based).
  DateTime weekStart(int n) {
    final s = dateOnly(startDate);
    return DateTime(s.year, s.month, s.day + 7 * (n - 1));
  }

  DateTime weekEnd(int n) {
    final s = weekStart(n);
    return DateTime(s.year, s.month, s.day + 6);
  }

  /// Week number [day] falls in, or null when outside the class's weeks.
  int? weekOf(DateTime day) {
    // Compare calendar days in UTC so daylight-saving shifts cannot skew it.
    int ord(DateTime d) => DateTime.utc(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime.utc(1970)).inDays;
    final diff = ord(day) - ord(startDate);
    if (diff < 0) return null;
    final n = diff ~/ 7 + 1;
    return n > weeks ? null : n;
  }

  SchoolClass copyWith({
    ClassSession? session,
    List<String>? levels,
    String? termGoal,
    List<String>? studentIds,
    int? weeks,
    bool? archived,
  }) => SchoolClass(
    id: id,
    schoolId: schoolId,
    teacherId: teacherId,
    year: year,
    term: term,
    startDate: startDate,
    subject: subject,
    session: session ?? this.session,
    levels: levels ?? this.levels,
    termGoal: termGoal ?? this.termGoal,
    studentIds: studentIds ?? this.studentIds,
    weeks: weeks ?? this.weeks,
    archived: archived ?? this.archived,
  );

  factory SchoolClass.fromMap(Json m) => SchoolClass(
    id: m['id'] as String,
    schoolId: m['schoolId'] as String? ?? '',
    teacherId: m['teacherId'] as String? ?? '',
    year: (m['year'] as num?)?.toInt() ?? 0,
    term: (m['term'] as num?)?.toInt() ?? 1,
    startDate: parseDate(m['startDate']) ?? DateTime(1970),
    subject: enumByName(Subject.values, m['subject'], Subject.literacy),
    session: enumByName(
      ClassSession.values,
      m['session'],
      ClassSession.morning,
    ),
    levels: stringList(m['levels']),
    termGoal: m['termGoal'] as String?,
    studentIds: stringList(m['studentIds']),
    weeks: (m['weeks'] as num?)?.toInt() ?? defaultWeeks,
    archived: m['archived'] as bool? ?? false,
  );

  Json toMap() => {
    'id': id,
    'schoolId': schoolId,
    'teacherId': teacherId,
    'year': year,
    'term': term,
    'startDate': startDate.toIso8601String(),
    'subject': subject.name,
    'session': session.name,
    'levels': levels,
    'termGoal': termGoal,
    'studentIds': studentIds,
    'weeks': weeks,
    'archived': archived,
  };
}

/// A named set of students inside a class ("Group #1" by default).
/// A group stays on the agenda from the day it was made until it is deleted.
class StudentGroup {
  const StudentGroup({
    required this.id,
    required this.classId,
    required this.name,
    required this.createdOn,
    this.studentIds = const [],
    this.deletedOn,
  });

  final String id;
  final String classId;
  final String name;
  final DateTime createdOn;
  final List<String> studentIds;

  /// Deleting hides the group from this day on; earlier days keep it.
  final DateTime? deletedOn;

  bool visibleOn(DateTime day) {
    final d = dateOnly(day);
    return !d.isBefore(dateOnly(createdOn)) &&
        (deletedOn == null || d.isBefore(dateOnly(deletedOn!)));
  }

  StudentGroup copyWith({
    String? name,
    List<String>? studentIds,
    DateTime? deletedOn,
  }) => StudentGroup(
    id: id,
    classId: classId,
    name: name ?? this.name,
    createdOn: createdOn,
    studentIds: studentIds ?? this.studentIds,
    deletedOn: deletedOn ?? this.deletedOn,
  );

  factory StudentGroup.fromMap(Json m) => StudentGroup(
    id: m['id'] as String,
    classId: m['classId'] as String? ?? '',
    name: m['name'] as String? ?? '',
    createdOn: parseDate(m['createdOn']) ?? DateTime(1970),
    studentIds: stringList(m['studentIds']),
    deletedOn: parseDate(m['deletedOn']),
  );

  Json toMap() => {
    'id': id,
    'classId': classId,
    'name': name,
    'createdOn': createdOn.toIso8601String(),
    'studentIds': studentIds,
    'deletedOn': deletedOn?.toIso8601String(),
  };
}

class WeeklyObjective {
  const WeeklyObjective({
    required this.id,
    required this.classId,
    required this.week,
    required this.text,
    this.order = 0,
  });

  final String id;
  final String classId;

  /// Week number within the class, starting at 1.
  final int week;
  final String text;
  final int order;

  WeeklyObjective copyWith({String? text}) => WeeklyObjective(
    id: id,
    classId: classId,
    week: week,
    text: text ?? this.text,
    order: order,
  );

  factory WeeklyObjective.fromMap(Json m) => WeeklyObjective(
    id: m['id'] as String,
    classId: m['classId'] as String? ?? '',
    week: (m['week'] as num?)?.toInt() ?? 1,
    text: m['text'] as String? ?? '',
    order: (m['order'] as num?)?.toInt() ?? 0,
  );

  Json toMap() => {
    'id': id,
    'classId': classId,
    'week': week,
    'text': text,
    'order': order,
  };
}

/// One planned activity for a group, tied to a weekly objective.
///
/// Carry-over is a rule, not a stored change: see [shownOn]. Nothing is
/// rewritten overnight, so it works offline and two phones cannot disagree.
class DailyActivity {
  const DailyActivity({
    required this.id,
    required this.classId,
    required this.groupId,
    required this.date,
    required this.text,
    this.objectiveId,
    this.done = false,
    this.completedAt,
  });

  final String id;
  final String classId;
  final String groupId;

  /// The day it was planned for.
  final DateTime date;
  final String text;
  final String? objectiveId;
  final bool done;
  final DateTime? completedAt;

  /// The one day this activity appears on the agenda:
  /// - done: the day it was completed;
  /// - not done and planned for the future: the planned day;
  /// - not done and planned for today or earlier: today (carried over).
  DateTime shownOn(DateTime today) {
    if (done) return dateOnly(completedAt ?? date);
    final planned = dateOnly(date);
    final t = dateOnly(today);
    return planned.isAfter(t) ? planned : t;
  }

  bool carriedOver(DateTime today) =>
      !done && dateOnly(date).isBefore(dateOnly(today));

  DailyActivity copyWith({String? text, String? objectiveId}) => DailyActivity(
    id: id,
    classId: classId,
    groupId: groupId,
    date: date,
    text: text ?? this.text,
    objectiveId: objectiveId ?? this.objectiveId,
    done: done,
    completedAt: completedAt,
  );

  DailyActivity markDone(bool value, DateTime now) => DailyActivity(
    id: id,
    classId: classId,
    groupId: groupId,
    date: date,
    text: text,
    objectiveId: objectiveId,
    done: value,
    completedAt: value ? now : null,
  );

  factory DailyActivity.fromMap(Json m) => DailyActivity(
    id: m['id'] as String,
    classId: m['classId'] as String? ?? '',
    groupId: m['groupId'] as String? ?? '',
    date: parseDate(m['date']) ?? DateTime(1970),
    text: m['text'] as String? ?? '',
    objectiveId: m['objectiveId'] as String?,
    done: m['done'] as bool? ?? false,
    completedAt: parseDate(m['completedAt']),
  );

  Json toMap() => {
    'id': id,
    'classId': classId,
    'groupId': groupId,
    'date': date.toIso8601String(),
    'text': text,
    'objectiveId': objectiveId,
    'done': done,
    'completedAt': completedAt?.toIso8601String(),
  };
}
