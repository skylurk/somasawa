import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/domain/models/models.dart';

void main() {
  group('round trip through maps', () {
    test('Educator', () {
      const e = Educator(
        id: 'e1',
        username: 'jane.doe',
        firstName: 'Jane',
        lastName: 'Doe',
        role: Role.mentor,
        schoolIds: ['s1', 's2'],
        phone: '0700000000',
        mustChangePassword: true,
      );
      final back = Educator.fromMap(e.toMap());
      expect(back.toMap(), e.toMap());
      expect(back.role, Role.mentor);
      expect(back.fullName, 'Jane Doe');
    });

    test('SchoolClass', () {
      final c = SchoolClass(
        id: 'c',
        schoolId: 's',
        teacherId: 'e',
        year: 2023,
        term: 2,
        startDate: DateTime(2023, 7, 10),
        subject: Subject.literacy,
        session: ClassSession.morning,
        levels: const ['Word', 'Paragraph'],
      );
      expect(SchoolClass.fromMap(c.toMap()).toMap(), c.toMap());
      expect(c.title, 'TERM 2, 2023 - LITERACY (AM)');
      expect(c.weeks, 6);
    });

    test('DailyActivity, attendance, assessment, comment, notification', () {
      final d = DateTime(2024, 3, 4, 8);
      final activity = DailyActivity(
        id: 'a',
        classId: 'c',
        groupId: 'g',
        date: d,
        text: 'Read aloud',
      );
      expect(DailyActivity.fromMap(activity.toMap()).toMap(), activity.toMap());
      expect(activity.markDone(true, d).done, isTrue);

      final sa = StudentAttendance(
        id: 'x',
        classId: 'c',
        studentId: 's',
        date: d,
        status: AttendanceStatus.absent,
        recordedBy: 'e',
        recordedAt: d,
      );
      expect(StudentAttendance.fromMap(sa.toMap()).toMap(), sa.toMap());

      final ta = TeacherAttendance(
        id: 'y',
        educatorId: 'e',
        classId: 'c',
        date: d,
        clockIn: d,
      );
      expect(TeacherAttendance.fromMap(ta.toMap()).toMap(), ta.toMap());

      final as = Assessment(
        id: 'z',
        studentId: 's',
        classId: 'c',
        subject: Subject.numeracy,
        kind: AssessmentKind.baseline,
        level: 'Addition',
        date: d,
        recordedBy: 'e',
      );
      expect(Assessment.fromMap(as.toMap()).toMap(), as.toMap());

      final cm = Comment(
        id: 'k',
        target: CommentTarget.schoolReport,
        targetId: 'r',
        authorId: 'e',
        text: 'hi',
        createdAt: d,
        taggedEducatorIds: const ['e2'],
      );
      expect(Comment.fromMap(cm.toMap()).toMap(), cm.toMap());

      final n = AppNotification(
        id: 'n',
        recipientId: 'e',
        title: 't',
        body: 'b',
        createdAt: d,
      );
      expect(AppNotification.fromMap(n.toMap()).toMap(), n.toMap());
    });
  });

  test('unknown enum names fall back instead of crashing', () {
    final e = Educator.fromMap({'id': 'e', 'role': 'headmaster'});
    expect(e.role, Role.teacher);
  });

  test('roles: who is a supervisor and who sees which school', () {
    expect(Role.teacher.isSupervisor, isFalse);
    expect(Role.leadTeacher.isSupervisor, isTrue);
    expect(Role.mentor.isSupervisor, isTrue);
    expect(Role.programCoordinator.isSupervisor, isTrue);

    const teacher = Educator(
      id: 'e',
      username: 'u',
      firstName: 'A',
      lastName: 'B',
      role: Role.teacher,
      schoolIds: ['s1'],
    );
    const coordinator = Educator(
      id: 'c',
      username: 'c',
      firstName: 'C',
      lastName: 'D',
      role: Role.programCoordinator,
    );
    expect(teacher.canSeeSchool('s1'), isTrue);
    expect(teacher.canSeeSchool('s2'), isFalse);
    expect(coordinator.canSeeSchool('anything'), isTrue);
  });

  test('lesson-off day count skips Saturday and Sunday', () {
    LessonOffRequest req(DateTime a, DateTime b) => LessonOffRequest(
      id: 'r',
      educatorId: 'e',
      schoolId: 's',
      startDate: a,
      endDate: b,
      reason: 'x',
      createdAt: a,
    );
    // Mon 4 Mar 2024 to Thu 7 Mar 2024.
    expect(req(DateTime(2024, 3, 4), DateTime(2024, 3, 7)).schoolDays, 4);
    // Fri 8 Mar to Mon 11 Mar spans a weekend.
    expect(req(DateTime(2024, 3, 8), DateTime(2024, 3, 11)).schoolDays, 2);
    // A weekend only.
    expect(req(DateTime(2024, 3, 9), DateTime(2024, 3, 10)).schoolDays, 0);
  });

  test('each subject has five ordered levels', () {
    expect(Subject.literacy.levels.first, 'Beginner');
    expect(Subject.literacy.levels.last, 'Story');
    expect(Subject.numeracy.levels, hasLength(5));
  });
}
