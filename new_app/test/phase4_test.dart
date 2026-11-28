import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/data/auth_repository.dart';
import 'package:somasawa/domain/models/models.dart';
import 'package:somasawa/router.dart';

import 'app_flow_test.dart' show launch, logIn;
import 'support.dart';

const _shots = bool.fromEnvironment('SHOTS');

extension on WidgetTester {
  Future<void> tapKey(String key) => tapOn(find.byKey(Key(key)));

  Future<void> tapOn(Finder f) async {
    await ensureVisible(f);
    await pumpAndSettle();
    await tap(f);
    await pumpAndSettle();
  }

  Future<void> type(String key, String text) async {
    final field = find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(TextField),
    );
    await ensureVisible(field);
    await enterText(field, text);
    await pumpAndSettle();
  }

  Future<void> choose(String key, String option) async {
    await tapKey(key);
    await tap(find.text(option).last);
    await pumpAndSettle();
  }

  /// Lets a floating message clear so it does not cover the buttons.
  Future<void> clearMessage() async {
    await pump(const Duration(seconds: 5));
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

void main() {
  setUpAll(loadAppFonts);

  group('the directory behind the coordinator pages', () {
    test('a created account logs in and must choose a password', () async {
      final backend = await testBackend();
      final made = await backend.createEducator(
        const Educator(
          id: '',
          username: 'New.Mentor',
          firstName: 'New',
          lastName: 'Mentor',
          role: Role.mentor,
          schoolIds: ['s_a', 's_b'],
        ),
        password: 'temporary-1',
      );
      expect(made.id, isNotEmpty);
      expect(made.username, 'new.mentor');
      final signedIn = await backend.signIn(
        username: 'new.mentor',
        password: 'temporary-1',
      );
      expect(signedIn.mustChangePassword, isTrue);
      expect(signedIn.schoolIds, ['s_a', 's_b']);
    });

    test('usernames are unique and passwords have a minimum', () async {
      final backend = await testBackend();
      const draft = Educator(
        id: '',
        username: 't.teacher',
        firstName: 'A',
        lastName: 'B',
        role: Role.teacher,
        schoolIds: ['s_a'],
      );
      await expectLater(
        backend.createEducator(draft, password: 'temporary-1'),
        throwsA(
          isA<AdminException>().having(
            (e) => e.failure,
            'failure',
            AdminFailure.usernameTaken,
          ),
        ),
      );
      await expectLater(
        backend.createEducator(
          const Educator(
            id: '',
            username: 'fresh',
            firstName: 'A',
            lastName: 'B',
            role: Role.teacher,
            schoolIds: ['s_a'],
          ),
          password: 'short',
        ),
        throwsA(isA<AdminException>()),
      );
    });

    test('an inactivated account cannot log in until activated', () async {
      final backend = await testBackend();
      final tessa = (await backend.allEducators()).firstWhere(
        (e) => e.username == 't.teacher',
      );
      await backend.updateEducator(tessa.copyWith(active: false));
      await expectLater(
        backend.signIn(username: 't.teacher', password: testPassword),
        throwsA(
          isA<AuthException>().having(
            (e) => e.failure,
            'failure',
            AuthFailure.inactiveAccount,
          ),
        ),
      );
      await backend.updateEducator(tessa.copyWith(active: true));
      expect(
        (await backend.signIn(
          username: 't.teacher',
          password: testPassword,
        )).id,
        tessa.id,
      );
    });

    test('an inactivated school leaves everyone\'s school list', () async {
      final backend = await testBackend();
      final okore = (await backend.allSchools()).firstWhere(
        (s) => s.name == 'Okore',
      );
      await backend.saveSchool(okore.copyWith(active: false));
      final mina = (await backend.allEducators()).firstWhere(
        (e) => e.username == 't.mentor',
      );
      expect((await backend.schoolsFor(mina)).map((s) => s.name), ['Kodiaga']);
      expect((await backend.allSchools()).length, 3, reason: 'never deleted');
    });

    test('each position is tied to the right number of schools', () {
      expect(schoolAssignmentError(Role.teacher, const []), isNotNull);
      expect(schoolAssignmentError(Role.teacher, const ['a']), isNull);
      expect(
        schoolAssignmentError(Role.leadTeacher, const ['a', 'b']),
        isNotNull,
      );
      expect(schoolAssignmentError(Role.mentor, const []), isNotNull);
      expect(schoolAssignmentError(Role.mentor, const ['a', 'b']), isNull);
      expect(schoolAssignmentError(Role.programCoordinator, const []), isNull);
    });

    test('only a coordinator reaches the school and account pages', () {
      String? go(String location, {required bool coordinator}) => authRedirect(
        location: location,
        restoring: false,
        signedIn: true,
        mustChangePassword: false,
        isSupervisor: true,
        isCoordinator: coordinator,
      );
      for (final page in [
        '/home/admin/schools',
        '/home/admin/schools/new',
        '/home/admin/mentors',
        '/home/admin/educators/new',
        '/home/admin/educators/e1/edit',
      ]) {
        expect(go(page, coordinator: false), '/home/admin', reason: page);
        expect(go(page, coordinator: true), isNull, reason: page);
      }
      expect(go('/home/admin/teachers', coordinator: false), isNull);
    });
  });

  testWidgets('a coordinator adds, edits and inactivates a school', (
    tester,
  ) async {
    await launch(tester);
    await logIn(tester, 't.coord');
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Add a new school');
    await tester.tapKey('school-save');
    expect(find.text('Please enter a school name'), findsOneWidget);

    await tester.type('school-name-field', 'kodiaga');
    await tester.tapKey('school-save');
    expect(
      find.text('A school with this name already exists.'),
      findsOneWidget,
    );

    await tester.type('school-name-field', 'Rweya');
    await tester.type('school-tsc-field', '1234');
    await tester.type('school-phone-field', '0700000000');
    await tester.type('school-county-field', 'Kisumu');
    await tester.shot('40_add_school');
    await tester.tapKey('school-save');
    expect(find.text('School profile'), findsOneWidget);
    expect(find.text('(TSC: 1234)'), findsOneWidget);
    await tester.clearMessage();
    await tester.shot('41_school_profile');

    await tester.tapKey('school-edit');
    await tester.type('school-name-field', 'Rweya Primary');
    await tester.tapKey('school-save');
    expect(find.text('Rweya Primary'), findsOneWidget);
    await tester.clearMessage();

    await tester.tapKey('school-inactivate');
    await tester.tapKey('confirm-action');
    expect(find.text('Inactivated'), findsOneWidget);
    expect(find.byKey(const Key('school-activate')), findsOneWidget);
    await tester.shot('42_school_inactivated');

    await tester.tapOn(find.byTooltip('Back').first);
    expect(rich('2 Schools'), findsOneWidget);
    expect(rich('2 Inactivated schools'), findsOneWidget);
    await tester.shot('43_school_lists');
  });

  testWidgets('a coordinator creates an educator account', (tester) async {
    await launch(tester);
    await logIn(tester, 't.coord');
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Create educator account');
    await tester.tapKey('new-continue');
    expect(find.text('Please enter a first name'), findsOneWidget);
    expect(find.text('Please select a Position'), findsOneWidget);
    await tester.shot('44_create_account_errors');

    await tester.type('new-first', 'Akinyi');
    await tester.type('new-last', 'Ochieng');
    await tester.type('new-username', 't.teacher');
    await tester.type('new-temp-password', 'temporary-1');
    await tester.choose('new-role', 'Mentor');
    await tester.tapKey('new-continue');
    expect(
      find.text('This username already exist. Please modify.'),
      findsOneWidget,
    );

    await tester.type('new-username', 'akinyiochieng');
    await tester.tapKey('new-continue');
    expect(find.text('Assign school'), findsWidgets);
    expect(find.text('Closed'), findsNothing, reason: 'inactivated school');

    await tester.tapKey('new-create');
    expect(find.text('Select at least one school.'), findsOneWidget);
    await tester.tapKey('pick-school-s_a');
    await tester.tapKey('pick-school-s_b');
    await tester.shot('45_create_account_schools');
    await tester.tapKey('new-create');
    expect(find.byKey(const Key('new-done')), findsOneWidget);
    await tester.shot('46_account_created');

    await tester.tapKey('new-to-admin');
    await tester.tapKey('admin-Mentor lists');
    expect(rich('2 Mentors'), findsOneWidget);
    expect(find.text('Akinyi Ochieng'), findsOneWidget);
    expect(find.text('Kodiaga, Okore'), findsNWidgets(2));
    await tester.shot('47_mentor_lists');
  });

  testWidgets('a coordinator edits and inactivates a mentor', (tester) async {
    await launch(tester);
    await logIn(tester, 't.coord');
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Mentor lists');
    await tester.tapKey('mentor-e3');
    expect(find.text('Mentor profile'), findsOneWidget);
    expect(rich('2 Schools'), findsOneWidget);
    await tester.shot('48_mentor_profile');

    // A mentor with two schools cannot become a teacher until one is left.
    await tester.tapKey('educator-edit');
    await tester.choose('edit-role', 'Teacher');
    await tester.tapKey('edit-save');
    expect(find.byKey(const Key('edit-school-error')), findsOneWidget);
    await tester.shot('49_edit_account_error');
    await tester.choose('edit-role', 'Mentor');
    await tester.tapKey('pick-school-s_b');
    await tester.type('edit-phone', '0711111111');
    await tester.tapKey('edit-save');
    expect(rich('1 School'), findsOneWidget);
    expect(find.text('0711111111'), findsOneWidget);
    await tester.clearMessage();

    await tester.tapKey('educator-inactivate');
    await tester.tapKey('confirm-action');
    expect(find.byKey(const Key('educator-activate')), findsOneWidget);
    await tester.tapOn(find.byTooltip('Back').first);
    await tester.tapKey('admin-Mentor lists');
    expect(rich('0 Mentors'), findsOneWidget);
    expect(rich('1 Inactivated mentor'), findsOneWidget);
  });

  testWidgets('a coordinator finds inactivated teachers and cannot '
      'inactivate themselves', (tester) async {
    await launch(tester);
    await logIn(tester, 't.coord');
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Teacher lists');
    expect(rich('1 Inactivated teacher'), findsOneWidget);
    await tester.tapKey('teacher-e5');
    expect(find.byKey(const Key('educator-activate')), findsOneWidget);
    await tester.tapKey('educator-activate');
    await tester.tapKey('confirm-action');
    expect(find.byKey(const Key('educator-inactivate')), findsOneWidget);
  });

  testWidgets('a lead teacher sees no coordinator entries', (tester) async {
    await launch(tester);
    await logIn(tester, 't.lead');
    await tester.tapKey('home-admin');
    for (final entry in [
      'Mentor lists',
      'Create educator account',
      'School lists',
      'Add a new school',
    ]) {
      expect(find.byKey(Key('admin-$entry')), findsNothing, reason: entry);
    }
  });
}
