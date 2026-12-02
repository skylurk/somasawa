import '../domain/models/models.dart';
import 'doc_store.dart';

/// Reads and writes for classes, students, objectives, the daily agenda and
/// attendance. All rules live here or in the models, so they hold whichever
/// [DocStore] is underneath.
class TeachingRepository {
  TeachingRepository(this._store);
  final DocStore _store;

  // ---- reads ---------------------------------------------------------------

  Stream<List<SchoolClass>> classesOf(String teacherId) => _store
      .watch(Col.classes, where: {'teacherId': teacherId})
      .map(
        (docs) =>
            docs.map(SchoolClass.fromMap).toList()
              ..sort((a, b) => b.startDate.compareTo(a.startDate)),
      );

  Stream<List<Student>> studentsOfSchool(String schoolId) => _store
      .watch(Col.students, where: {'schoolId': schoolId})
      .map(
        (docs) => docs.map(Student.fromMap).where((s) => s.active).toList()
          ..sort(
            (a, b) =>
                a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
          ),
      );

  Stream<List<StudentGroup>> groupsOf(String classId) => _store
      .watch(Col.groups, where: {'classId': classId})
      .map(
        (docs) => docs.map(StudentGroup.fromMap).toList()
          ..sort((a, b) {
            final c = a.createdOn.compareTo(b.createdOn);
            return c != 0 ? c : a.name.compareTo(b.name);
          }),
      );

  Stream<List<WeeklyObjective>> objectivesOf(String classId) => _store
      .watch(Col.objectives, where: {'classId': classId})
      .map(
        (docs) => docs.map(WeeklyObjective.fromMap).toList()
          ..sort((a, b) {
            final c = a.week.compareTo(b.week);
            return c != 0 ? c : a.order.compareTo(b.order);
          }),
      );

  Stream<List<DailyActivity>> activitiesOf(String classId) => _store
      .watch(Col.activities, where: {'classId': classId})
      .map(
        (docs) =>
            docs.map(DailyActivity.fromMap).toList()
              ..sort((a, b) => a.id.compareTo(b.id)),
      );

  Stream<List<StudentAttendance>> attendanceOf(String classId) => _store
      .watch(Col.studentAttendance, where: {'classId': classId})
      .map((docs) => docs.map(StudentAttendance.fromMap).toList());

  // ---- classes -------------------------------------------------------------

  Future<SchoolClass> createClass({
    required Educator teacher,
    required int year,
    required int term,
    required DateTime startDate,
    required Subject subject,
    required ClassSession session,
    required List<String> levels,
    List<String> studentIds = const [],
    String? termGoal,
  }) async {
    if (teacher.schoolIds.isEmpty) {
      throw StateError('A class needs a school; this educator has none.');
    }
    final c = SchoolClass(
      id: newId(),
      schoolId: teacher.schoolIds.first,
      teacherId: teacher.id,
      year: year,
      term: term,
      startDate: dateOnly(startDate),
      subject: subject,
      session: session,
      levels: levels,
      studentIds: studentIds,
      termGoal: (termGoal ?? '').trim().isEmpty ? null : termGoal!.trim(),
    );
    await _store.put(Col.classes, c.id, c.toMap());
    return c;
  }

  Future<void> saveClass(SchoolClass c) =>
      _store.put(Col.classes, c.id, c.toMap());

  // ---- students ------------------------------------------------------------

  /// Creates a profile from a typed full name ("Add: Jason Acara").
  Future<Student> createStudent({
    required String schoolId,
    required String fullName,
  }) async {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final s = Student(
      id: newId(),
      schoolId: schoolId,
      firstName: parts.first,
      lastName: parts.skip(1).join(' '),
    );
    await _store.put(Col.students, s.id, s.toMap());
    return s;
  }

  // ---- objectives ----------------------------------------------------------

  Future<WeeklyObjective> addObjective({
    required String classId,
    required int week,
    required String text,
  }) async {
    final o = WeeklyObjective(
      id: newId(),
      classId: classId,
      week: week,
      text: text.trim(),
      order: DateTime.now().millisecondsSinceEpoch,
    );
    await _store.put(Col.objectives, o.id, o.toMap());
    return o;
  }

  Future<void> saveObjective(WeeklyObjective o) =>
      _store.put(Col.objectives, o.id, o.toMap());

  Future<void> deleteObjective(String id) => _store.delete(Col.objectives, id);

  // ---- groups and activities -----------------------------------------------

  Future<StudentGroup> addGroup({
    required String classId,
    required String name,
    required List<String> studentIds,
    required DateTime day,
  }) async {
    final g = StudentGroup(
      id: newId(),
      classId: classId,
      name: name.trim(),
      createdOn: dateOnly(day),
      studentIds: studentIds,
    );
    await _store.put(Col.groups, g.id, g.toMap());
    return g;
  }

  Future<void> saveGroup(StudentGroup g) =>
      _store.put(Col.groups, g.id, g.toMap());

  /// Hides the group from [day] on. Earlier days keep showing it.
  Future<void> deleteGroup(StudentGroup g, DateTime day) =>
      saveGroup(g.copyWith(deletedOn: dateOnly(day)));

  Future<DailyActivity> addActivity({
    required String classId,
    required String groupId,
    required DateTime day,
    required String text,
    String? objectiveId,
  }) async {
    final a = DailyActivity(
      id: newId(),
      classId: classId,
      groupId: groupId,
      date: dateOnly(day),
      text: text.trim(),
      objectiveId: objectiveId,
    );
    await _store.put(Col.activities, a.id, a.toMap());
    return a;
  }

  Future<void> saveActivity(DailyActivity a) =>
      _store.put(Col.activities, a.id, a.toMap());

  Future<void> setActivityDone(DailyActivity a, bool done, DateTime now) =>
      saveActivity(a.markDone(done, now));

  Future<void> deleteActivity(String id) => _store.delete(Col.activities, id);

  // ---- attendance ----------------------------------------------------------

  static String attendanceId(String classId, DateTime day, String studentId) {
    final d = dateOnly(day);
    return '${classId}_${d.year}-${d.month}-${d.day}_$studentId';
  }

  /// Records the whole class for [day]. Saving again replaces the earlier
  /// record, so attendance can be corrected.
  Future<void> recordAttendance({
    required SchoolClass schoolClass,
    required DateTime day,
    required Set<String> presentStudentIds,
    required String recordedBy,
    required DateTime now,
  }) {
    final docs = <String, Json>{};
    for (final sid in schoolClass.studentIds) {
      final id = attendanceId(schoolClass.id, day, sid);
      docs[id] = StudentAttendance(
        id: id,
        classId: schoolClass.id,
        studentId: sid,
        date: dateOnly(day),
        status: presentStudentIds.contains(sid)
            ? AttendanceStatus.present
            : AttendanceStatus.absent,
        recordedBy: recordedBy,
        recordedAt: now,
      ).toMap();
    }
    return _store.putAll(Col.studentAttendance, docs);
  }

  // ---- teacher hours -------------------------------------------------------

  static String _dayKey(DateTime day) {
    final d = dateOnly(day);
    return '${d.year}-${d.month}-${d.day}';
  }

  Stream<List<TeacherAttendance>> hoursOf(String educatorId) => _store
      .watch(Col.teacherAttendance, where: {'educatorId': educatorId})
      .map((docs) => docs.map(TeacherAttendance.fromMap).toList());

  /// One record per educator, class and day. Clocking in twice keeps the
  /// first time.
  Future<void> clockIn({
    required String educatorId,
    required String classId,
    required DateTime now,
    TeacherAttendance? existing,
  }) {
    if (existing?.clockIn != null) return Future.value();
    final id = '${classId}_${_dayKey(now)}_$educatorId';
    return _store.put(
      Col.teacherAttendance,
      id,
      TeacherAttendance(
        id: id,
        educatorId: educatorId,
        classId: classId,
        date: dateOnly(now),
        clockIn: now,
      ).toMap(),
    );
  }

  Future<void> clockOut(TeacherAttendance record, DateTime now) => _store.put(
    Col.teacherAttendance,
    record.id,
    TeacherAttendance(
      id: record.id,
      educatorId: record.educatorId,
      classId: record.classId,
      date: record.date,
      clockIn: record.clockIn,
      clockOut: now,
      latitude: record.latitude,
      longitude: record.longitude,
    ).toMap(),
  );

  // ---- lesson off ----------------------------------------------------------

  Stream<List<LessonOffRequest>> lessonOffOf(String educatorId) => _store
      .watch(Col.lessonOff, where: {'educatorId': educatorId})
      .map(
        (docs) =>
            docs.map(LessonOffRequest.fromMap).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  Future<LessonOffRequest> applyLessonOff({
    required Educator educator,
    required DateTime start,
    required DateTime end,
    required String reason,
    required List<String> classIds,
    required DateTime now,
  }) async {
    if (dateOnly(end).isBefore(dateOnly(start))) {
      throw ArgumentError('The end date is before the start date.');
    }
    if (reason.trim().isEmpty) throw ArgumentError('A reason is required.');
    final r = LessonOffRequest(
      id: newId(),
      educatorId: educator.id,
      schoolId: educator.schoolIds.isEmpty ? '' : educator.schoolIds.first,
      startDate: dateOnly(start),
      endDate: dateOnly(end),
      reason: reason.trim(),
      createdAt: now,
      classIds: classIds,
      educatorName: educator.fullName,
      educatorRole: educator.role,
    );
    await _store.put(Col.lessonOff, r.id, r.toMap());
    return r;
  }

  // ---- assessments and progress --------------------------------------------

  Stream<List<Assessment>> assessmentsOf(String classId) => _store
      .watch(Col.assessments, where: {'classId': classId})
      .map((docs) => docs.map(Assessment.fromMap).toList());

  /// One baseline and one endline per student per class; saving replaces.
  Future<void> saveAssessment({
    required SchoolClass schoolClass,
    required String studentId,
    required AssessmentKind kind,
    required String level,
    required String recordedBy,
    required DateTime now,
  }) {
    if (!schoolClass.subject.levels.contains(level)) {
      throw ArgumentError(
        '"$level" is not a ${schoolClass.subject.label} level.',
      );
    }
    final id = '${schoolClass.id}_${studentId}_${kind.name}';
    return _store.put(
      Col.assessments,
      id,
      Assessment(
        id: id,
        studentId: studentId,
        classId: schoolClass.id,
        subject: schoolClass.subject,
        kind: kind,
        level: level,
        date: dateOnly(now),
        recordedBy: recordedBy,
      ).toMap(),
    );
  }

  Stream<List<ProgressNote>> progressNotesOf(String classId) => _store
      .watch(Col.progressNotes, where: {'classId': classId})
      .map((docs) => docs.map(ProgressNote.fromMap).toList());

  Future<void> saveProgressNote({
    required String classId,
    required String studentId,
    required int week,
    required ProgressStatus status,
    required String remarks,
    required String recordedBy,
    required DateTime now,
  }) {
    final id = '${classId}_${studentId}_w$week';
    return _store.put(
      Col.progressNotes,
      id,
      ProgressNote(
        id: id,
        classId: classId,
        studentId: studentId,
        week: week,
        status: status,
        remarks: remarks.trim(),
        recordedBy: recordedBy,
        recordedAt: now,
      ).toMap(),
    );
  }

  // ---- comments and notifications ------------------------------------------

  static String agendaTargetId(String classId, DateTime day) =>
      '${classId}_${_dayKey(day)}';
  static String weekTargetId(String classId, int week) => '${classId}_w$week';

  /// [classId] is part of the query because the security rules decide who
  /// may read a comment from the class it belongs to.
  Stream<List<Comment>> commentsOn(String classId, String targetId) => _store
      .watch(Col.comments, where: {'classId': classId, 'targetId': targetId})
      .map(
        (docs) =>
            docs.map(Comment.fromMap).toList()
              ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
      );

  /// Saves the comment and notifies everyone tagged plus [pageOwnerId]
  /// (the teacher whose page it is), never the author.
  Future<Comment> addComment({
    required CommentTarget target,
    required String classId,
    required String targetId,
    required Educator author,
    required String text,
    required List<String> taggedEducatorIds,
    required String pageOwnerId,
    required String pageLabel,
    required String link,
    required DateTime now,
  }) async {
    final c = Comment(
      id: newId(),
      target: target,
      targetId: targetId,
      authorId: author.id,
      text: text.trim(),
      createdAt: now,
      taggedEducatorIds: taggedEducatorIds,
      authorName: author.fullName,
    );
    await _store.put(Col.comments, c.id, {...c.toMap(), 'classId': classId});
    final recipients = {...taggedEducatorIds, pageOwnerId}..remove(author.id);
    if (recipients.isNotEmpty) {
      await _store.putAll(Col.notifications, {
        for (final r in recipients)
          newId(): AppNotification(
            id: '',
            recipientId: r,
            senderId: author.id,
            title: taggedEducatorIds.contains(r)
                ? '${author.fullName} tagged you on $pageLabel'
                : '${author.fullName} commented on your $pageLabel',
            body: c.text,
            createdAt: now,
            link: link,
          ).toMap(),
      });
    }
    return c;
  }

  Future<void> deleteComment(String id) => _store.delete(Col.comments, id);

  Stream<List<AppNotification>> notificationsOf(String recipientId) => _store
      .watch(Col.notifications, where: {'recipientId': recipientId})
      .map(
        (docs) =>
            docs.map(AppNotification.fromMap).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  Future<void> markRead(List<AppNotification> items) =>
      _store.putAll(Col.notifications, {
        for (final n in items.where((n) => !n.read))
          n.id: {...n.toMap(), 'read': true},
      });

  // ---- session observation and coaching (MLE tools T1 and T6) --------------

  /// A teacher's observations, newest first. Supervisors must name the
  /// school too, so the security rules can see they are allowed.
  Stream<List<Observation>> observationsOf(
    String teacherId, {
    String? schoolId,
  }) => _store
      .watch(
        Col.observations,
        where: {'teacherId': teacherId, 'schoolId': ?schoolId},
      )
      .map(
        (docs) =>
            docs.map(Observation.new).toList()
              ..sort((a, b) => b.date.compareTo(a.date)),
      );

  /// One observation per teacher per day; saving again that day replaces
  /// it. The teacher is told a record about them was submitted.
  static String observationId(String teacherId, DateTime day) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'obs_${teacherId}_${day.year}${two(day.month)}${two(day.day)}';
  }

  Future<void> saveObservation(
    Json data, {
    required Educator observer,
    required DateTime now,
  }) async {
    final id = data['id'] as String;
    await _store.put(Col.observations, id, data);
    await _store.put(
      Col.notifications,
      newId(),
      AppNotification(
        id: '',
        recipientId: data['teacherId'] as String,
        senderId: observer.id,
        title: '${observer.fullName} recorded a lesson observation',
        body: 'See the feedback and agreed actions in your profile.',
        createdAt: now,
        link: '/home/profile/coaching/$id',
      ).toMap(),
    );
  }

  // ---- supervisors ---------------------------------------------------------

  /// Every class of a school that is not archived, newest first.
  Stream<List<SchoolClass>> classesOfSchool(String schoolId) => _store
      .watch(Col.classes, where: {'schoolId': schoolId})
      .map(
        (docs) =>
            docs.map(SchoolClass.fromMap).where((c) => !c.archived).toList()
              ..sort((a, b) => b.startDate.compareTo(a.startDate)),
      );

  Stream<List<LessonOffRequest>> lessonOffOfSchool(String schoolId) => _store
      .watch(Col.lessonOff, where: {'schoolId': schoolId})
      .map(
        (docs) =>
            docs.map(LessonOffRequest.fromMap).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  /// Who may decide a lesson-off request: a supervisor of the school, never
  /// the person who asked, and only a coordinator for a mentor's request.
  static bool canDecide(Educator decider, LessonOffRequest r) =>
      decider.role.isSupervisor &&
      decider.id != r.educatorId &&
      decider.canSeeSchool(r.schoolId) &&
      (r.educatorRole != Role.mentor ||
          decider.role == Role.programCoordinator);

  Future<void> decideLessonOff({
    required LessonOffRequest request,
    required bool approve,
    required Educator decider,
    required DateTime now,
  }) {
    if (!canDecide(decider, request)) {
      throw StateError('This educator may not decide this request.');
    }
    final status = approve ? LessonOffStatus.approved : LessonOffStatus.denied;
    return _store
        .put(Col.lessonOff, request.id, {
          ...request.toMap(),
          'status': status.name,
          'decidedBy': decider.id,
          'decidedAt': now.toIso8601String(),
        })
        .then(
          (_) => _store.put(
            Col.notifications,
            newId(),
            AppNotification(
              id: '',
              recipientId: request.educatorId,
              senderId: decider.id,
              title: 'Your request for a lesson off is ${status.name}',
              body: '${decider.fullName} ${status.name} your request.',
              createdAt: now,
              link: '/home/lesson-off',
            ).toMap(),
          ),
        );
  }

  /// A message from a supervisor to chosen people (the teachers of schools).
  Future<void> sendNotification({
    required Educator sender,
    required List<String> recipientIds,
    required String subject,
    required String message,
    required DateTime now,
  }) {
    final ids = recipientIds.toSet()..remove(sender.id);
    if (ids.isEmpty) return Future.value();
    return _store.putAll(Col.notifications, {
      for (final r in ids)
        newId(): AppNotification(
          id: '',
          recipientId: r,
          senderId: sender.id,
          title: subject.trim(),
          body: message.trim(),
          createdAt: now,
        ).toMap(),
    });
  }

  /// Full student profile, as on "Create student profile".
  Future<Student> createStudentProfile({
    required String schoolId,
    required String firstName,
    required String lastName,
    DateTime? dateOfBirth,
    String? gender,
    int? grade,
  }) async {
    final s = Student(
      id: newId(),
      schoolId: schoolId,
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      dateOfBirth: dateOfBirth,
      gender: gender,
      grade: grade,
    );
    await _store.put(Col.students, s.id, s.toMap());
    return s;
  }
}
