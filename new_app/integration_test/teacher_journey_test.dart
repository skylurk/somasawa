// Drives the real app on a device against the LOCAL Firebase emulators.
// It proves that sign-in, the app's own queries and its writes all work
// under firestore.rules, using the real Firebase SDKs.
//
// See firebase/README or the project README for how to run it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:somasawa/main.dart' as app;

const _password = String.fromEnvironment('E2E_PASSWORD');

extension on WidgetTester {
  /// Network work has no fixed end, so wait for what we expect to appear.
  Future<void> waitFor(Finder f,
      {Duration timeout = const Duration(seconds: 30)}) async {
    final end = DateTime.now().add(timeout);
    while (f.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) {
        fail('Timed out waiting for $f');
      }
      await pump(const Duration(milliseconds: 250));
    }
    await pumpAndSettle();
  }

  Future<void> tapKey(String key) => tapOn(find.byKey(Key(key)));

  Future<void> tapOn(Finder f) async {
    await waitFor(f);
    await ensureVisible(f.first);
    await pumpAndSettle();
    await tap(f.first);
    await pumpAndSettle();
  }

  Future<void> choose(String dropdownKey, String option) async {
    await tapKey(dropdownKey);
    await tap(find.text(option).last);
    await pumpAndSettle();
  }

  Future<void> typeInto(Finder field, String text) async {
    await waitFor(field);
    await ensureVisible(field.first);
    await enterText(field.first, text);
    await pumpAndSettle();
  }
}

Finder _field(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('teacher journey on Firebase emulators', (tester) async {
    expect(app.backendName, 'emulator',
        reason: 'run with --dart-define=BACKEND=emulator');
    expect(_password, isNotEmpty, reason: 'pass --dart-define=E2E_PASSWORD');

    app.main();
    await tester.waitFor(find.byKey(const Key('login-submit')));

    // A wrong password is refused by Firebase Auth.
    await tester.typeInto(_field('login-username'), 'e2e.teacher');
    await tester.typeInto(_field('login-password'), 'not-the-password');
    await tester.tapKey('login-submit');
    await tester.waitFor(find.byKey(const Key('login-error')));

    await tester.typeInto(_field('login-password'), _password);
    await tester.tapKey('login-submit');
    await tester.waitFor(find.byKey(const Key('home-name')));
    expect(find.text('Tessa'), findsOneWidget);
    expect(find.text('No class set for this term.'), findsOneWidget);

    // ---- set up a class ----
    await tester.tapKey('nav-curriculum');
    await tester.tapKey('curriculum-setup');
    await tester.choose('setup-term', 'Term 3');
    await tester.choose('setup-year', '${DateTime.now().year}');
    await tester.tapKey('setup-start');
    await tester.tapOn(find.text('OK'));
    await tester.choose('setup-subject', 'Literacy');
    await tester.choose('setup-session', 'AM - Morning');
    await tester.tapKey('setup-level-Paragraph');
    await tester.tapKey('setup-continue');

    // Students come from Firestore, limited by the rules to this school.
    await tester.typeInto(find.byType(TextField), 'j');
    await tester.waitFor(find.byKey(const Key('suggest-stu_1')));
    expect(find.text('Other School'), findsNothing);
    await tester.tapKey('suggest-stu_1');
    await tester.typeInto(find.byType(TextField), 'New Kid');
    await tester.tapKey('suggest-add');
    await tester.waitFor(find.text('New Kid'));
    await tester.tapKey('setup-continue');
    await tester.typeInto(find.byKey(const Key('setup-goal')), 'Reach story level');
    await tester.tapKey('setup-continue');
    await tester.tapKey('setup-continue');
    await tester.waitFor(find.text('Class is all set'));
    await tester.tapKey('setup-go-plan');
    await tester.waitFor(find.byKey(const Key('class-title')));

    // ---- objective, activity, tick ----
    await tester.tapKey('week-1');
    await tester.tapKey('add-objective');
    await tester.typeInto(find.byKey(const Key('text-entry')), 'Read a paragraph');
    await tester.tapKey('text-entry-save');
    await tester.waitFor(find.text('Read a paragraph'));

    await tester.tapKey('nav-agenda');
    await tester.tapKey('agenda-add-first');
    await tester.tapKey('activity-add-all');
    await tester.tapOn(find.widgetWithText(ActionChip, 'Read a paragraph'));
    await tester.typeInto(find.byKey(const Key('activity-text')), 'Take turns reading');
    await tester.tapKey('activity-create');
    await tester.waitFor(find.text('Take turns reading'));
    await tester.tapOn(find.byType(Checkbox));
    await tester.waitFor(find.text('1/1'));

    // ---- attendance ----
    await tester.tapKey('nav-home');
    await tester.tapKey('home-attendance');
    await tester.waitFor(find.byKey(const Key('attendance-stu_1')));
    await tester.tapKey('attendance-stu_1');
    await tester.tapKey('attendance-confirm');
    await tester.waitFor(find.text('Successfully submitted attendance'));
    await tester.tapKey('attendance-home');
    await tester.waitFor(find.byKey(const Key('home-attendance-status')));
    expect(
        tester
            .widget<Text>(find.byKey(const Key('home-attendance-status')))
            .data,
        '1 of 2 students attended.');

    // ---- comment tagging the mentor ----
    await tester.tapKey('nav-agenda');
    await tester.tapKey('comment-tag-dailyAgenda');
    await tester.tapOn(find.text('Mina Mentor (Mentor)'));
    await tester.tapKey('comment-send-dailyAgenda');
    await tester.waitFor(find.text('  (ME)'));

    // Give queued writes a moment to reach the emulator before the app stops.
    await tester.pump(const Duration(seconds: 3));
  });
}
