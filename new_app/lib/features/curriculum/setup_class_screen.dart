import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';
import '../common/student_picker.dart';

/// Figma: "Curriculum / Set up a class" (class info, students, goal, confirm)
/// and "Confirm - 2" (class is all set).
class SetupClassScreen extends ConsumerStatefulWidget {
  const SetupClassScreen({super.key});

  @override
  ConsumerState<SetupClassScreen> createState() => _SetupClassScreenState();
}

class _SetupClassScreenState extends ConsumerState<SetupClassScreen> {
  static const _steps = ['Class info', 'Student', 'Goal', 'Set up'];

  int _step = 0;
  bool _showErrors = false;
  bool _saving = false;
  SchoolClass? _created;

  int? _term;
  int? _year;
  DateTime? _startDate;
  Subject? _subject;
  ClassSession? _session;
  final _levels = <String>{};
  final _studentIds = <String>[];
  final _goal = TextEditingController();

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  bool get _infoComplete =>
      _term != null &&
      _year != null &&
      _startDate != null &&
      _subject != null &&
      _session != null &&
      _levels.isNotEmpty;

  String? _err(bool missing, String what) =>
      _showErrors && missing ? 'Please select a $what' : null;

  void _continue() {
    if (_step == 0 && !_infoComplete) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _step++);
  }

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _create(Educator educator) async {
    setState(() => _saving = true);
    final c = await ref
        .read(teachingRepositoryProvider)
        .createClass(
          teacher: educator,
          year: _year!,
          term: _term!,
          startDate: _startDate!,
          subject: _subject!,
          session: _session!,
          levels: [
            for (final l in _subject!.levels)
              if (_levels.contains(l)) l,
          ],
          studentIds: List.of(_studentIds),
          termGoal: _goal.text,
        );
    ref.read(selectedClassIdProvider.notifier).select(c.id);
    if (mounted) {
      setState(() {
        _created = c;
        _saving = false;
      });
    }
  }

  void _reset() => setState(() {
    _created = null;
    _step = 0;
    _showErrors = false;
    _term = _year = null;
    _startDate = null;
    _subject = null;
    _session = null;
    _levels.clear();
    _studentIds.clear();
    _goal.clear();
  });

  @override
  Widget build(BuildContext context) {
    final educator = ref.watch(currentEducatorProvider);
    if (educator == null) return const SizedBox.shrink();

    if (educator.schoolIds.isEmpty) {
      return HeaderScaffold(
        title: 'Set up a class',
        body: Text(
          'Your account is not assigned to a school, so it cannot hold a '
          'class. Classes are set up by teachers.',
          style: AppText.body(),
        ),
      );
    }
    if (_created != null) return _done(_created!);

    final schoolId = educator.schoolIds.first;
    final school =
        ref.watch(schoolStudentsProvider(schoolId)).value ?? const <Student>[];
    final byId = {for (final s in school) s.id: s};

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step--);
      },
      child: HeaderScaffold(
        title: 'Set up a class',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StepHeader(labels: _steps, current: _step),
            const SizedBox(height: 28),
            ...switch (_step) {
              0 => _info(),
              1 => _students(schoolId, school, byId),
              2 => _goalStep(),
              _ => _confirm(byId),
            },
            const SizedBox(height: 32),
            StepButtons(
              continueKey: const Key('setup-continue'),
              onBack: _step == 0 ? null : () => setState(() => _step--),
              onContinue: _saving
                  ? null
                  : _step == 3
                  ? () => _create(educator)
                  : _continue,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _heading(String title, String text) => [
    Text(title, style: AppText.h5()),
    const SizedBox(height: 8),
    Text(text, style: AppText.body()),
    const SizedBox(height: 24),
  ];

  Widget _tip(String text) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      text,
      style: AppText.small().copyWith(color: AppColors.neutral500),
    ),
  );

  List<Widget> _info() {
    final now = ref.read(clockProvider)();
    return [
      ..._heading(
        'Add a class information',
        'Input a class information assigned to you for upcoming term.',
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AppDropdown<int>(
              key: const Key('setup-term'),
              label: 'Term',
              hint: 'Select',
              value: _term,
              items: const [1, 2, 3],
              itemLabel: (t) => 'Term $t',
              errorText: _err(_term == null, 'Term'),
              onChanged: (v) => setState(() => _term = v),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: AppDropdown<int>(
              key: const Key('setup-year'),
              label: 'Year',
              hint: 'Select',
              value: _year,
              items: [now.year - 1, now.year, now.year + 1],
              itemLabel: (y) => '$y',
              errorText: _err(_year == null, 'Year'),
              onChanged: (v) => setState(() => _year = v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      PickerField(
        key: const Key('setup-start'),
        label: 'Start date',
        hint: 'Select date',
        value: _startDate == null
            ? null
            : DateFormat('MMMM d, y').format(_startDate!),
        errorText: _err(_startDate == null, 'Start date'),
        onTap: _pickDate,
      ),
      const SizedBox(height: 24),
      AppDropdown<Subject>(
        key: const Key('setup-subject'),
        label: 'Subject',
        hint: 'Select a subject',
        value: _subject,
        items: Subject.values,
        itemLabel: (s) => s.label,
        errorText: _err(_subject == null, 'Subject'),
        onChanged: (v) => setState(() {
          _subject = v;
          _levels.clear();
        }),
      ),
      _tip(
        '*Tip: Remember to create separate classes for each subject, like '
        'one for Literacy and another for Numeracy.',
      ),
      const SizedBox(height: 24),
      AppDropdown<ClassSession>(
        key: const Key('setup-session'),
        label: 'Class time',
        hint: 'Select morning or noon',
        value: _session,
        items: ClassSession.values,
        itemLabel: (s) =>
            s == ClassSession.morning ? 'AM - Morning' : 'PM - Afternoon',
        errorText: _err(_session == null, 'Class time'),
        onChanged: (v) => setState(() => _session = v),
      ),
      const SizedBox(height: 24),
      FieldLabel(
        'Level of students',
        error: _showErrors && _levels.isEmpty && _subject != null,
      ),
      if (_subject == null)
        Text(
          'Select a subject first.',
          style: AppText.small().copyWith(color: AppColors.neutral500),
        )
      else
        Wrap(
          spacing: 8,
          children: [
            for (final l in _subject!.levels)
              FilterChip(
                key: Key('setup-level-$l'),
                label: Text(l),
                selected: _levels.contains(l),
                selectedColor: AppColors.primary100,
                checkmarkColor: AppColors.primary500,
                onSelected: (on) =>
                    setState(() => on ? _levels.add(l) : _levels.remove(l)),
              ),
          ],
        ),
      if (_showErrors && _subject != null && _levels.isEmpty)
        Text(
          'Please select a Level of students',
          style: AppText.xSmall().copyWith(color: AppColors.error500),
        ),
    ];
  }

  List<Widget> _students(
    String schoolId,
    List<Student> school,
    Map<String, Student> byId,
  ) => [
    ..._heading(
      'Add students',
      'Add students for the class by searching the student’s full name.',
    ),
    StudentSearchField(
      label: 'Search student',
      hint: 'Type student name',
      candidates: school.where((s) => !_studentIds.contains(s.id)).toList(),
      onPick: (s) => setState(() => _studentIds.add(s.id)),
      onCreate: (name) async {
        final s = await ref
            .read(teachingRepositoryProvider)
            .createStudent(schoolId: schoolId, fullName: name);
        if (mounted) setState(() => _studentIds.add(s.id));
      },
    ),
    if (_studentIds.isEmpty)
      _tip(
        '*Tip: You can skip this step for now and add students by '
        'editing class before planning daily agenda.',
      )
    else ...[
      const SizedBox(height: 24),
      _count(_studentIds.length),
      for (final id in _studentIds)
        StudentRow(
          name: byId[id]?.fullName ?? '…',
          onRemove: () => setState(() => _studentIds.remove(id)),
        ),
    ],
  ];

  Widget _count(int n) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$n',
          style: AppText.small(AppText.bold)
              .copyWith(color: AppColors.primary500),
        ),
        TextSpan(
          text: ' Students added',
          style: AppText.small().copyWith(color: AppColors.neutral500),
        ),
      ],
    ),
  );

  List<Widget> _goalStep() => [
    ..._heading(
      'Add a goal of the term',
      'Input a goal sentence of the term for this class.',
    ),
    TextField(
      key: const Key('setup-goal'),
      controller: _goal,
      minLines: 4,
      maxLines: 6,
      textCapitalization: TextCapitalization.sentences,
      style: AppText.body(),
      decoration: const InputDecoration(hintText: 'Type your goal statement'),
    ),
    _tip(
      '*Tip: You can skip this step for now and add a goal of the term '
      'after setting up a class.',
    ),
  ];

  List<Widget> _confirm(Map<String, Student> byId) {
    Widget section(String title, int step) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppText.h6())),
          TextButton.icon(
            onPressed: () => setState(() => _step = step),
            icon: const Icon(Symbols.edit_rounded, size: 16),
            label: const Text('Edit'),
          ),
        ],
      ),
    );
    Widget fact(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppText.xSmall(AppText.bold)
                .copyWith(color: AppColors.primary500),
          ),
          Text(value, style: AppText.body()),
        ],
      ),
    );

    return [
      ..._heading(
        'Confirm to set up a class',
        'Please review and confirm to set up a class as below.',
      ),
      section('Class information', 0),
      AppCard(
        child: Column(
          children: [
            Row(
              children: [
                fact('Term', 'Term $_term, $_year'),
                fact('Start date', DateFormat('MMMM d, y').format(_startDate!)),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                fact('Subject', _subject!.label),
                fact('Class time', _session!.shortLabel),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                fact(
                  'Level of students',
                  [
                    for (final l in _subject!.levels)
                      if (_levels.contains(l)) l,
                  ].join(', '),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      section('Students', 1),
      _count(_studentIds.length),
      for (final id in _studentIds) StudentRow(name: byId[id]?.fullName ?? '…'),
      const SizedBox(height: 24),
      section('Goal of the term', 2),
      AppCard(
        child: Text(
          _goal.text.trim().isEmpty ? 'No goal added yet.' : _goal.text.trim(),
          style: AppText.body(),
        ),
      ),
    ];
  }

  Widget _done(SchoolClass c) => HeaderScaffold(
    title: 'Curriculum',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const Center(
          child: IconBadge.primary(
            icon: Symbols.check_circle_rounded,
            size: 96,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Class is all set',
          textAlign: TextAlign.center,
          style: AppText.h5(),
        ),
        const SizedBox(height: 8),
        Text(
          '${c.subject.label} class for ${c.termLabel}\nhas been created.',
          textAlign: TextAlign.center,
          style: AppText.body(),
        ),
        const SizedBox(height: 28),
        FilledButton(
          key: const Key('setup-go-plan'),
          onPressed: () => context.go('/curriculum'),
          child: const Text('Go to lesson plan'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _reset,
          child: const Text('Set up another class'),
        ),
      ],
    ),
  );
}
