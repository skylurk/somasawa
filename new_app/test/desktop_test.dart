import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_flow_test.dart' show launch, logIn;
import 'phase2_test.dart' show seedClass;
import 'support.dart';

const _shots = bool.fromEnvironment('SHOTS');

Future<void> _shot(WidgetTester tester, String name) async {
  if (!_shots) return;
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots/$name.png'),
  );
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('on a computer screen the app uses a sidebar and a top bar', (
    tester,
  ) async {
    await launch(tester, seed: seedClass);
    // A laptop-sized window. Any layout overflow fails the test.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();
    await logIn(tester, 't.teacher');

    expect(find.byKey(const Key('account-menu')), findsOneWidget);
    expect(find.text('SomaSawa'), findsOneWidget, reason: 'sidebar brand');
    await _shot(tester, '60_desktop_home');

    for (final tab in ['agenda', 'curriculum', 'student', 'home']) {
      await tester.tap(find.byKey(Key('nav-$tab')));
      await tester.pumpAndSettle();
      if (tab == 'agenda') await _shot(tester, '61_desktop_agenda');
      if (tab == 'student') await _shot(tester, '62_desktop_students');
    }

    await tester.tap(find.byKey(const Key('account-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(
      find.text('Admin dashboard'),
      findsNothing,
      reason: 'a teacher without admin access',
    );
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-logout')), findsOneWidget);
    await _shot(tester, '63_desktop_profile');

    // Back to a phone-sized window: the bottom tabs return.
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-menu')), findsNothing);
    expect(find.byKey(const Key('nav-home')), findsOneWidget);
  });
}
