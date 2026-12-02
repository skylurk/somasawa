/// The scored session observation (MLE tool T1) and its coaching record
/// (Section F, which is also the T6 coaching card).
///
/// Everything here follows "Sawa MLE V2 MLE Tools Package", section 3: the
/// items, the NA rules, the domains and the 75% practice standard. The form
/// is data, so the screen, the scoring and the tests all read one list.
library;

import 'people.dart';

/// One scored item. A score is '0', '1', '2', '3' or 'NA'.
class ObsItem {
  const ObsItem(this.code, this.text, this.two, {this.na});
  final String code;
  final String text;

  /// "A score of 2 looks like this", shown under the item as the anchor.
  final String two;

  /// When the item may be scored NA, in the package's words.
  final String? na;
}

class ObsDomain {
  const ObsDomain(this.code, this.title, this.items);
  final String code;
  final String title;
  final List<ObsItem> items;
}

const naNoMaterials = 'NA when today’s activity needs no physical materials.';

/// Section C: what the teacher did. These 14 items decide the standard.
const teacherPractice = [
  ObsDomain('C1', 'Preparation and grouping', [
    ObsItem(
      'TP1',
      'Session plan prepared and used',
      'Plan for today’s level is present and the lesson broadly follows it',
    ),
    ObsItem(
      'TP2',
      'Learners grouped by their assessed level',
      'Learners sit and work in their assessed level groups',
      na: 'NA only in a regular lesson whose plan does not use level groups.',
    ),
    ObsItem(
      'TP3',
      'Materials ready and given out',
      'Materials given out so most learners have something to handle',
      na: naNoMaterials,
    ),
  ]),
  ObsDomain('C2', 'Instruction', [
    ObsItem(
      'TP4',
      'Instructions are clear',
      'Most learners start the task correctly after the instruction',
    ),
    ObsItem(
      'TP5',
      'Language and examples learners understand',
      'Language pitched to the group, with at least one familiar local example',
    ),
    ObsItem(
      'TP6',
      'Teacher uses the materials in the teaching',
      'Teacher demonstrates with materials and learners use them too',
      na: naNoMaterials,
    ),
    ObsItem(
      'TP7',
      'Play-based / participatory method (I do – We do – You do)',
      'At least two of the three steps are clearly visible',
    ),
  ]),
  ObsDomain('C3', 'Responsive teaching', [
    ObsItem(
      'TP8',
      'Supports learners at different levels',
      'Different tasks or different support for different level groups',
    ),
    ObsItem(
      'TP9',
      'Checks that learners have understood',
      'Asks questions or sets a short task to check, with several learners',
    ),
    ObsItem('TP10', 'Gives specific feedback', 'Says what was right or wrong'),
    ObsItem(
      'TP11',
      'Adapts when learners struggle',
      'Re-explains differently or slows down',
      na: 'NA only if no learner visibly struggled during the lesson.',
    ),
  ]),
  ObsDomain('C4', 'Classroom management and equity', [
    ObsItem(
      'TP12',
      'Manages time',
      'Starts close to on time and most planned time is used for learning',
    ),
    ObsItem('TP13', 'Manages participation', 'Most learners get a turn'),
    ObsItem(
      'TP14',
      'Includes girls and boys equitably',
      'Girls and boys both participate and both handle materials',
      na: 'NA only in a single-sex group.',
    ),
  ]),
];

/// Section D: what learners did. Reported; no standard.
const learnerBehaviour = [
  ObsDomain('D1', 'Participation', [
    ObsItem(
      'LB1',
      'Learners are on task',
      'Most learners on task most of the time',
    ),
    ObsItem(
      'LB2',
      'Learners respond to questions',
      'Several individual learners answer',
      na: 'NA only if the teacher asked no questions.',
    ),
    ObsItem(
      'LB3',
      'Learners ask questions',
      'A few learners ask questions about the task',
    ),
    ObsItem(
      'LB4',
      'Learners attempt the task independently',
      'Most learners attempt it on their own first',
    ),
  ]),
  ObsDomain('D2', 'Peer learning and collaboration', [
    ObsItem(
      'LB5',
      'Learners help each other',
      'Peer help happens in several groups',
      na: 'NA only if the whole lesson was individual work by design.',
    ),
    ObsItem(
      'LB6',
      'Learners listen to each other',
      'Learners generally listen when a peer speaks',
      na: 'NA only if no learner spoke to the group or class.',
    ),
    ObsItem(
      'LB7',
      'Learners work together on a shared task',
      'Learners discuss and divide the task between them',
      na: 'NA when no pair or group task was set.',
    ),
  ]),
  ObsDomain('D3', 'Thinking and persistence', [
    ObsItem(
      'LB8',
      'Learners explain their thinking',
      'Some learners say how they got their answer',
    ),
    ObsItem(
      'LB9',
      'Learners use the materials',
      'Most learners handle materials',
      na: naNoMaterials,
    ),
    ObsItem(
      'LB10',
      'Learners keep trying (persistence)',
      'Most learners keep trying after a mistake',
      na: 'NA only if no learner met a difficulty.',
    ),
    ObsItem(
      'LB11',
      'Learners show they understand the task',
      'Most learners do the task as intended',
    ),
  ]),
];

/// Section E: fidelity blocks. Which ones apply depends on the session type.
const _noGroups =
    'NA only in a regular lesson whose plan does not use level groups.';
const fidelityBlocks = {
  'TC': ObsDomain('TC', 'Core TaRL', [
    ObsItem(
      'TC1',
      'Today’s groups are formed according to levels',
      'Groups match learners’ levels in the latest assessment record, not seating or grade',
      na: _noGroups,
    ),
    ObsItem(
      'TC2',
      'The activity matches the level group',
      'Different level groups are doing different activities matched to their level',
      na: _noGroups,
    ),
    ObsItem(
      'TC3',
      'I do – We do – You do followed without shortcuts',
      'At least two steps complete, in order',
    ),
    ObsItem(
      'TC4',
      'Learners practise with materials, not only watch',
      'Most learners handle materials during practice',
      na: naNoMaterials,
    ),
  ]),
  'TL': ObsDomain('TL', 'Literacy (phonics integrated)', [
    ObsItem(
      'TL1',
      'Letter names and sounds are taught correctly for the group’s level',
      'Sounds suit the group’s level and come in sequence; the teacher says both the letter name and the pure sound accurately',
      na: 'NA when today’s plan for this level has no letter or sound work.',
    ),
    ObsItem(
      'TL2',
      'Blending is practised, not only isolated sounds',
      'Sounds are joined into at least some words',
      na: 'NA when today’s plan for this level has no blending.',
    ),
    ObsItem(
      'TL3',
      'Learners read blended words to make sentences',
      'Most of the words formed are used to make simple sentences',
      na: 'NA for Beginner and Letter groups.',
    ),
    ObsItem(
      'TL4',
      'Learners use the words to form simple paragraphs',
      'Most of the words formed are used in simple paragraphs',
      na: 'NA below Simple sentence level.',
    ),
  ]),
  'TN': ObsDomain('TN', 'Numeracy', [
    ObsItem(
      'TN1',
      'Concept introduced first, then concrete materials, then symbols',
      'The concept is introduced, then concrete materials, then symbols, in that order',
      na: 'NA only if the plan is a review of a concept already taught with concrete materials.',
    ),
    ObsItem(
      'TN2',
      'Learners work the operation themselves',
      'Most learners do the working, not only watch',
    ),
    ObsItem(
      'TN3',
      'Teacher checks the method, not only the answer',
      'Teacher asks how the learner got there, with several learners',
    ),
  ]),
  'FF': ObsDomain('FF', 'Five Fingers (Literacy Cycles)', [
    ObsItem(
      'FF1',
      'Used with learners who have completed Contextualised TaRL',
      'Group members have completed Contextualised TaRL literacy',
    ),
    ObsItem(
      'FF2',
      'Text is read or heard before questions are asked',
      'Learners meet the text first',
    ),
    ObsItem(
      'FF3',
      'The steps planned for today are used as designed',
      'Most of the five steps planned for today are visible',
    ),
    ObsItem(
      'FF4',
      'Learners answer in their own words, with reference to the text',
      'Most answers paraphrase what is in the text rather than reading it out',
    ),
  ]),
  'PT': ObsDomain('PT', 'POW+TREE (Literacy Cycles)', [
    ObsItem(
      'PT1',
      'Used with learners who can read and understand simple text',
      'Group is past comprehension, not beginners',
    ),
    ObsItem(
      'PT2',
      'The planning step (POW) is done before writing',
      'Planning is visible before any writing starts',
    ),
    ObsItem(
      'PT3',
      'TREE steps followed, whether or not a tree is drawn',
      'Learners’ writing follows the TREE steps and the teacher refers to them',
    ),
    ObsItem(
      'PT4',
      'Learners produce their own writing',
      'Writing is the learner’s own, not copied',
    ),
  ]),
};

/// Programme and session types, with the fidelity blocks each one uses.
const sessionTypes = {
  'CT-LIT': ('Contextualised TaRL: Literacy', ['TC', 'TL']),
  'CT-NUM': ('Contextualised TaRL: Numeracy', ['TC', 'TN']),
  'LC-5F': ('Literacy Cycles: Five Fingers', ['FF']),
  'LC-PT': ('Literacy Cycles: POW+TREE', ['PT']),
  'RL-TARL': ('Regular lesson with TaRL methods', ['TC']),
};

/// Items that are NA whenever the cover says the activity needs no materials.
const materialItems = {'TP3', 'TP6', 'LB9', 'TC4'};

const activityCodes = [
  'Teacher explaining',
  'Teacher demonstrating',
  'Learners practising individually',
  'Pair or group work',
  'Reading aloud',
  'Writing',
  'Learner presenting',
  'Game or activity without materials',
  'Organising / transition',
  'Other',
];
const teacherIsCodes = [
  'Instructing the whole class',
  'Working with one group',
  'Moving round and supporting',
  'Checking work',
  'Not with learners',
];
const onTaskCodes = ['Few', 'Some', 'Most'];
const materialsList = [
  'Reading cards',
  'Picture cards',
  'Letter / sound cards',
  'Number cards',
  'Counters, sticks or bottle tops',
  'Story cards',
  'Wall charts',
  'Storybooks',
  'Story booklets',
  'Newspaper extracts',
  'Learner exercise books',
  'Locally made materials',
  'Other',
  'None',
];
const literacyGroups = [
  'Beginner',
  'Letter',
  'Word',
  'Simple sentence',
  'Simple paragraph',
];
const numeracyGroups = [
  'Beginner',
  '1 Digit',
  '2 Digit',
  'Addition',
  'Subtraction',
  'Division',
];
const issueCategories = [
  'Teacher not implementing',
  'Teacher absence or lateness',
  'Learner attendance',
  'Materials',
  'Time for sessions',
  'Grouping or assessment records',
  'Teacher transfer',
  'School leadership support',
  'Data or records',
  'Other',
];
const escalationStages = [
  '0 Teacher and mentor',
  '1 QA Lead',
  '2 Deputy HOI / HOI',
  '3 Government supervisor',
];
const previousActionStatuses = [
  'Done',
  'Partly done',
  'Not done',
  'No previous action',
];

/// The fidelity domains for a session type, in order.
List<ObsDomain> fidelityFor(String? sessionType) => [
  for (final b in sessionTypes[sessionType]?.$2 ?? const <String>[])
    fidelityBlocks[b]!,
];

/// Every item the observer must score for this session type.
List<ObsItem> itemsFor(String? sessionType) => [
  for (final d in [
    ...teacherPractice,
    ...learnerBehaviour,
    ...fidelityFor(sessionType),
  ])
    ...d.items,
];

/// The score as it counts: forced to NA for material items when the
/// activity needs no materials, whatever was tapped.
String? effectiveScore(
  String code,
  Map<String, String> scores, {
  required bool noMaterials,
}) => noMaterials && materialItems.contains(code) ? 'NA' : scores[code];

class DomainScore {
  const DomainScore(this.applicable, this.points);
  final int applicable;
  final int points;
  int get max => 3 * applicable;

  /// A domain is scored only if at least 2 of its items apply.
  bool get scored => applicable >= 2;
  double? get percent => applicable == 0 ? null : points * 100 / max;
}

DomainScore scoreOf(
  Iterable<ObsItem> items,
  Map<String, String> scores, {
  required bool noMaterials,
}) {
  var applicable = 0, points = 0;
  for (final i in items) {
    final s = effectiveScore(i.code, scores, noMaterials: noMaterials);
    final n = s == null ? null : int.tryParse(s);
    if (n == null) continue; // NA or unanswered: out of both points and maximum
    applicable++;
    points += n;
  }
  return DomainScore(applicable, points);
}

enum PracticeOutcome {
  meets('Meets standard'),
  notYet('Does not yet meet standard'),
  insufficient('Insufficient evidence: re-observe');

  const PracticeOutcome(this.label);
  final String label;
}

/// The practice standard (SS-TCH-04, provisional): at least 75% of the
/// points possible on applicable Section C items, with no rounding up, and
/// only when at least 10 of the 14 items apply.
const practiceStandard = 75.0;
const minPracticeItems = 10;

PracticeOutcome outcomeOf(DomainScore total) {
  if (total.applicable < minPracticeItems) return PracticeOutcome.insufficient;
  // Compared as whole numbers, so 74.6% can never be taken for 75%.
  return total.points * 100 >= practiceStandard * total.max
      ? PracticeOutcome.meets
      : PracticeOutcome.notYet;
}

DomainScore practiceTotal(
  Map<String, String> scores, {
  required bool noMaterials,
}) => scoreOf(
  [for (final d in teacherPractice) ...d.items],
  scores,
  noMaterials: noMaterials,
);

/// A saved observation. Only what lists and rules need is typed; the rest of
/// the form travels in [data] exactly as it was filled in.
class Observation {
  const Observation(this.data);
  final Json data;

  String get id => data['id'] as String? ?? '';
  String get teacherId => data['teacherId'] as String? ?? '';
  String get schoolId => data['schoolId'] as String? ?? '';
  String get observerId => data['observerId'] as String? ?? '';
  String get observerName => data['observerName'] as String? ?? '';
  DateTime get date => parseDate(data['date']) ?? DateTime(2000);
  String? get sessionType => data['sessionType'] as String?;
  bool get noMaterials => data['needsMaterials'] == 'No';
  Map<String, String> get scores => {
    for (final e in (data['scores'] as Map? ?? const {}).entries)
      '${e.key}': '${e.value}',
  };
  DomainScore get practice => practiceTotal(scores, noMaterials: noMaterials);
  PracticeOutcome get outcome => outcomeOf(practice);
  Json get coaching =>
      (data['coaching'] as Map?)?.cast<String, Object?>() ?? const {};
}
