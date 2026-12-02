import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../data/teaching_repository.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

/// Who may observe a lesson: Sawa mentors and coordinators. A lead teacher
/// is an in-school mentor, who teaches at the same time and does not observe.
bool canObserve(Educator e) =>
    e.role == Role.mentor || e.role == Role.programCoordinator;

String _percent(DomainScore s) =>
    s.percent == null ? '–' : '${s.percent!.toStringAsFixed(1)}%';

Color _outcomeColor(PracticeOutcome o) => switch (o) {
  PracticeOutcome.meets => AppColors.success500,
  PracticeOutcome.notYet => AppColors.error500,
  PracticeOutcome.insufficient => AppColors.neutral500,
};

/// The score summary (package section 3.5), shown live while scoring and on
/// the saved record.
class ScoreSummary extends StatelessWidget {
  const ScoreSummary({
    super.key,
    required this.scores,
    required this.sessionType,
    required this.noMaterials,
  });
  final Map<String, String> scores;
  final String? sessionType;
  final bool noMaterials;

  @override
  Widget build(BuildContext context) {
    DomainScore of(Iterable<ObsItem> items) =>
        scoreOf(items, scores, noMaterials: noMaterials);
    final total = practiceTotal(scores, noMaterials: noMaterials);
    final outcome = outcomeOf(total);
    Widget line(String label, DomainScore s, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.small(strong ? AppText.medium : AppText.regular),
            ),
          ),
          Text(
            // A domain with fewer than two applicable items is not scored.
            s.scored || strong
                ? '${s.points} / ${s.max}   ${_percent(s)}'
                : 'Not scored',
            style: AppText.small(strong ? AppText.bold : AppText.regular),
          ),
        ],
      ),
    );
    return AppCard(
      key: const Key('obs-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Score summary', style: AppText.h7()),
          const SizedBox(height: 8),
          for (final d in teacherPractice)
            line('${d.code} ${d.title}', of(d.items)),
          const Divider(height: 16),
          line('Teacher practice total', total, strong: true),
          const SizedBox(height: 8),
          Container(
            key: const Key('obs-outcome'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _outcomeColor(outcome).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              outcome == PracticeOutcome.insufficient
                  ? '${outcome.label} (${total.applicable} of 14 items apply; 10 needed)'
                  : outcome.label,
              style: AppText.body(AppText.medium)
                  .copyWith(color: _outcomeColor(outcome)),
            ),
          ),
          const Divider(height: 24),
          line(
            'D Learner behaviour',
            of([for (final d in learnerBehaviour) ...d.items]),
          ),
          line(
            'E Intervention fidelity',
            of([for (final d in fidelityFor(sessionType)) ...d.items]),
          ),
          const SizedBox(height: 6),
          Text(
            'The standard is at least 75% of the points possible on Section C '
            'items that apply. Sections D and E are reported, with no standard.',
            style: AppText.xSmall().copyWith(color: AppColors.neutral500),
          ),
        ],
      ),
    );
  }
}

/// MLE tool T1: the scored session observation, with Section F (the coaching
/// record) at the end. Filled in by the observer on their phone; works
/// offline like the rest of the app.
class ObservationFormScreen extends ConsumerStatefulWidget {
  const ObservationFormScreen({super.key, required this.teacherId});
  final String teacherId;

  @override
  ConsumerState<ObservationFormScreen> createState() => _FormState();
}

class _FormState extends ConsumerState<ObservationFormScreen> {
  /// Everything except the scores, keyed as it is saved.
  final Json f = {};
  final Map<String, String> scores = {};
  final Map<String, String> notes = {};
  bool _showErrors = false;
  bool _saving = false;

  bool get _noMaterials => f['needsMaterials'] == 'No';
  void _set(String key, Object? value) => setState(() => f[key] = value);

  // ---- small form pieces ----------------------------------------------------

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text(text, style: AppText.small(AppText.medium)),
  );

  Widget _text(
    String key,
    String label, {
    bool number = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TextFormField(
      key: Key('obs-$key'),
      initialValue: f[key]?.toString(),
      keyboardType: number ? TextInputType.number : null,
      maxLines: lines,
      style: AppText.body(),
      decoration: InputDecoration(labelText: label),
      onChanged: (v) => f[key] = number ? int.tryParse(v.trim()) : v.trim(),
      onEditingComplete: () => setState(() {}),
      onTapOutside: (_) {
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() {});
      },
    ),
  );

  Widget _choice(
    String key,
    List<String> options, {
    Map<String, String>? labels,
  }) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final o in options)
        ChoiceChip(
          key: Key('obs-$key-$o'),
          label: Text(labels?[o] ?? o),
          selected: f[key] == o,
          selectedColor: AppColors.primary100,
          onSelected: (_) => _set(key, o),
        ),
    ],
  );

  Widget _many(String key, List<String> options) {
    final chosen = (f[key] as List?)?.cast<String>() ?? const <String>[];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final o in options)
          FilterChip(
            label: Text(o),
            selected: chosen.contains(o),
            selectedColor: AppColors.primary100,
            onSelected: (on) => _set(key, [
              for (final c in chosen)
                if (c != o) c,
              if (on) o,
            ]),
          ),
      ],
    );
  }

  Widget _yesNo(String key, String label) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Expanded(child: Text(label, style: AppText.small())),
        for (final o in const ['Yes', 'No'])
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: ChoiceChip(
              label: Text(o),
              selected: f[key] == o,
              selectedColor: AppColors.primary100,
              onSelected: (_) => _set(key, o),
            ),
          ),
      ],
    ),
  );

  Widget _time(String key, String label) => Expanded(
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
      onPressed: () async {
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
        );
        if (t != null) {
          _set(
            key,
            '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
          );
        }
      },
      child: Text('$label ${f[key] ?? '--:--'}'),
    ),
  );

  Widget _dropdown(String key, String label, List<String> options) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: DropdownButtonFormField<String>(
      initialValue: f[key] as String?,
      isExpanded: true,
      icon: const Icon(Symbols.expand_more_rounded),
      decoration: InputDecoration(labelText: label),
      items: [
        for (final o in options)
          DropdownMenuItem(
            value: o,
            child: Text(o, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => _set(key, v),
    ),
  );

  Widget _date(String key, String label) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
      onPressed: () async {
        final now = ref.read(clockProvider)();
        final d = await showDatePicker(
          context: context,
          initialDate: now.add(const Duration(days: 14)),
          firstDate: now,
          lastDate: now.add(const Duration(days: 365)),
        );
        if (d != null) _set(key, d.toIso8601String());
      },
      child: Text(
        f[key] == null
            ? label
            : '$label: ${DateFormat('d MMM y').format(DateTime.parse(f[key] as String))}',
      ),
    ),
  );

  static int? _minutes(Object? start, Object? end) {
    int? at(Object? v) {
      final p = '$v'.split(':');
      return p.length == 2 ? int.parse(p[0]) * 60 + int.parse(p[1]) : null;
    }

    final a = at(start), b = at(end);
    return a == null || b == null || b < a ? null : b - a;
  }

  Widget _section(String title, List<Widget> children, {String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: AppText.h7()),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    hint,
                    style: AppText.xSmall().copyWith(
                      color: AppColors.neutral500,
                    ),
                  ),
                ),
              ...children,
            ],
          ),
        ),
      );

  Widget _item(ObsItem i) {
    final forcedNa = _noMaterials && materialItems.contains(i.code);
    final value = effectiveScore(i.code, scores, noMaterials: _noMaterials);
    final missing = _showErrors && value == null;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${i.code}  ${i.text}',
            style: AppText.body(
              AppText.medium,
            ).copyWith(color: missing ? AppColors.error500 : AppColors.black),
          ),
          Text(
            'A 2 looks like: ${i.two}',
            style: AppText.xSmall().copyWith(color: AppColors.neutral500),
          ),
          if (i.na != null)
            Text(
              i.na!,
              style: AppText.xSmall().copyWith(color: AppColors.neutral500),
            ),
          const SizedBox(height: 6),
          if (forcedNa)
            Text(
              'NA: today’s activity needs no materials.',
              style: AppText.small(AppText.medium),
            )
          else
            Wrap(
              spacing: 6,
              children: [
                // NA is offered only where the package allows it.
                for (final s in ['0', '1', '2', '3', if (i.na != null) 'NA'])
                  ChoiceChip(
                    key: Key('score-${i.code}-$s'),
                    label: Text(s),
                    selected: value == s,
                    selectedColor: AppColors.primary100,
                    onSelected: (_) => setState(() => scores[i.code] = s),
                  ),
              ],
            ),
          if (value != null && value != 'NA' && !forcedNa)
            TextFormField(
              initialValue: notes[i.code],
              style: AppText.small(),
              decoration: const InputDecoration(
                hintText: 'Evidence / note (optional)',
                isDense: true,
                filled: false,
                border: UnderlineInputBorder(),
                enabledBorder: UnderlineInputBorder(),
                focusedBorder: UnderlineInputBorder(),
              ),
              onChanged: (v) => notes[i.code] = v.trim(),
            ),
        ],
      ),
    );
  }

  // ---- saving ---------------------------------------------------------------

  List<String> _problems() {
    final type = f['sessionType'] as String?;
    final unscored = type == null
        ? 0
        : itemsFor(type)
              .where(
                (i) =>
                    effectiveScore(i.code, scores, noMaterials: _noMaterials) ==
                    null,
              )
              .length;
    bool blank(String k) => (f[k]?.toString() ?? '').isEmpty;
    return [
      if (type == null) 'Choose the programme and session type.',
      if (f['needsMaterials'] == null)
        'Say whether today’s activity needs physical materials.',
      if (unscored > 0)
        '$unscored item${unscored == 1 ? '' : 's'} not scored yet.',
      if (blank('wentWell1')) 'Name one thing that went well.',
      if (blank('priority')) 'Name the one priority to improve.',
      if (blank('teacherWill')) 'Record what the teacher will do.',
      if (f['issue'] == 'Yes' && f['issueCategory'] == null)
        'Choose the category of the issue.',
      if (f['safeguarding'] == null) 'Answer the safeguarding question.',
    ];
  }

  Future<void> _submit(Educator me, Educator teacher, String schoolId) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_problems().isNotEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _saving = true);
    final now = ref.read(clockProvider)();
    final id = TeachingRepository.observationId(teacher.id, now);
    const coachingKeys = [
      'previousAction',
      'previousStatus',
      'wentWell1',
      'wentWell1Code',
      'wentWell2',
      'wentWell2Code',
      'priority',
      'priorityCode',
      'priorityEvidence',
      'teacherWill',
      'teacherWillBy',
      'mentorWill',
      'mentorWillBy',
      'supportNeeded',
      'issue',
      'issueCategory',
      'issueStage',
      'safeguarding',
      'nextReview',
    ];
    final type = f['sessionType'] as String;
    await ref
        .read(teachingRepositoryProvider)
        .saveObservation(
          {
            'id': id,
            'teacherId': teacher.id,
            'teacherName': teacher.fullName,
            'schoolId': schoolId,
            'observerId': me.id,
            'observerName': me.fullName,
            'date': dateOnly(now).toIso8601String(),
            for (final e in f.entries)
              if (!coachingKeys.contains(e.key)) e.key: e.value,
            'minutesActual': _minutes(f['actualStart'], f['actualEnd']),
            // Only the items that belong to this session type are kept, with the
            // material items stored as the NA they count as.
            'scores': {
              for (final i in itemsFor(type))
                i.code: effectiveScore(
                  i.code,
                  scores,
                  noMaterials: _noMaterials,
                ),
            },
            'notes': {
              for (final e in notes.entries)
                if (e.value.isNotEmpty) e.key: e.value,
            },
            'coaching': {
              for (final k in coachingKeys)
                if (f[k] != null) k: f[k],
            },
          },
          observer: me,
          now: now,
        );
    if (!mounted) return;
    context.go('/home/admin/teachers/${teacher.id}/observations/$id');
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentEducatorProvider);
    final teacher = ref.watch(educatorDirectoryProvider)[widget.teacherId];
    final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
    if (me == null || teacher == null) {
      return HeaderScaffold(
        title: 'Observe a lesson',
        body: Text('This teacher was not found.', style: AppText.body()),
      );
    }
    final school = schools
        .where((s) => teacher.schoolIds.contains(s.id))
        .firstOrNull;
    if (!canObserve(me) || school == null) {
      return HeaderScaffold(
        title: 'Observe a lesson',
        body: Text(
          'Lessons are observed by Sawa mentors and program coordinators.',
          style: AppText.body(),
        ),
      );
    }
    final type = f['sessionType'] as String?;
    final present =
        ((f['girlsPresent'] as int?) ?? 0) + ((f['boysPresent'] as int?) ?? 0);
    final registered = f['registered'] as int?;
    final problems = _problems();
    final codes = [for (final i in itemsFor(type)) i.code];

    return HeaderScaffold(
      title: 'Observe a lesson',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(
            'A. Cover',
            hint:
                'Fill sections A and B during the lesson. Sit at the back; '
                'do not help, prompt or correct.',
            [
              const SizedBox(height: 8),
              Text(
                '${teacher.fullName} · ${school.name}',
                style: AppText.body(AppText.medium),
              ),
              Text(
                DateFormat('EEEE d MMMM y').format(ref.read(clockProvider)()),
                style: AppText.small().copyWith(color: AppColors.neutral500),
              ),
              _text('classStream', 'Grade / class and stream'),
              _text('cycle', 'Cycle (for example 2027-C1)'),
              _text('visitNo', 'Visit number this cycle', number: true),
              _label('Programme and session type'),
              _choice(
                'sessionType',
                sessionTypes.keys.toList(),
                labels: {
                  for (final e in sessionTypes.entries) e.key: e.value.$1,
                },
              ),
              _label('Literacy level groups present today'),
              _many('litGroups', literacyGroups),
              _label('Numeracy level groups present today'),
              _many('numGroups', numeracyGroups),
              _label('Learners at the start of the session'),
              Row(
                children: [
                  Expanded(child: _text('girlsPresent', 'Girls', number: true)),
                  const SizedBox(width: 8),
                  Expanded(child: _text('boysPresent', 'Boys', number: true)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _text('registered', 'Registered', number: true),
                  ),
                ],
              ),
              if (registered != null && registered > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Attendance today: $present of $registered '
                    '(${(present * 100 / registered).round()}%). A snapshot of this lesson only.',
                    style: AppText.small(),
                  ),
                ),
              _label('Timing'),
              Row(
                children: [
                  _time('plannedStart', 'Planned start'),
                  const SizedBox(width: 8),
                  _time('plannedEnd', 'Planned end'),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _time('actualStart', 'Actual start'),
                  const SizedBox(width: 8),
                  _time('actualEnd', 'Actual end'),
                ],
              ),
              if (_minutes(f['actualStart'], f['actualEnd']) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Minutes used: ${_minutes(f['actualStart'], f['actualEnd'])}'
                    '${_minutes(f['plannedStart'], f['plannedEnd']) == null ? '' : ' of ${_minutes(f['plannedStart'], f['plannedEnd'])} planned'}',
                    style: AppText.small(),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: _text(
                      'sessionsPlanned',
                      'Sessions planned this week',
                      number: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _text(
                      'sessionsDelivered',
                      'Delivered',
                      number: true,
                    ),
                  ),
                ],
              ),
              _label('Plan and materials'),
              _yesNo('planAvailable', 'Session plan available'),
              _yesNo('planForLevel', 'Session plan is for today’s level'),
              _yesNo(
                'materialsAvailable',
                'Teaching and learning materials available',
              ),
              _yesNo('materialsEnough', 'Enough materials for every learner'),
              _yesNo('registerMarked', 'Learner register present and marked'),
              _label('Does today’s activity need physical materials?'),
              _choice('needsMaterials', const ['Yes', 'Partly', 'No']),
              if (_noMaterials)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'TP3, TP6, LB9 and TC4 are scored NA. A teacher is never '
                    'marked down for not using materials the activity does not need.',
                    style: AppText.small(),
                  ),
                )
              else ...[
                _label('Materials in use (tick all seen)'),
                _many('materialsUsed', materialsList),
              ],
              _text(
                'noMaterialActivities',
                'Activities without materials used today',
              ),
            ],
          ),
          _section(
            'B. Session snapshots',
            hint:
                'Counts, not judgements. At each snapshot look up for 10 '
                'seconds. On task: Few is under 25%, Some 25 to 75%, Most over 75%.',
            [
              for (final (n, moment) in const [
                (1, 'about 5 minutes in'),
                (2, 'about halfway'),
                (3, 'near the end'),
              ]) ...[
                _label('Snapshot $n: $moment'),
                _dropdown(
                  'snap${n}Primary',
                  'Primary activity (what most learners are doing)',
                  activityCodes,
                ),
                _dropdown(
                  'snap${n}Secondary',
                  'Secondary activity, if different',
                  activityCodes,
                ),
                _dropdown('snap${n}Teacher', 'Teacher is', teacherIsCodes),
                const SizedBox(height: 8),
                _choice('snap${n}OnTask', onTaskCodes),
                _text('snap${n}Note', 'Short note'),
              ],
              _label('Tallies (count each learner once)'),
              Row(
                children: [
                  Expanded(
                    child: _text(
                      'girlsMaterials',
                      'Girls who handle materials',
                      number: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _text(
                      'boysMaterials',
                      'Boys who handle materials',
                      number: true,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: _text(
                      'answerIndividually',
                      'Answer individually',
                      number: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _text(
                      'askQuestion',
                      'Ask the teacher a question',
                      number: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Score sections C, D and E after the lesson ends. Score only '
              'what you saw in this lesson: 0 not observed, 1 emerging, 2 '
              'adequate, 3 strong. Use NA only when there was no valid '
              'opportunity; score 0 when the opportunity was there and the '
              'practice did not happen.',
              style: AppText.small(),
            ),
          ),
          for (final d in teacherPractice)
            _section('${d.code}. ${d.title}', [
              for (final i in d.items) _item(i),
            ]),
          for (final d in learnerBehaviour)
            _section(
              '${d.code}. ${d.title}',
              hint: 'What learners did. Score the class as a whole.',
              [for (final i in d.items) _item(i)],
            ),
          if (type == null)
            _section('E. Intervention fidelity', [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Choose the session type in section A to see the items for it.',
                  style: AppText.small(),
                ),
              ),
            ])
          else
            for (final d in fidelityFor(type))
              _section('E. ${d.title}', [for (final i in d.items) _item(i)]),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ScoreSummary(
              scores: scores,
              sessionType: type,
              noMaterials: _noMaterials,
            ),
          ),
          _section(
            'F. Coaching feedback and action plan',
            hint:
                'Fill this in with the teacher, out loud: the previous '
                'action first, then strengths, then one priority.',
            [
              _text('previousAction', 'Previous action (what was agreed)'),
              _label('Status of the previous action'),
              _choice('previousStatus', previousActionStatuses),
              _text('wentWell1', 'What went well today (1)', lines: 2),
              _dropdown('wentWell1Code', 'Item code', codes),
              _text('wentWell2', 'What went well today (2)', lines: 2),
              _dropdown('wentWell2Code', 'Item code', codes),
              _text('priority', 'ONE priority practice to improve', lines: 2),
              _dropdown('priorityCode', 'Item code', codes),
              _text(
                'priorityEvidence',
                'Evidence from today’s lesson',
                lines: 2,
              ),
              _text('teacherWill', 'Teacher will…', lines: 2),
              _date('teacherWillBy', 'Teacher’s deadline'),
              _text('mentorWill', 'Mentor will…', lines: 2),
              _date('mentorWillBy', 'Mentor’s deadline'),
              _text('supportNeeded', 'Support or materials needed…', lines: 2),
              _label(
                'Does this visit raise an issue that needs follow-up beyond the teacher and mentor?',
              ),
              _choice('issue', const ['No', 'Yes']),
              if (f['issue'] == 'Yes') ...[
                _dropdown('issueCategory', 'Category', issueCategories),
                _dropdown('issueStage', 'Escalation stage', escalationStages),
              ],
              _label(
                'A child-protection concern was reported to Sawa’s designated person today',
              ),
              _choice('safeguarding', const ['No', 'Yes']),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Do not write any details of a safeguarding concern here.',
                  style: AppText.xSmall().copyWith(color: AppColors.error500),
                ),
              ),
              _date('nextReview', 'Next review date (usually 2 to 3 weeks)'),
            ],
          ),
          if (_showErrors && problems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                key: const Key('obs-problems'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final p in problems)
                    Text(
                      '• $p',
                      style: AppText.small().copyWith(
                        color: AppColors.error500,
                      ),
                    ),
                ],
              ),
            ),
          FilledButton(
            key: const Key('obs-submit'),
            onPressed: _saving ? null : () => _submit(me, teacher, school.id),
            child: const Text('Submit observation'),
          ),
          const SizedBox(height: 8),
          Text(
            'The teacher is notified and can see this record in their profile.',
            textAlign: TextAlign.center,
            style: AppText.xSmall().copyWith(color: AppColors.neutral500),
          ),
        ],
      ),
    );
  }
}

/// A saved observation: the result and the coaching record. This is what the
/// teacher sees in their profile, and what the observer sees after saving.
class ObservationViewScreen extends ConsumerWidget {
  const ObservationViewScreen({
    super.key,
    required this.observationId,
    this.teacherId,
  });
  final String observationId;

  /// Set when a supervisor is looking at a teacher's record; null for the
  /// teacher's own.
  final String? teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentEducatorProvider);
    final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
    final teacher = teacherId == null
        ? me
        : ref.watch(educatorDirectoryProvider)[teacherId];
    final schoolId = schools
        .where((s) => teacher?.schoolIds.contains(s.id) ?? false)
        .firstOrNull
        ?.id;
    final list = teacherId == null
        ? ref.watch(myObservationsProvider)
        : schoolId == null
        ? const AsyncValue<List<Observation>>.loading()
        : ref.watch(
            observationsProvider((teacherId: teacherId!, schoolId: schoolId)),
          );
    final o = list.value?.where((x) => x.id == observationId).firstOrNull;
    if (o == null) {
      return HeaderScaffold(
        title: 'Observation',
        body: Text(
          list.hasValue ? 'This record was not found.' : 'Loading…',
          style: AppText.body(),
        ),
      );
    }
    final c = o.coaching;
    String day(Object? iso) => iso == null
        ? ''
        : ' (by ${DateFormat('d MMM y').format(DateTime.parse('$iso'))})';
    Widget fact(String label, Object? value) =>
        value == null || '$value'.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppText.xSmall().copyWith(color: AppColors.neutral500),
                ),
                Text('$value', style: AppText.body()),
              ],
            ),
          );

    return HeaderScaffold(
      title: 'Observation',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('EEEE d MMMM y').format(o.date),
                  style: AppText.body(AppText.medium),
                ),
                Text(
                  '${sessionTypes[o.sessionType]?.$1 ?? ''} · observed by ${o.observerName}',
                  style: AppText.small().copyWith(color: AppColors.neutral500),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ScoreSummary(
            scores: o.scores,
            sessionType: o.sessionType,
            noMaterials: o.noMaterials,
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Coaching feedback and actions', style: AppText.h7()),
                fact('Previous action', c['previousAction']),
                fact('Status of previous action', c['previousStatus']),
                fact(
                  'What went well',
                  [
                    c['wentWell1'],
                    c['wentWell2'],
                  ].where((x) => x != null && '$x'.isNotEmpty).join('\n'),
                ),
                fact(
                  'One priority to improve${c['priorityCode'] == null ? '' : ' (${c['priorityCode']})'}',
                  c['priority'],
                ),
                fact('Evidence', c['priorityEvidence']),
                fact(
                  'Teacher will',
                  c['teacherWill'] == null
                      ? null
                      : '${c['teacherWill']}${day(c['teacherWillBy'])}',
                ),
                fact(
                  'Mentor will',
                  c['mentorWill'] == null
                      ? null
                      : '${c['mentorWill']}${day(c['mentorWillBy'])}',
                ),
                fact('Support or materials needed', c['supportNeeded']),
                fact(
                  'Next review',
                  c['nextReview'] == null
                      ? null
                      : DateFormat('d MMM y')
                            .format(DateTime.parse('${c['nextReview']}')),
                ),
                // Issues beyond the teacher and mentor are for supervisors.
                if (teacherId != null && c['issue'] == 'Yes')
                  fact(
                    'Issue needing follow-up',
                    '${c['issueCategory']} · stage ${c['issueStage'] ?? '0 Teacher and mentor'}',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A teacher's observation records, as a list of cards.
class ObservationList extends StatelessWidget {
  const ObservationList({super.key, required this.items, required this.onOpen});
  final List<Observation> items;
  final void Function(Observation) onOpen;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final o in items)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: AppCard(
            key: Key('observation-${o.id}'),
            onTap: () => onOpen(o),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('d MMM y').format(o.date),
                        style: AppText.body(AppText.medium),
                      ),
                      Text(
                        '${o.outcome.label} · ${_percent(o.practice)}',
                        style: AppText.small().copyWith(
                          color: _outcomeColor(o.outcome),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Symbols.chevron_right_rounded),
              ],
            ),
          ),
        ),
    ],
  );
}
