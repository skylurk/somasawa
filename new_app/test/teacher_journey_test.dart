import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_flow_test.dart' show launch, logIn;
import 'support.dart';

Finder field(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

/// Screenshots are only taken when run with
/// `flutter test --update-goldens --dart-define=SHOTS=true`.
const _shots = bool.fromEnvironment('SHOTS');

extension on WidgetTester {
  Future<void> shot(String name) async {
    if (!_shots) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/$name.png'),
    );
  }

  Future<void> tapKey(String key) async {
    final f = find.byKey(Key(key));
    await ensureVisible(f);
    await pumpAndSettle();
    await tap(f);
    await pumpAndSettle();
  }

  Future<void> choose(String dropdownKey, String option) async {
    await tapKey(dropdownKey);
    await tap(find.text(option).last);
    await pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'a teacher sets up a class, plans, ticks an activity and takes attendance',
    (tester) async {
      await tester.runAsync(loadAppFonts);
      await launch(tester); // clock pinned to Monday 30 Nov 2026
      await logIn(tester, 't.teacher');

      // ---- set up a class ----
      await tester.tapKey('nav-curriculum');
      await tester.shot('01_curriculum_empty');
      await tester.tapKey('curriculum-setup');

      // Continuing with nothing filled shows the errors and stays on step 1.
      await tester.tapKey('setup-continue');
      expect(find.text('Please select a Term'), findsOneWidget);
      expect(find.text('Add a class information'), findsOneWidget);
      await tester.shot('02_setup_errors');

      await tester.choose('setup-term', 'Term 3');
      await tester.choose('setup-year', '2026');
      await tester.tapKey('setup-start');
      await tester.tap(find.text('OK')); // the picker opens on today
      await tester.pumpAndSettle();
      await tester.choose('setup-subject', 'Literacy');
      await tester.choose('setup-session', 'AM - Morning');
      await tester.tapKey('setup-level-Paragraph');
      await tester.shot('03_setup_filled');
      await tester.tapKey('setup-continue');

      // Students: pick one who exists, add one by typing a new name.
      expect(find.text('Add students'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'jan');
      await tester.pumpAndSettle();
      expect(
        find.text('Other School'),
        findsNothing,
        reason: 'students of other schools are not offered',
      );
      await tester.tapKey('suggest-st1');
      await tester.enterText(find.byType(TextField).first, 'New Kid');
      await tester.pumpAndSettle();
      await tester.tapKey('suggest-add');
      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('New Kid'), findsOneWidget);
      await tester.shot('04_setup_students');
      await tester.tapKey('setup-continue');

      await tester.enterText(
        find.byKey(const Key('setup-goal')),
        'Move from paragraph to story',
      );
      await tester.tapKey('setup-continue');

      expect(find.text('Confirm to set up a class'), findsOneWidget);
      expect(find.text('Term 3, 2026'), findsOneWidget);
      expect(find.text('November 30, 2026'), findsOneWidget);
      await tester.shot('05_setup_confirm');
      await tester.tapKey('setup-continue');

      expect(find.text('Class is all set'), findsOneWidget);
      await tester.shot('06_setup_done');
      await tester.tapKey('setup-go-plan');
      expect(
        tester.widget<Text>(find.byKey(const Key('class-title'))).data,
        'TERM 3, 2026 - LITERACY (AM)',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('term-goal'))).data,
        'Move from paragraph to story',
      );
      expect(find.byKey(const Key('week-6')), findsOneWidget);
      expect(find.byKey(const Key('week-7')), findsNothing);
      await tester.shot('07_curriculum');

      // ---- weekly objective ----
      await tester.tapKey('week-1');
      expect(find.text('November 30 - December 6, 2026'), findsOneWidget);
      expect(find.text('No objectives'), findsOneWidget);
      await tester.tapKey('add-objective');
      await tester.enterText(
        find.byKey(const Key('text-entry')),
        'Read a sample paragraph',
      );
      await tester.pumpAndSettle();
      await tester.tapKey('text-entry-save');
      expect(find.text('Read a sample paragraph'), findsOneWidget);
      expect(find.text('0/0'), findsOneWidget);
      await tester.shot('08_week_objectives');

      // ---- daily agenda ----
      await tester.tapKey('nav-agenda');
      expect(
        tester.widget<Text>(find.byKey(const Key('agenda-week'))).data,
        'WEEK 1 - Today',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('agenda-date'))).data,
        'November 30, Monday',
      );
      await tester.tapKey('agenda-add-first');

      // Nothing filled in: errors, no activity created.
      await tester.tapKey('activity-create');
      expect(find.text('Please add at least one student.'), findsOneWidget);
      expect(find.text('Please type an activity.'), findsOneWidget);
      await tester.shot('09_add_activity_errors');

      await tester.tapKey('activity-add-all');
      final chip = find.widgetWithText(ActionChip, 'Read a sample paragraph');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('activity-text')),
        'Take turns reading',
      );
      await tester.pumpAndSettle();
      await tester.tapKey('activity-create');

      expect(find.text('Group #1'), findsOneWidget);
      expect(find.text('2 Students'), findsOneWidget);
      expect(find.text('Take turns reading'), findsOneWidget);
      expect(find.text('0/1'), findsOneWidget);

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(find.text('1/1'), findsOneWidget);
      await tester.shot('10_agenda_done');

      // The objective's progress follows the activity.
      await tester.tapKey('nav-curriculum');
      expect(find.text('1/1'), findsOneWidget);

      // ---- attendance ----
      await tester.tapKey('nav-home');
      expect(
        tester
            .widget<Text>(find.byKey(const Key('home-attendance-status')))
            .data,
        'You have not recorded attendance.',
      );
      await tester.tapKey('home-attendance');
      expect(
        find.text('2 Students attended', findRichText: true),
        findsOneWidget,
      );
      await tester.shot('11_attendance');
      await tester.tapKey('attendance-st1'); // Jane is absent
      expect(
        find.text('1 Students attended', findRichText: true),
        findsOneWidget,
      );
      await tester.tapKey('attendance-confirm');
      expect(find.text('Successfully submitted attendance'), findsOneWidget);
      await tester.shot('12_attendance_done');
      await tester.tapKey('attendance-home');
      expect(
        tester
            .widget<Text>(find.byKey(const Key('home-attendance-status')))
            .data,
        '1 of 2 students attended.',
      );
      await tester.shot('13_home');

      // Re-opening attendance starts from what was saved.
      await tester.tapKey('home-attendance');
      expect(
        find.text('1 Students attended', findRichText: true),
        findsOneWidget,
      );

      // ---- roster ----
      await tester.tapKey('nav-student');
      expect(find.text('Students - Literacy'), findsOneWidget);
      await tester.shot('14_roster');
      expect(find.text('2 Students', findRichText: true), findsWidgets);
    },
  );
}
