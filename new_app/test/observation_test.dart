import 'package:flutter_test/flutter_test.dart';
import 'package:somasawa/domain/models/observation.dart';

/// Every Section C item scored [s].
Map<String, String> allPractice(String s) => {
  for (final d in teacherPractice)
    for (final i in d.items) i.code: s,
};

void main() {
  test('the form has the package’s 14 practice and 11 learner items', () {
    expect([for (final d in teacherPractice) ...d.items].length, 14);
    expect([for (final d in learnerBehaviour) ...d.items].length, 11);
    expect(itemsFor('CT-LIT').length, 14 + 11 + 8);
    expect(itemsFor('CT-NUM').length, 14 + 11 + 7);
    expect(itemsFor('LC-5F').length, 14 + 11 + 4);
    expect(itemsFor('RL-TARL').length, 14 + 11 + 4);
    final codes = itemsFor('CT-LIT').map((i) => i.code).toSet();
    expect(codes.length, 33, reason: 'no code is used twice');
  });

  test('NA items leave both the points and the maximum', () {
    // The package’s worked example: C1 with TP1 = 2, TP2 = 3, TP3 = NA.
    final c1 = scoreOf(teacherPractice[0].items, {
      'TP1': '2',
      'TP2': '3',
      'TP3': 'NA',
    }, noMaterials: false);
    expect(c1.applicable, 2);
    expect(c1.points, 5);
    expect(c1.max, 6);
    expect(c1.scored, isTrue);
    // One applicable item is not enough to score a domain.
    final thin = scoreOf(teacherPractice[0].items, {
      'TP1': '2',
      'TP2': 'NA',
      'TP3': 'NA',
    }, noMaterials: false);
    expect(thin.scored, isFalse);
  });

  test('the standard is 75% of applicable points, never rounded up', () {
    expect(
      outcomeOf(practiceTotal(allPractice('3'), noMaterials: false)),
      PracticeOutcome.meets,
    );
    expect(
      outcomeOf(practiceTotal(allPractice('2'), noMaterials: false)),
      PracticeOutcome.notYet,
      reason: '67%',
    );
    // 14 items, max 42: 32 points is 76.2%, 31 points is 73.8%.
    final at32 = {
      ...allPractice('2'),
      'TP1': '3',
      'TP2': '3',
      'TP4': '3',
      'TP5': '3',
    };
    expect(practiceTotal(at32, noMaterials: false).points, 32);
    expect(
      outcomeOf(practiceTotal(at32, noMaterials: false)),
      PracticeOutcome.meets,
    );
    final at31 = {...at32, 'TP5': '2'};
    expect(
      outcomeOf(practiceTotal(at31, noMaterials: false)),
      PracticeOutcome.notYet,
    );
    // Exactly 75%: 12 applicable items, 27 of 36.
    final exact = {
      ...allPractice('2'),
      'TP2': 'NA',
      'TP11': 'NA',
      'TP1': '3',
      'TP4': '3',
      'TP5': '3',
    };
    final t = practiceTotal(exact, noMaterials: false);
    expect((t.applicable, t.points, t.max), (12, 27, 36));
    expect(outcomeOf(t), PracticeOutcome.meets);
  });

  test('fewer than 10 applicable items is insufficient evidence', () {
    final scores = {
      ...allPractice('3'),
      'TP2': 'NA',
      'TP3': 'NA',
      'TP6': 'NA',
      'TP11': 'NA',
      'TP14': 'NA',
    };
    final t = practiceTotal(scores, noMaterials: false);
    expect(t.applicable, 9);
    expect(outcomeOf(t), PracticeOutcome.insufficient);
  });

  test(
    'an activity that needs no materials makes the four material items NA',
    () {
      final scores = allPractice('0')..addAll({'TP3': '0', 'TP6': '0'});
      final withMaterials = practiceTotal(scores, noMaterials: false);
      final without = practiceTotal(scores, noMaterials: true);
      expect(withMaterials.applicable, 14);
      expect(
        without.applicable,
        12,
        reason: 'TP3 and TP6 drop out; the teacher is not marked down',
      );
      expect(effectiveScore('LB9', {'LB9': '1'}, noMaterials: true), 'NA');
      expect(effectiveScore('TC4', {}, noMaterials: true), 'NA');
      expect(effectiveScore('TP1', {'TP1': '1'}, noMaterials: true), '1');
    },
  );

  test('each session type uses its own fidelity blocks', () {
    List<String> blocks(String t) => fidelityFor(t).map((d) => d.code).toList();
    expect(blocks('CT-LIT'), ['TC', 'TL']);
    expect(blocks('CT-NUM'), ['TC', 'TN']);
    expect(blocks('LC-5F'), ['FF']);
    expect(blocks('LC-PT'), ['PT']);
    expect(blocks('RL-TARL'), ['TC']);
  });
}
