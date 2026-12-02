import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/domain/models/models.dart';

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
    final f = find.byKey(Key(key));
    await ensureVisible(f);
    await enterText(f, text);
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

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a mentor observes a lesson; the teacher sees the record', (
    tester,
  ) async {
    await launch(tester);
    await logIn(tester, 't.mentor');
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Teacher lists');
    await tester.tapKey('teacher-e1');
    await tester.tapKey('teacher-observe');
    expect(find.text('Observe a lesson'), findsOneWidget);
    await tester.shot('70_observation_cover');

    // Nothing filled in: the form says what is missing and does not save.
    await tester.tapKey('obs-submit');
    expect(find.byKey(const Key('obs-problems')), findsOneWidget);
    expect(
      find.textContaining('Choose the programme and session type'),
      findsOneWidget,
    );

    await tester.tapKey('obs-sessionType-LC-5F');
    await tester.tapKey('obs-needsMaterials-No');
    // Five Fingers shows its own four items and no Core TaRL block.
    expect(find.byKey(const Key('score-FF1-3')), findsOneWidget);
    expect(find.byKey(const Key('score-TC1-3')), findsNothing);
    // With no materials needed, the material items cannot be scored.
    expect(find.byKey(const Key('score-TP3-3')), findsNothing);
    expect(find.byKey(const Key('score-LB9-3')), findsNothing);

    // Score everything 2, then lift four items to 3: 28 of 36 is 77.8%.
    for (final i in itemsFor('LC-5F')) {
      if (materialItems.contains(i.code)) continue;
      await tester.tapKey('score-${i.code}-2');
    }
    for (final code in ['TP1', 'TP2', 'TP4', 'TP5']) {
      await tester.tapKey('score-$code-3');
    }
    await tester.ensureVisible(find.byKey(const Key('obs-outcome')));
    await tester.pumpAndSettle();
    expect(find.text('Meets standard'), findsOneWidget);
    expect(find.textContaining('28 / 36'), findsOneWidget);
    await tester.shot('71_observation_summary');

    // One fewer point: 27 of 36 is exactly 75%, which still meets.
    await tester.tapKey('score-TP5-2');
    expect(find.text('Meets standard'), findsOneWidget);
    await tester.tapKey('score-TP4-2');
    expect(
      find.text('Does not yet meet standard'),
      findsOneWidget,
      reason: '26 of 36 is 72.2%',
    );
    await tester.tapKey('score-TP4-3');
    await tester.tapKey('score-TP5-3');

    await tester.type('obs-wentWell1', 'Clear instructions for the group task');
    await tester.type('obs-priority', 'Check understanding with more learners');
    await tester.type(
      'obs-teacherWill',
      'Ask three learners to explain each task',
    );
    await tester.tapKey('obs-issue-No');
    await tester.tapKey('obs-safeguarding-No');
    await tester.shot('72_observation_coaching');
    await tester.tapKey('obs-submit');

    // The saved record.
    expect(find.text('Observation'), findsOneWidget);
    expect(find.text('Meets standard'), findsOneWidget);
    expect(
      find.text('Ask three learners to explain each task'),
      findsOneWidget,
    );
    await tester.shot('73_observation_record');

    // It is listed on the teacher's profile for the mentor.
    await tester.tapOn(find.byTooltip('Back').first);
    await tester.ensureVisible(find.text('Observations'));
    expect(find.textContaining('Meets standard · 77.8%'), findsOneWidget);

    // The teacher is told, and sees it in their own profile.
    await tester.tapKey('nav-home');
    await tester.tapKey('home-profile');
    await tester.tapKey('profile-logout');
    await logIn(tester, 't.teacher');
    await tester.tapKey('home-notifications');
    expect(
      find.textContaining('recorded a lesson observation'),
      findsOneWidget,
    );
    await tester.tapKey('nav-home');
    await tester.tapKey('home-profile');
    await tester.ensureVisible(find.text('My coaching records'));
    await tester.tapOn(find.textContaining('Meets standard · 77.8%'));
    expect(find.text('Check understanding with more learners'), findsOneWidget);
  });

  testWidgets('a lead teacher is not offered Observe a lesson', (tester) async {
    await launch(tester);
    await logIn(tester, 't.lead');
    await tester.tapKey('home-admin');
    await tester.tapKey('admin-Teacher lists');
    await tester.tapKey('teacher-e1');
    expect(find.text('Teacher profile'), findsOneWidget);
    expect(find.byKey(const Key('teacher-observe')), findsNothing);
  });
}
