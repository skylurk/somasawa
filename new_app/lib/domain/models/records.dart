import 'enums.dart';
import 'people.dart';

/// One student's attendance for one class on one day.
/// [recordedBy] matters: when a supervisor covers an absent teacher the
/// designs show "`name` covered the class".
class StudentAttendance {
  const StudentAttendance({
    required this.id,
    required this.classId,
    required this.studentId,
    required this.date,
    required this.status,
    required this.recordedBy,
    required this.recordedAt,
  });

  final String id;
  final String classId;
  final String studentId;
  final DateTime date;
  final AttendanceStatus status;
  final String recordedBy;
  final DateTime recordedAt;

  factory StudentAttendance.fromMap(Json m) => StudentAttendance(
    id: m['id'] as String,
    classId: m['classId'] as String? ?? '',
    studentId: m['studentId'] as String? ?? '',
    date: parseDate(m['date'])!,
    status: enumByName(
      AttendanceStatus.values,
      m['status'],
      AttendanceStatus.present,
    ),
    recordedBy: m['recordedBy'] as String? ?? '',
    recordedAt: parseDate(m['recordedAt'])!,
  );

  Json toMap() => {
    'id': id,
    'classId': classId,
    'studentId': studentId,
    'date': date.toIso8601String(),
    'status': status.name,
    'recordedBy': recordedBy,
    'recordedAt': recordedAt.toIso8601String(),
  };
}

/// A teacher's clock-in and clock-out for one class on one day.
class TeacherAttendance {
  const TeacherAttendance({
    required this.id,
    required this.educatorId,
    required this.classId,
    required this.date,
    this.clockIn,
    this.clockOut,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String educatorId;
  final String classId;
  final DateTime date;
  final DateTime? clockIn;
  final DateTime? clockOut;

  /// Where the teacher clocked in, if location checks are switched on.
  final double? latitude;
  final double? longitude;

  factory TeacherAttendance.fromMap(Json m) => TeacherAttendance(
    id: m['id'] as String,
    educatorId: m['educatorId'] as String? ?? '',
    classId: m['classId'] as String? ?? '',
    date: parseDate(m['date'])!,
    clockIn: parseDate(m['clockIn']),
    clockOut: parseDate(m['clockOut']),
    latitude: (m['latitude'] as num?)?.toDouble(),
    longitude: (m['longitude'] as num?)?.toDouble(),
  );

  Json toMap() => {
    'id': id,
    'educatorId': educatorId,
    'classId': classId,
    'date': date.toIso8601String(),
    'clockIn': clockIn?.toIso8601String(),
    'clockOut': clockOut?.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
  };
}

/// The level a student has reached in a subject at a point in time.
class Assessment {
  const Assessment({
    required this.id,
    required this.studentId,
    required this.classId,
    required this.subject,
    required this.kind,
    required this.level,
    required this.date,
    required this.recordedBy,
    this.note,
  });

  final String id;
  final String studentId;
  final String classId;
  final Subject subject;
  final AssessmentKind kind;

  /// One of [Subject.levels].
  final String level;
  final DateTime date;
  final String recordedBy;
  final String? note;

  factory Assessment.fromMap(Json m) => Assessment(
    id: m['id'] as String,
    studentId: m['studentId'] as String? ?? '',
    classId: m['classId'] as String? ?? '',
    subject: enumByName(Subject.values, m['subject'], Subject.literacy),
    kind: enumByName(AssessmentKind.values, m['kind'], AssessmentKind.progress),
    level: m['level'] as String? ?? '',
    date: parseDate(m['date'])!,
    recordedBy: m['recordedBy'] as String? ?? '',
    note: m['note'] as String?,
  );

  Json toMap() => {
    'id': id,
    'studentId': studentId,
    'classId': classId,
    'subject': subject.name,
    'kind': kind.name,
    'level': level,
    'date': date.toIso8601String(),
    'recordedBy': recordedBy,
    'note': note,
  };
}

class LessonOffRequest {
  const LessonOffRequest({
    required this.id,
    required this.educatorId,
    required this.schoolId,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.createdAt,
    this.classIds = const [],
    this.status = LessonOffStatus.pending,
    this.decidedBy,
    this.decidedAt,
    this.educatorName = '',
    this.educatorRole = Role.teacher,
  });

  final String id;
  final String educatorId;
  final String schoolId;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final DateTime createdAt;
  final List<String> classIds;
  final LessonOffStatus status;
  final String? decidedBy;
  final DateTime? decidedAt;

  /// Stored with the request so lists can show them without a lookup, and
  /// so the rules can tell a mentor's request from a teacher's.
  final String educatorName;
  final Role educatorRole;

  /// School days requested: Saturdays and Sundays are not counted.
  int get schoolDays {
    var count = 0;
    var day = DateTime(startDate.year, startDate.month, startDate.day);
    final last = DateTime(endDate.year, endDate.month, endDate.day);
    while (!day.isAfter(last)) {
      if (day.weekday != DateTime.saturday && day.weekday != DateTime.sunday) {
        count++;
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return count;
  }

  factory LessonOffRequest.fromMap(Json m) => LessonOffRequest(
    id: m['id'] as String,
    educatorId: m['educatorId'] as String? ?? '',
    schoolId: m['schoolId'] as String? ?? '',
    startDate: parseDate(m['startDate'])!,
    endDate: parseDate(m['endDate'])!,
    reason: m['reason'] as String? ?? '',
    createdAt: parseDate(m['createdAt'])!,
    classIds: stringList(m['classIds']),
    status: enumByName(
      LessonOffStatus.values,
      m['status'],
      LessonOffStatus.pending,
    ),
    decidedBy: m['decidedBy'] as String?,
    decidedAt: parseDate(m['decidedAt']),
    educatorName: m['educatorName'] as String? ?? '',
    educatorRole: enumByName(Role.values, m['educatorRole'], Role.teacher),
  );

  Json toMap() => {
    'id': id,
    'educatorId': educatorId,
    'schoolId': schoolId,
    'startDate': startDate.toIso8601String(),
    'endDate': endDate.toIso8601String(),
    'reason': reason,
    'createdAt': createdAt.toIso8601String(),
    'classIds': classIds,
    'status': status.name,
    'decidedBy': decidedBy,
    'decidedAt': decidedAt?.toIso8601String(),
    'educatorName': educatorName,
    'educatorRole': educatorRole.name,
  };
}

/// A comment on a daily agenda, a weekly objective page or a school report.
class Comment {
  const Comment({
    required this.id,
    required this.target,
    required this.targetId,
    required this.authorId,
    required this.text,
    required this.createdAt,
    this.taggedEducatorIds = const [],
    this.authorName = '',
  });

  final String id;
  final CommentTarget target;

  /// Id of the thing commented on (class + date, objective week, or report).
  final String targetId;
  final String authorId;
  final String text;
  final DateTime createdAt;
  final List<String> taggedEducatorIds;

  /// Stored with the comment so a page can show it without a lookup.
  final String authorName;

  factory Comment.fromMap(Json m) => Comment(
    id: m['id'] as String,
    target: enumByName(
      CommentTarget.values,
      m['target'],
      CommentTarget.dailyAgenda,
    ),
    targetId: m['targetId'] as String? ?? '',
    authorId: m['authorId'] as String? ?? '',
    text: m['text'] as String? ?? '',
    createdAt: parseDate(m['createdAt'])!,
    taggedEducatorIds: stringList(m['taggedEducatorIds']),
    authorName: m['authorName'] as String? ?? '',
  );

  Json toMap() => {
    'id': id,
    'target': target.name,
    'targetId': targetId,
    'authorId': authorId,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'taggedEducatorIds': taggedEducatorIds,
    'authorName': authorName,
  };
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.recipientId,
    required this.title,
    required this.body,
    required this.createdAt,
    this.senderId,
    this.link,
    this.read = false,
  });

  final String id;
  final String recipientId;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? senderId;

  /// In-app route to open, e.g. the agenda page the reader was tagged on.
  final String? link;
  final bool read;

  factory AppNotification.fromMap(Json m) => AppNotification(
    id: m['id'] as String,
    recipientId: m['recipientId'] as String? ?? '',
    title: m['title'] as String? ?? '',
    body: m['body'] as String? ?? '',
    createdAt: parseDate(m['createdAt'])!,
    senderId: m['senderId'] as String?,
    link: m['link'] as String?,
    read: m['read'] as bool? ?? false,
  );

  Json toMap() => {
    'id': id,
    'recipientId': recipientId,
    'title': title,
    'body': body,
    'createdAt': createdAt.toIso8601String(),
    'senderId': senderId,
    'link': link,
    'read': read,
  };
}

/// A teacher's weekly note on how one student is progressing.
/// One note per student per week; saving again replaces it.
class ProgressNote {
  const ProgressNote({
    required this.id,
    required this.classId,
    required this.studentId,
    required this.week,
    required this.status,
    required this.remarks,
    required this.recordedBy,
    required this.recordedAt,
  });

  final String id;
  final String classId;
  final String studentId;
  final int week;
  final ProgressStatus status;
  final String remarks;
  final String recordedBy;
  final DateTime recordedAt;

  factory ProgressNote.fromMap(Json m) => ProgressNote(
    id: m['id'] as String,
    classId: m['classId'] as String? ?? '',
    studentId: m['studentId'] as String? ?? '',
    week: (m['week'] as num?)?.toInt() ?? 1,
    status: enumByName(
      ProgressStatus.values,
      m['status'],
      ProgressStatus.onTrack,
    ),
    remarks: m['remarks'] as String? ?? '',
    recordedBy: m['recordedBy'] as String? ?? '',
    recordedAt: parseDate(m['recordedAt']) ?? DateTime(1970),
  );

  Json toMap() => {
    'id': id,
    'classId': classId,
    'studentId': studentId,
    'week': week,
    'status': status.name,
    'remarks': remarks,
    'recordedBy': recordedBy,
    'recordedAt': recordedAt.toIso8601String(),
  };
}
