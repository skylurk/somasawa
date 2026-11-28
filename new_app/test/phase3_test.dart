import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/data/doc_store.dart';
import 'package:somasawa/data/teaching_repository.dart';
import 'package:somasawa/domain/models/models.dart';

import 'app_flow_test.dart' show launch, logIn;
import 'phase2_test.dart' show seedClass, teacher, mentor, monday;
import 'support.dart';

const lead = Educator(
  id: 'e2',
  username: 't.lead',
  firstName: 'Leo',
  lastName: 'L',
  role: Role.leadTeacher,
  schoolIds: ['s_a'],
);
const coordinator = Educator(
  id: 'e4',
  username: 't.coord',
  firstName: 'Cora',
  lastName: 'C',
  role: Role.programCoordinator,
);
const otherSchoolMentor = Educator(
  id: 'm2',
  username: 'm2',
  firstName: 'M',
  lastName: 'Two',
  role: Role.mentor,
  schoolIds: ['s_b'],
);

const _shots = bool.fromEnvironment('SHOTS');

extension on WidgetTester {
  Future<void> tapKey(String key) => tapOn(find.byKey(Key(key)));

  Future<void> tapOn(Finder f) async {
    await ensureVisible(f);
    await pumpAndSettle();
    await tap(f);
    await pumpAndSettle();
  }

  Future<void> shot(String name) async {
    if (!_shots) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/$name.png'),
    );
  }
}

Finder rich(String text) => find.textContaining(text, findRichText: true);

LessonOffRequest requestBy(Educator e) => LessonOffRequest(
  id: 'r',
  educatorId: e.id,
  schoolId: 's_a',
  startDate: monday,
  endDate: monday,
  reason: 'x',
  createdAt: monday,
  educatorName: e.fullName,
  educatorRole: e.role,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('who may decide a lesson-off request', () {
    test('a supervisor of the school, but never the person who asked', () {
      expect(TeachingRepository.canDecide(lead, requestBy(teacher)), isTrue);
      expect(TeachingRepository.canDecide(mentor, requestBy(teacher)), isTrue);
      expect(TeachingRepository.canDecide(lead, requestBy(lead)), isFalse);
      expect(TeachingRepository.canDecide(teacher, requestBy(lead)), isFalse);
      expect(
        TeachingRepository.canDecide(otherSchoolMentor, requestBy(teacher)),
        isFalse,
      );
    });
    test("only a coordinator decides a mentor's request", () {
      expect(TeachingRepository.canDecide(lead, requestBy(mentor)), isFalse);
      expect(
        TeachingRepository.canDecide(coordinator, requestBy(mentor)),
        isTrue,
      );
    });
  });

  test('deciding records who and when, and tells the teacher', () async {
    final store = await testStore(await testBackend());
    final repo = TeachingRepository(store);
    final r = await repo.applyLessonOff(
      educator: teacher,
      start: monday,
      end: monday,
      reason: 'Visiting family',
      classIds: const [],
      now: monday,
    );
    expect(r.educatorName, 'Tessa T');
    expect(r.educatorRole, Role.teacher);
    expect(
      () => repo.decideLessonOff(
        request: r,
        approve: true,
        decider: teacher,
        now: monday,
      ),
      throwsStateError,
    );
    await repo.decideLessonOff(
      request: r,
      approve: true,
      decider: lead,
      now: monday,
    );
    final saved = (await repo.lessonOffOfSchool('s_a').first).single;
    expect(saved.status, LessonOffStatus.approved);
    expect(saved.decidedBy, 'e2');
    expect(saved.reason, 'Visiting family', reason: 'the request is untouched');
    final note = (await repo.notificationsOf('e1').first).single;
    expect(note.title, 'Your request for a lesson off is approved');
  });

  test(
    'a school notification reaches the chosen people, not the sender',
    () async {
      final store = await testStore(await testBackend());
      final repo = TeachingRepository(store);
      await repo.sendNotification(
        sender: lead,
        recipientIds: const ['e1', 'e2', 'e1'],
        subject: ' Staff meeting ',
        message: 'Friday 2pm',
        now: monday,
      );
      expect(await repo.notificationsOf('e2').first, isEmpty);
      final got = await repo.notificationsOf('e1').first;
      expect(got.single.title, 'Staff meeting');
    },
  );

  Future<void> seed(LocalDocStore store) async {
    await seedClass(store);
    await TeachingRepository(store).applyLessonOff(
      educator: teacher,
      start: DateTime(2026, 12, 4),
      end: DateTime(2026, 12, 7),
      reason: 'Visiting family',
      classIds: const [],
      now: monday,
    );
  }

  testWidgets('a lead teacher supervises their school', (tester) async {
    await tester.runAsync(loadAppFonts);
    late LocalDocStore store;
    await launch(
      tester,
      seed: (s) async {
        store = s;
        await seed(s);
      },
    );
    await logIn(tester, 't.lead');
    await tester.tapKey('home-admin');

    // ---- teacher lists and view mode ----
    await tester.tapKey('admin-Teacher lists');
    // Tessa and Nia teach at this school; the lead teacher is not listed.
    expect(rich('2 Teachers'), findsOneWidget);
    expect(find.text('Leo L'), findsNothing, reason: 'not yourself');
    await tester.shot('30_teacher_lists');
    await tester.tapOn(find.text('Tessa T'));
    expect(find.text('Current classes'), findsOneWidget);
    await tester.shot('31_teacher_profile');
    await tester.tapOn(find.text('Literacy (AM)'));

    expect(
      tester.widget<Text>(find.byKey(const Key('viewmode-title'))).data,
      'Tessa’s class',
    );
    expect(find.byKey(const Key('home-clock')), findsNothing);
    expect(find.byKey(const Key('home-profile')), findsNothing);
    expect(find.text('Request for lesson off'), findsNothing);
    await tester.shot('32_view_mode_home');

    await tester.tapKey('nav-curriculum');
    expect(find.byKey(const Key('class-title')), findsOneWidget);
    expect(find.byKey(const Key('term-goal-edit')), findsNothing);
    expect(find.byKey(const Key('edit-class')), findsNothing);
    expect(find.byKey(const Key('add-week')), findsNothing);
    await tester.tapKey('week-1');
    expect(find.text('Read a sample paragraph'), findsOneWidget);
    expect(find.byKey(const Key('add-objective')), findsNothing);
    expect(find.byTooltip('More'), findsNothing);

    await tester.tapKey('nav-agenda');
    expect(find.text('Take turns reading'), findsOneWidget);
    expect(find.byKey(const Key('agenda-add-group')), findsNothing);
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox)).onChanged,
      isNull,
      reason: 'a supervisor cannot tick the teacher\'s activities',
    );
    await tester.shot('33_view_mode_agenda');

    // Covering: the supervisor records attendance under their own name.
    await tester.tapKey('nav-home');
    await tester.tapKey('home-attendance');
    await tester.tapKey('attendance-confirm');
    await tester.tapKey('attendance-home');
    // Store reads use real timers, so they run outside the test's fake clock.
    final attendance = (await tester.runAsync(
      () => store.watch(Col.studentAttendance).first,
    ))!;
    expect(attendance, hasLength(2));
    expect(attendance.map((a) => a['recordedBy']).toSet(), {'e2'});
    expect(attendance.map((a) => a['status']).toSet(), {
      'present',
    }, reason: 'everyone is ticked by default');

    await tester.tapKey('viewmode-exit');
    expect(find.text('Teacher lists'), findsOneWidget);
    await tester.tapKey('nav-home'); // back to the first page of the tab
    expect(find.byKey(const Key('viewmode-title')), findsNothing);

    // ---- lesson-off approval ----
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Lesson-off requests');
    expect(find.text('Tessa T'), findsOneWidget);
    await tester.shot('34_lesson_off_requests');
    await tester.tapOn(find.text('Tessa T'));
    expect(
      find.text('2'),
      findsOneWidget,
      reason: 'Fri and Mon, not the weekend',
    );
    await tester.shot('35_request_detail');
    await tester.tapKey('request-approve');
    expect(find.text('Approved by Leo L'), findsOneWidget);
    expect(find.byKey(const Key('request-approve')), findsNothing);
    expect(find.byKey(const Key('request-deny')), findsOneWidget);
    await tester.tapOn(find.byTooltip('Back').first);
    expect(find.text('No pending requests.'), findsOneWidget);
    await tester.tapOn(find.text('Approved'));
    expect(find.text('Tessa T'), findsOneWidget);

    // ---- school report ----
    await tester.tapOn(find.byTooltip('Back').first);
    await tester.tapKey('admin-School report');
    expect(
      tester.widget<Text>(find.byKey(const Key('report-students'))).data,
      'Student (2)',
    );
    expect(rich('100% Avg attendance rate'), findsOneWidget);
    expect(rich('2 Lesson-off days approved'), findsOneWidget);
    await tester.shot('36_school_report');
    await tester.tapOn(find.text('Class'));
    expect(rich('Teacher Tessa T'), findsOneWidget);
    await tester.shot('37_school_report_classes');

    // ---- send a notification ----
    await tester.tapOn(find.byTooltip('Back').first);
    await tester.tapKey('admin-Send notification');
    await tester.tapKey('notify-send');
    expect(find.text('Please enter a Subject'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('notify-reach'))).data,
      'This will reach 2 teachers.',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('notify-subject')),
        matching: find.byType(TextField),
      ),
      'Staff meeting',
    );
    await tester.enterText(
      find.byKey(const Key('notify-message')),
      'Friday at 2pm',
    );
    await tester.pumpAndSettle();
    await tester.tapKey('notify-send');
    final notes = (await tester.runAsync(
      () => store.watch(Col.notifications).first,
    ))!.where((n) => n['title'] == 'Staff meeting').toList();
    expect(notes.map((n) => n['recipientId']).toSet(), {'e1', 'e6'});

    // ---- create a student ----
    await tester.tapKey('admin-Student lists');
    expect(rich('2 Students'), findsOneWidget);
    // Let the "Sent to 2 teachers" message clear; it floats over the
    // bottom of the page for a few seconds.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tapKey('students-create');
    await tester.tapKey('student-save');
    expect(find.text('Please enter a first name'), findsOneWidget);
    expect(find.text('Please select a Birthdate'), findsOneWidget);
    await tester.shot('38_create_student_errors');
  });

  testWidgets('a teacher has no way into the admin pages', (tester) async {
    await launch(tester, seed: seed);
    await logIn(tester, 't.teacher');
    expect(find.byKey(const Key('home-admin')), findsNothing);
  });

  testWidgets('a teacher reaches the school student list from the roster', (
    tester,
  ) async {
    await launch(tester, seed: seed);
    await logIn(tester, 't.teacher');
    await tester.tap(find.text('Student'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('roster-all')));
    await tester.tapKey('roster-all');
    expect(find.text('Student lists'), findsOneWidget);
    expect(find.byKey(const Key('students-count')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('students-create')));
    await tester.tapKey('students-create');
    expect(find.text('Create student profile'), findsWidgets);
    expect(find.byKey(const Key('student-save')), findsOneWidget);
  });
}
