// Drives the real app on a device against the LOCAL Firebase emulators.
// It proves that a program coordinator can add a school and create a login
// for a new educator without being signed out, and that the new person can
// then log in, all under firestore.rules with the real Firebase SDKs.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:somasawa/main.dart' as app;

const _password = String.fromEnvironment('E2E_PASSWORD');
const _temporary = 'temporary-e2e-1';

extension on WidgetTester {
  Future<void> waitFor(
    Finder f, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final end = DateTime.now().add(timeout);
    while (f.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) fail('Timed out waiting for $f');
      await pump(const Duration(milliseconds: 250));
    }
    await pumpAndSettle();
  }

  Future<void> tapKey(String key) async {
    final f = find.byKey(Key(key));
    await waitFor(f);
    await ensureVisible(f.first);
    await pumpAndSettle();
    await tap(f.first);
    await pumpAndSettle();
  }

  Future<void> type(String key, String text) async {
    final f = find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(TextField),
    );
    await waitFor(f);
    await ensureVisible(f.first);
    await enterText(f.first, text);
    await pumpAndSettle();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('coordinator adds a school and creates an account', (
    tester,
  ) async {
    expect(app.backendName, 'emulator');
    expect(_password, isNotEmpty, reason: 'pass --dart-define=E2E_PASSWORD');
    // A fresh name each run, so the test can be repeated on one seed.
    final tag = DateTime.now().millisecondsSinceEpoch.toString().substring(5);
    final school = 'Rweya $tag';
    final username = 'e2e.new$tag';

    app.main();
    await tester.waitFor(find.byKey(const Key('login-submit')));
    await tester.type('login-username', 'e2e.coord');
    await tester.type('login-password', _password);
    await tester.tapKey('login-submit');
    await tester.waitFor(find.byKey(const Key('home-name')));

    // ---- add a school ----
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Add a new school');
    await tester.type('school-name-field', school);
    await tester.type('school-tsc-field', '1234');
    await tester.tapKey('school-save');
    await tester.waitFor(find.byKey(const Key('school-inactivate')));
    expect(find.text(school), findsOneWidget);

    // ---- create a teacher at that school ----
    await tester.tapKey('nav-home');
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Create educator account');
    await tester.type('new-first', 'Nia');
    await tester.type('new-last', 'New$tag');
    await tester.type('new-username', username);
    await tester.type('new-temp-password', _temporary);
    await tester.tapKey('new-role');
    await tester.tap(find.text('Teacher').last);
    await tester.pumpAndSettle();
    await tester.tapKey('new-continue');
    await tester.waitFor(find.text(school));
    await tester.ensureVisible(find.text(school));
    await tester.tap(find.text(school));
    await tester.pumpAndSettle();
    await tester.tapKey('new-create');
    await tester.waitFor(find.byKey(const Key('new-done')));

    // The coordinator is still signed in and sees the new teacher.
    await tester.tapKey('new-to-admin');
    await tester.tapKey('admin-Teacher lists');
    await tester.waitFor(find.text('Nia New$tag'));

    // ---- the new teacher can log in and must choose a password ----
    await tester.tapKey('nav-home');
    await tester.tapKey('home-profile');
    await tester.tapKey('profile-logout');
    await tester.waitFor(find.byKey(const Key('login-submit')));
    await tester.type('login-username', username);
    await tester.type('login-password', _temporary);
    await tester.tapKey('login-submit');
    await tester.waitFor(find.byKey(const Key('new-password-submit')));
    await tester.type('new-password', 'chosen-e2e-2');
    await tester.tapKey('new-password-submit');
    await tester.waitFor(find.byKey(const Key('home-name')));
    expect(find.text('Nia'), findsOneWidget);
    expect(find.byKey(const Key('home-admin')), findsNothing);

    await tester.tapKey('home-profile');
    await tester.tapKey('profile-logout');
    await tester.waitFor(find.byKey(const Key('login-submit')));
  });
}
