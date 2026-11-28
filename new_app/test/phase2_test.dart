import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/data/doc_store.dart';
import 'package:somasawa/data/teaching_repository.dart';
import 'package:somasawa/domain/models/models.dart';
import 'package:somasawa/features/home/notifications_screen.dart';
import 'package:somasawa/features/student/student_profile_screen.dart';

import 'app_flow_test.dart' show launch, logIn;
import 'support.dart';

const teacher = Educator(
  id: 'e1',
  username: 't.teacher',
  firstName: 'Tessa',
  lastName: 'T',
  role: Role.teacher,
  schoolIds: ['s_a'],
);
const mentor = Educator(
  id: 'e3',
  username: 't.mentor',
  firstName: 'Mina',
  lastName: 'M',
  role: Role.mentor,
  schoolIds: ['s_a', 's_b'],
);

final monday = DateTime(2026, 11, 30, 10);

Future<SchoolClass> seedClass(LocalDocStore store) async {
  final repo = TeachingRepository(store);
  final c = await repo.createClass(
    teacher: teacher,
    year: 2026,
    term: 3,
    startDate: monday,
    subject: Subject.literacy,
    session: ClassSession.morning,
    levels: const ['Paragraph'],
    studentIds: const ['st1', 'st2'],
  );
  final o = await repo.addObjective(
    classId: c.id,
    week: 1,
    text: 'Read a sample paragraph',
  );
  final g = await repo.addGroup(
    classId: c.id,
    name: 'Group #1',
    studentIds: const ['st1'],
    day: monday,
  );
  final a = await repo.addActivity(
    classId: c.id,
    groupId: g.id,
    day: monday,
    text: 'Take turns reading',
    objectiveId: o.id,
  );
  await repo.setActivityDone(a, true, monday);
  return c;
}

const _shots = bool.fromEnvironment('SHOTS');

extension on WidgetTester {
  Future<void> shot(String name) async {
    if (!_shots) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/$name.png'),
    );
  }

  Future<void> tapKey(String key) => tapOn(find.byKey(Key(key)));

  Future<void> tapOn(Finder f) async {
    await ensureVisible(f);
    await pumpAndSettle();
    await tap(f);
    await pumpAndSettle();
  }
}

Finder rich(String text) => find.textContaining(text, findRichText: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('rules', () {
    late LocalDocStore store;
    late TeachingRepository repo;
    late SchoolClass c;

    setUp(() async {
      store = await testStore(await testBackend());
      repo = TeachingRepository(store);
      c = await seedClass(store);
    });

    test(
      'clocking in twice keeps the first time; clocking out adds the end',
      () async {
        await repo.clockIn(educatorId: 'e1', classId: c.id, now: monday);
        var rec = (await repo.hoursOf('e1').first).single;
        await repo.clockIn(
          educatorId: 'e1',
          classId: c.id,
          now: monday.add(const Duration(hours: 1)),
          existing: rec,
        );
        rec = (await repo.hoursOf('e1').first).single;
        expect(rec.clockIn, monday);
        await repo.clockOut(rec, monday.add(const Duration(hours: 2)));
        rec = (await repo.hoursOf('e1').first).single;
        expect(rec.clockIn, monday);
        expect(rec.clockOut, DateTime(2026, 11, 30, 12));
      },
    );

    test('lesson-off needs a reason and a sane range', () async {
      expect(
        () => repo.applyLessonOff(
          educator: teacher,
          start: monday,
          end: monday,
          reason: ' ',
          classIds: const [],
          now: monday,
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.applyLessonOff(
          educator: teacher,
          start: monday,
          end: monday.subtract(const Duration(days: 1)),
          reason: 'x',
          classIds: const [],
          now: monday,
        ),
        throwsArgumentError,
      );
      final r = await repo.applyLessonOff(
        educator: teacher,
        start: DateTime(2026, 12, 4), // Friday
        end: DateTime(2026, 12, 7), // Monday
        reason: 'Visiting family',
        classIds: [c.id],
        now: monday,
      );
      expect(r.status, LessonOffStatus.pending);
      expect(r.schoolDays, 2);
      expect((await repo.lessonOffOf('e1').first).single.id, r.id);
    });

    test(
      'an assessment must use a level of the class subject, and replaces',
      () async {
        Future<void> save(String level) => repo.saveAssessment(
          schoolClass: c,
          studentId: 'st1',
          kind: AssessmentKind.baseline,
          level: level,
          recordedBy: 'e1',
          now: monday,
        );
        expect(() => save('Addition'), throwsArgumentError);
        await save('Letter');
        await save('Word');
        final all = await repo.assessmentsOf(c.id).first;
        expect(all.single.level, 'Word');
      },
    );

    test('one progress note per student per week', () async {
      Future<void> save(ProgressStatus s) => repo.saveProgressNote(
        classId: c.id,
        studentId: 'st1',
        week: 1,
        status: s,
        remarks: ' ok ',
        recordedBy: 'e1',
        now: monday,
      );
      await save(ProgressStatus.behind);
      await save(ProgressStatus.onTrack);
      final n = (await repo.progressNotesOf(c.id).first).single;
      expect(n.status, ProgressStatus.onTrack);
      expect(n.remarks, 'ok');
    });

    test(
      'comments notify the tagged and the page owner, never the author',
      () async {
        Future<void> comment(Educator author, List<String> tagged) =>
            repo.addComment(
              target: CommentTarget.dailyAgenda,
              classId: c.id,
              targetId: TeachingRepository.agendaTargetId(c.id, monday),
              author: author,
              text: 'Hello',
              taggedEducatorIds: tagged,
              pageOwnerId: 'e1',
              pageLabel: 'Daily Agenda on NOV 30',
              link: '/agenda',
              now: monday,
            );

        // The teacher comments on their own page and tags the mentor.
        await comment(teacher, ['e3']);
        expect(await repo.notificationsOf('e1').first, isEmpty);
        final forMentor = await repo.notificationsOf('e3').first;
        expect(
          forMentor.single.title,
          'Tessa T tagged you on Daily Agenda on NOV 30',
        );
        expect(forMentor.single.read, isFalse);

        // The mentor replies without tagging: the owner hears about it.
        await comment(mentor, const []);
        final forTeacher = await repo.notificationsOf('e1').first;
        expect(
          forTeacher.single.title,
          'Mina M commented on your Daily Agenda on NOV 30',
        );
        expect((await repo.notificationsOf('e3').first).length, 1);

        await repo.markRead(forMentor);
        expect((await repo.notificationsOf('e3').first).single.read, isTrue);
        expect(
          (await repo
                  .commentsOn(
                    c.id,
                    TeachingRepository.agendaTargetId(c.id, monday),
                  )
                  .first)
              .map((x) => x.authorName),
          ['Tessa T', 'Mina M'],
        );
      },
    );
  });

  test(
    'contact details can be updated and colleagues exclude yourself',
    () async {
      final b = await testBackend();
      final me = await b.signIn(username: 't.teacher', password: testPassword);
      final updated = await b.updateContact(phone: '0700 000 000');
      expect(updated.phone, '0700 000 000');
      expect(updated.email, isNull);
      expect((await b.updateContact(email: 'a@b.c')).phone, '0700 000 000');
      final others = await b.colleaguesOf(me);
      expect(others.any((e) => e.id == me.id), isFalse);
      expect(
        others.any((e) => e.username == 't.gone'),
        isFalse,
        reason: 'inactive accounts cannot be tagged',
      );
    },
  );

  test('small helpers', () {
    final now = DateTime(2026, 11, 30);
    expect(ageLabel(DateTime(2026, 11, 30, 8), now), 'Today');
    expect(ageLabel(DateTime(2026, 11, 26), now), '4d');
    expect(ageLabel(DateTime(2026, 11, 20), now), '1w');
    expect(ageLabel(DateTime(2026, 10, 1), now), '2mo');
    expect(ageOn(DateTime(2010, 11, 30), now), 16);
    expect(ageOn(DateTime(2010, 12, 1), now), 15);
    expect(ageOn(null, now), isNull);
  });

  testWidgets(
    'hours, lesson off, student records, comments and notifications',
    (tester) async {
      await tester.runAsync(loadAppFonts);
      await launch(tester, seed: seedClass);
      await logIn(tester, 't.teacher');

      // ---- clock in and out ----
      expect(find.text('You have not clocked in yet.'), findsOneWidget);
      await tester.tapKey('home-clock');
      expect(find.text('Successfully clocked in'), findsOneWidget);
      await tester.tapKey('success-done');
      expect(rich('Clocked in at 10:00 AM'), findsOneWidget);
      await tester.tapKey('home-clock');
      expect(find.text('Successfully clocked out'), findsOneWidget);
      await tester.tapKey('success-done');
      expect(rich('Clocked out at 10:00 AM'), findsOneWidget);
      await tester.shot('20_home_hours');
      expect(find.byKey(const Key('home-clock')), findsNothing);

      // ---- lesson off ----
      await tester.tapOn(find.text('Apply for a lesson off'));
      await tester.tapKey('lessonoff-submit');
      expect(find.text('Please select a Date'), findsOneWidget);
      expect(
        find.text('Please enter a reason for applying a lesson off'),
        findsOneWidget,
      );
      await tester.shot('21_lessonoff_errors');
      await tester.tapKey('lessonoff-date');
      await tester.tap(find.text('30').first); // today, as start
      await tester.pumpAndSettle();
      await tester.tap(find.text('30').first); // and as end
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('November 30, 2026'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('lessonoff-notes')),
        'Visiting family',
      );
      await tester.pumpAndSettle();
      await tester.tapKey('lessonoff-submit');
      expect(find.text('1 school day'), findsOneWidget);
      await tester.tapKey('success-done');
      expect(rich('1 reports this month'), findsOneWidget);

      // ---- student profile ----
      await tester.tapKey('nav-student');
      await tester.tapOn(find.text('Jane Doe'));
      expect(find.text('0/0 Days presented'), findsOneWidget);
      expect(find.text('None completed'), findsOneWidget);
      expect(find.text('1/1 Objectives completed'), findsOneWidget);
      await tester.shot('22_student_profile');

      await tester.tapKey('profile-assessments');
      expect(
        find.textContaining('baseline level has not been assessed yet'),
        findsOneWidget,
      );
      await tester.tapKey('assess-baseline');
      await tester.tapOn(find.text('Word'));
      expect(
        tester
            .widget<Text>(find.byKey(const Key('assess-baseline-level')))
            .data,
        'WORD',
      );
      expect(find.text('60%'), findsOneWidget); // third of five levels
      await tester.shot('23_assessments');
      await tester.tapOn(find.byTooltip('Back'));
      expect(find.text('Baseline: Word'), findsOneWidget);

      await tester.tapKey('profile-progress');
      expect(find.text('1/1 Completed'), findsOneWidget);
      await tester.tapKey('progress-add-1');
      await tester.tapKey('progress-submit'); // nothing chosen yet
      expect(find.text('Please select a Progress'), findsOneWidget);
      await tester.tapKey('progress-status');
      await tester.tap(find.text('Behind').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('progress-remarks')),
        'Needs reading practice',
      );
      await tester.tapKey('progress-submit');
      expect(
        tester.widget<Text>(find.byKey(const Key('progress-status-1'))).data,
        'Behind',
      );
      expect(find.text('Needs reading practice'), findsOneWidget);
      await tester.shot('24_progress');

      // ---- comment and tag the mentor ----
      await tester.tapKey('nav-agenda');
      await tester.tapKey('comment-tag-dailyAgenda');
      await tester.tapOn(find.text('Mina M (Mentor)'));
      final input = find.byKey(const Key('comment-input-dailyAgenda'));
      await tester.ensureVisible(input);
      expect(tester.widget<TextField>(input).controller!.text, '@Mina M ');
      await tester.enterText(input, '@Mina M please review');
      await tester.pumpAndSettle();
      await tester.tapKey('comment-send-dailyAgenda');
      expect(find.text('@Mina M please review'), findsOneWidget);
      expect(find.text('  (ME)'), findsOneWidget);
      await tester.shot('25_agenda_comment');

      // ---- archive and restore the class ----
      await tester.tapKey('nav-curriculum');
      await tester.tapKey('edit-class');
      await tester.tapKey('archive-class');
      await tester.tapKey('archive-confirm');
      expect(find.text('No class'), findsOneWidget);
      expect(find.text('Past classes'), findsOneWidget);
      await tester.shot('26_past_classes');
      await tester.tapOn(find.text('Restore'));
      expect(find.byKey(const Key('class-title')), findsOneWidget);
      expect(find.text('Past classes'), findsNothing);

      // ---- the mentor sees the notification ----
      await tester.tapKey('nav-home');
      await tester.tapKey('home-profile');
      await tester.tapKey('profile-logout');
      await logIn(tester, 't.mentor');
      expect(
        find.text('1'),
        findsOneWidget,
        reason: 'unread badge on the bell',
      );
      await tester.tapKey('home-notifications');
      expect(find.text('New'), findsOneWidget);
      expect(
        find.text('Tessa T tagged you on Daily Agenda on NOV 30'),
        findsOneWidget,
      );
      await tester.shot('27_notifications');
      await tester.tapOn(find.byTooltip('Back'));
      expect(
        find.text('1'),
        findsNothing,
        reason: 'opening the list marks read',
      );
    },
  );
}
