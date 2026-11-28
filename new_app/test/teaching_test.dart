import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:somasawa/data/doc_store.dart';
import 'package:somasawa/data/teaching_repository.dart';
import 'package:somasawa/domain/models/models.dart';

import 'support.dart';

SchoolClass classStarting(DateTime start, {int weeks = 6}) => SchoolClass(
  id: 'c',
  schoolId: 's',
  teacherId: 'e',
  year: start.year,
  term: 2,
  startDate: start,
  subject: Subject.literacy,
  session: ClassSession.morning,
  weeks: weeks,
);

DailyActivity activityOn(DateTime day) => DailyActivity(
  id: 'a',
  classId: 'c',
  groupId: 'g',
  date: day,
  text: 'Read aloud',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('class weeks', () {
    final c = classStarting(DateTime(2023, 7, 10)); // a Monday

    test('six weeks are generated from the start date', () {
      expect(c.weekStart(1), DateTime(2023, 7, 10));
      expect(c.weekEnd(1), DateTime(2023, 7, 16));
      expect(c.weekStart(6), DateTime(2023, 8, 14));
      expect(c.weekEnd(6), DateTime(2023, 8, 20));
    });

    test('weekOf maps days to weeks and rejects days outside', () {
      expect(c.weekOf(DateTime(2023, 7, 9)), isNull);
      expect(c.weekOf(DateTime(2023, 7, 10)), 1);
      expect(c.weekOf(DateTime(2023, 7, 16, 23, 59)), 1);
      expect(c.weekOf(DateTime(2023, 7, 17)), 2);
      expect(c.weekOf(DateTime(2023, 8, 20)), 6);
      expect(c.weekOf(DateTime(2023, 8, 21)), isNull);
      expect(c.copyWith(weeks: 7).weekOf(DateTime(2023, 8, 21)), 7);
    });

    test('week numbering survives a daylight-saving change', () {
      // Clocks change on 29 Oct 2023 in many zones; day maths must not slip.
      final d = classStarting(DateTime(2023, 10, 23));
      expect(d.weekOf(DateTime(2023, 10, 29)), 1);
      expect(d.weekOf(DateTime(2023, 10, 30)), 2);
    });
  });

  group('carry-over (which day an activity shows on)', () {
    final planned = DateTime(2023, 7, 13);

    test('unfinished and planned for the future stays on its planned day', () {
      expect(activityOn(planned).shownOn(DateTime(2023, 7, 11)), planned);
    });
    test('unfinished and due today shows today', () {
      expect(activityOn(planned).shownOn(DateTime(2023, 7, 13, 15)), planned);
    });
    test('unfinished from an earlier day is carried to today', () {
      final a = activityOn(planned);
      expect(a.shownOn(DateTime(2023, 7, 14, 9)), DateTime(2023, 7, 14));
      expect(a.shownOn(DateTime(2023, 7, 20)), DateTime(2023, 7, 20));
      expect(a.carriedOver(DateTime(2023, 7, 14)), isTrue);
      expect(a.carriedOver(DateTime(2023, 7, 13)), isFalse);
    });
    test('finished stays on the day it was finished', () {
      final done = activityOn(planned)
          .markDone(true, DateTime(2023, 7, 14, 10));
      expect(done.shownOn(DateTime(2023, 7, 14)), DateTime(2023, 7, 14));
      expect(done.shownOn(DateTime(2023, 8, 1)), DateTime(2023, 7, 14));
      expect(done.carriedOver(DateTime(2023, 8, 1)), isFalse);
    });
    test('un-ticking returns it to the carried-over rule', () {
      final undone = activityOn(planned)
          .markDone(true, DateTime(2023, 7, 14))
          .markDone(false, DateTime(2023, 7, 15));
      expect(undone.completedAt, isNull);
      expect(undone.shownOn(DateTime(2023, 7, 16)), DateTime(2023, 7, 16));
    });
  });

  test('a group shows from its first day until the day it is deleted', () {
    final g = StudentGroup(
      id: 'g',
      classId: 'c',
      name: 'Group #1',
      createdOn: DateTime(2023, 7, 11),
    );
    expect(g.visibleOn(DateTime(2023, 7, 10)), isFalse);
    expect(g.visibleOn(DateTime(2023, 7, 11)), isTrue);
    expect(g.visibleOn(DateTime(2023, 9, 1)), isTrue);
    final gone = g.copyWith(deletedOn: DateTime(2023, 7, 13));
    expect(gone.visibleOn(DateTime(2023, 7, 12)), isTrue);
    expect(gone.visibleOn(DateTime(2023, 7, 13)), isFalse);
  });

  group('LocalDocStore', () {
    test('writes survive a restart and filters apply', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = LocalDocStore(prefs);
      await a.put('things', '1', {'kind': 'x', 'n': 1});
      await a.put('things', '2', {'kind': 'y', 'n': 2});

      final b = LocalDocStore(prefs); // fresh instance, same storage
      expect((await b.watch('things').first).length, 2);
      final xs = await b.watch('things', where: {'kind': 'x'}).first;
      expect(xs.single['id'], '1');

      await b.delete('things', '1');
      expect(await b.watch('things', where: {'kind': 'x'}).first, isEmpty);
    });

    test('watch re-emits after a write', () async {
      SharedPreferences.setMockInitialValues({});
      final s = LocalDocStore(await SharedPreferences.getInstance());
      final seen = <int>[];
      final sub = s.watch('c').listen((l) => seen.add(l.length));
      await pumpEventQueue();
      await s.put('c', 'a', {});
      await pumpEventQueue();
      await s.put('other', 'z', {}); // a different collection: no emit
      await pumpEventQueue();
      await sub.cancel();
      expect(seen, [0, 1]);
    });

    test('ids are unique enough to make offline', () {
      expect({for (var i = 0; i < 1000; i++) newId()}.length, 1000);
    });
  });

  group('TeachingRepository', () {
    late LocalDocStore store;
    late TeachingRepository repo;
    const teacher = Educator(
      id: 'e1',
      username: 't',
      firstName: 'T',
      lastName: 'T',
      role: Role.teacher,
      schoolIds: ['s_a'],
    );

    setUp(() async {
      store = await testStore(await testBackend());
      repo = TeachingRepository(store);
    });

    Future<SchoolClass> makeClass({List<String> students = const []}) =>
        repo.createClass(
          teacher: teacher,
          year: 2023,
          term: 2,
          startDate: DateTime(2023, 7, 10, 14),
          subject: Subject.literacy,
          session: ClassSession.morning,
          levels: const ['Paragraph'],
          studentIds: students,
          termGoal: '  ',
        );

    test('a class belongs to the teacher and their school', () async {
      final c = await makeClass();
      expect(c.schoolId, 's_a');
      expect(c.startDate, DateTime(2023, 7, 10));
      expect(c.termGoal, isNull);
      expect((await repo.classesOf('e1').first).single.id, c.id);
      expect(await repo.classesOf('someone-else').first, isEmpty);
    });

    test('an educator with no school cannot hold a class', () {
      const coordinator = Educator(
        id: 'c',
        username: 'c',
        firstName: 'C',
        lastName: 'C',
        role: Role.programCoordinator,
      );
      expect(
        repo.createClass(
          teacher: coordinator,
          year: 2023,
          term: 1,
          startDate: DateTime(2023),
          subject: Subject.numeracy,
          session: ClassSession.afternoon,
          levels: const [],
        ),
        throwsStateError,
      );
    });

    test(
      'students are scoped to a school; typed names become profiles',
      () async {
        expect(
          (await repo.studentsOfSchool('s_a').first).map((s) => s.fullName),
          ['Jane Doe', 'John Smith'],
        );
        final s = await repo.createStudent(
          schoolId: 's_a',
          fullName: '  Jason   Acara Jr ',
        );
        expect(s.firstName, 'Jason');
        expect(s.lastName, 'Acara Jr');
        expect((await repo.studentsOfSchool('s_a').first).length, 3);
      },
    );

    test('objectives are listed by week', () async {
      final c = await makeClass();
      await repo.addObjective(classId: c.id, week: 2, text: 'Second');
      await repo.addObjective(classId: c.id, week: 1, text: ' First ');
      final list = await repo.objectivesOf(c.id).first;
      expect(list.map((o) => o.text), ['First', 'Second']);
      await repo.deleteObjective(list.first.id);
      expect((await repo.objectivesOf(c.id).first).single.text, 'Second');
    });

    test(
      'ticking an activity records when; deleting a group hides it later',
      () async {
        final c = await makeClass();
        final day = DateTime(2023, 7, 11);
        final g = await repo.addGroup(
          classId: c.id,
          name: 'Group #1',
          studentIds: const ['st1'],
          day: day,
        );
        final a = await repo.addActivity(
          classId: c.id,
          groupId: g.id,
          day: day,
          text: 'Read',
        );
        await repo.setActivityDone(a, true, DateTime(2023, 7, 12, 9));
        final saved = (await repo.activitiesOf(c.id).first).single;
        expect(saved.done, isTrue);
        expect(saved.shownOn(DateTime(2023, 7, 20)), DateTime(2023, 7, 12));

        await repo.deleteGroup(g, DateTime(2023, 7, 13));
        final after = (await repo.groupsOf(c.id).first).single;
        expect(after.visibleOn(day), isTrue);
        expect(after.visibleOn(DateTime(2023, 7, 13)), isFalse);
      },
    );

    test('attendance covers the whole class and can be corrected', () async {
      final c = await makeClass(students: ['st1', 'st2']);
      final day = DateTime(2023, 7, 11);
      Future<Map<String, AttendanceStatus>> read() async => {
        for (final a in await repo.attendanceOf(c.id).first)
          a.studentId: a.status,
      };
      await repo.recordAttendance(
        schoolClass: c,
        day: day,
        presentStudentIds: {'st1'},
        recordedBy: 'e1',
        now: day,
      );
      expect(await read(), {
        'st1': AttendanceStatus.present,
        'st2': AttendanceStatus.absent,
      });

      await repo.recordAttendance(
        schoolClass: c,
        day: day,
        presentStudentIds: {'st1', 'st2'},
        recordedBy: 'e1',
        now: day,
      );
      final again = await read();
      expect(again.length, 2, reason: 'same day replaces, never duplicates');
      expect(again['st2'], AttendanceStatus.present);
    });
  });
}
