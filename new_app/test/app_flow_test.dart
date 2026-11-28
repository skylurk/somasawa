import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/data/doc_store.dart';
import 'package:somasawa/data/providers.dart';
import 'package:somasawa/data/teaching_providers.dart';
import 'package:somasawa/main.dart';

import 'support.dart';

/// [seed] can fill the store before the app starts.
Future<void> launch(
  WidgetTester tester, {
  Future<void> Function(LocalDocStore store)? seed,
}) async {
  tester.view.physicalSize = const Size(360 * 3, 800 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = await testBackend();
  final store = await testStore(backend);
  await seed?.call(store);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(backend),
        schoolRepositoryProvider.overrideWithValue(backend),
        docStoreProvider.overrideWithValue(store),
        // Monday 30 November 2026, mid-morning.
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 30, 10)),
      ],
      child: const SomaSawaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> logIn(
  WidgetTester tester,
  String username, [
  String password = testPassword,
]) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('login-username')),
      matching: find.byType(TextField),
    ),
    username,
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('login-password')),
      matching: find.byType(TextField),
    ),
    password,
  );
  await tester.tap(find.byKey(const Key('login-submit')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts on login; empty fields show errors', (tester) async {
    await launch(tester);
    expect(find.text('Login'), findsWidgets);
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    expect(find.text('Type your username.'), findsOneWidget);
    expect(find.text('Type your password.'), findsOneWidget);
  });

  testWidgets('wrong password shows a message and stays on login', (
    tester,
  ) async {
    await launch(tester);
    await logIn(tester, 't.teacher', 'wrong');
    expect(find.byKey(const Key('login-error')), findsOneWidget);
    expect(find.byKey(const Key('home-name')), findsNothing);
  });

  testWidgets('teacher sees home with no admin entry', (tester) async {
    await launch(tester);
    await logIn(tester, 't.teacher');
    expect(find.text('Tessa'), findsOneWidget);
    expect(find.text('No class set for this term.'), findsOneWidget);
    expect(find.byKey(const Key('home-admin')), findsNothing);
  });

  testWidgets('lead teacher admin names their school', (tester) async {
    await launch(tester);
    await logIn(tester, 't.lead');
    await tester.tap(find.byKey(const Key('home-admin')));
    await tester.pumpAndSettle();
    expect(find.text('Lead teacher'), findsOneWidget);
    expect(
      find.text(
        'View student lists or create new student profiles of Kodiaga.',
      ),
      findsOneWidget,
    );
    expect(find.text('Create educator account'), findsNothing);
  });

  testWidgets('coordinator admin has the coordinator-only entries', (
    tester,
  ) async {
    await launch(tester);
    await logIn(tester, 't.coord');
    await tester.tap(find.byKey(const Key('home-admin')));
    await tester.pumpAndSettle();
    expect(find.text('Program coordinator'), findsOneWidget);
    for (final t in ['Mentor lists', 'Create educator account']) {
      expect(find.text(t), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.text('Add a new school'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('School lists'), findsOneWidget);
  });

  testWidgets('profile shows role and schools; log out returns to login', (
    tester,
  ) async {
    await launch(tester);
    await logIn(tester, 't.mentor');
    await tester.tap(find.byKey(const Key('home-profile')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('profile-role'))).data,
      'Mentor',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('profile-school'))).data,
      'Kodiaga, Okore',
    );
    await tester.tap(find.byKey(const Key('profile-logout')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-submit')), findsOneWidget);
  });

  testWidgets('temporary password leads to the new-password screen', (
    tester,
  ) async {
    await launch(tester);
    await logIn(tester, 't.new');
    expect(find.text('Setting a new password'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('new-password')),
        matching: find.byType(TextField),
      ),
      'a-longer-password',
    );
    await tester.tap(find.byKey(const Key('new-password-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Nia'), findsOneWidget);
  });

  testWidgets('tabs switch', (tester) async {
    await launch(tester);
    await logIn(tester, 't.teacher');
    await tester.tap(find.byKey(const Key('nav-curriculum')));
    await tester.pumpAndSettle();
    expect(find.text('No class'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-home')));
    await tester.pumpAndSettle();
    expect(find.text('Tessa'), findsOneWidget);
  });
}
