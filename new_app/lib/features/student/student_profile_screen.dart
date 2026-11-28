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
import '../curriculum/curriculum_screen.dart' show weekRangeLabel;

/// Everything the profile pages need about one student in the current class.
class StudentView {
  StudentView({
    required this.student,
    required this.schoolClass,
    required this.groups,
    required this.attendance,
    required this.assessments,
    required this.objectives,
    required this.activities,
    required this.notes,
  });

  final Student student;
  final SchoolClass schoolClass;

  /// Groups the student is in.
  final List<StudentGroup> groups;
  final List<StudentAttendance> attendance;
  final List<Assessment> assessments;

  /// Objectives that have at least one activity for the student's groups.
  final List<WeeklyObjective> objectives;
  final List<DailyActivity> activities;
  final List<ProgressNote> notes;

  int get daysPresent =>
      attendance.where((a) => a.status == AttendanceStatus.present).length;
  int get daysRecorded => attendance.length;

  Assessment? assessment(AssessmentKind kind) =>
      assessments.where((a) => a.kind == kind).firstOrNull;

  List<DailyActivity> activitiesFor(String objectiveId) =>
      activities.where((a) => a.objectiveId == objectiveId).toList();

  /// An objective counts as completed once every activity under it is done.
  bool completed(WeeklyObjective o) {
    final list = activitiesFor(o.id);
    return list.isNotEmpty && list.every((a) => a.done);
  }

  int get objectivesCompleted => objectives.where(completed).length;
}

final studentViewProvider = Provider.family<StudentView?, String>((
  ref,
  studentId,
) {
  final c = ref.watch(currentClassProvider);
  if (c == null) return null;
  final student = ref
      .watch(classStudentsProvider)
      .where((s) => s.id == studentId)
      .firstOrNull;
  if (student == null) return null;
  final groups =
      (ref.watch(groupsProvider(c.id)).value ?? const <StudentGroup>[])
          .where((g) => g.deletedOn == null && g.studentIds.contains(studentId))
          .toList();
  final groupIds = groups.map((g) => g.id).toSet();
  final activities =
      (ref.watch(activitiesProvider(c.id)).value ?? const <DailyActivity>[])
          .where((a) => groupIds.contains(a.groupId))
          .toList();
  final withWork = activities.map((a) => a.objectiveId).toSet();
  return StudentView(
    student: student,
    schoolClass: c,
    groups: groups,
    attendance:
        (ref.watch(attendanceProvider(c.id)).value ??
                const <StudentAttendance>[])
            .where((a) => a.studentId == studentId)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date)),
    assessments:
        (ref.watch(assessmentsProvider(c.id)).value ?? const <Assessment>[])
            .where((a) => a.studentId == studentId)
            .toList(),
    objectives:
        (ref.watch(objectivesProvider(c.id)).value ?? const <WeeklyObjective>[])
            .where((o) => withWork.contains(o.id))
            .toList(),
    activities: activities,
    notes:
        (ref.watch(progressNotesProvider(c.id)).value ?? const <ProgressNote>[])
            .where((n) => n.studentId == studentId)
            .toList(),
  );
});

Widget _missing(String title) => HeaderScaffold(
  title: title,
  body: Text(
    'This student is not in the class in view.',
    style: AppText.body(),
  ),
);

int? ageOn(DateTime? birth, DateTime today) {
  if (birth == null) return null;
  var age = today.year - birth.year;
  if (today.month < birth.month ||
      (today.month == birth.month && today.day < birth.day)) {
    age--;
  }
  return age;
}

/// Figma: "Student / Individual student profile".
class StudentProfileScreen extends ConsumerWidget {
  const StudentProfileScreen({super.key, required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(studentViewProvider(studentId));
    if (v == null) return _missing('Student profile');
    final s = v.student;
    final age = ageOn(s.dateOfBirth, ref.watch(clockProvider)());
    final baseline = v.assessment(AssessmentKind.baseline);
    final endline = v.assessment(AssessmentKind.endline);

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: AppText.small(AppText.medium)),
          ),
          Expanded(child: Text(value, style: AppText.small())),
        ],
      ),
    );

    return HeaderScaffold(
      title: 'Student profile',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Row(
              children: [
                const IconBadge.primary(icon: Symbols.person_rounded, size: 52),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.fullName, style: AppText.body(AppText.medium)),
                      Text(
                        [
                          if (v.groups.isNotEmpty)
                            v.groups.map((g) => g.name).join(', '),
                          if (v.schoolClass.levels.isNotEmpty)
                            v.schoolClass.levels.join(', '),
                        ].join(' | '),
                        style: AppText.small(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                fact(
                  'Birthdate',
                  s.dateOfBirth == null
                      ? '–'
                      : DateFormat('dd/MM/y').format(s.dateOfBirth!),
                ),
                fact('Age', age == null ? '–' : '$age years old'),
                fact('Gender', s.gender ?? '–'),
                fact('Grade', s.grade == null ? '–' : 'Grade ${s.grade}'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MenuCard(
            key: const Key('profile-attendance'),
            badge: const IconBadge.jade(icon: Symbols.how_to_reg_rounded),
            title: 'Attendance',
            subtitle: Text('${v.daysPresent}/${v.daysRecorded} Days presented'),
            onTap: () => context.go('/student/profile/$studentId/attendance'),
          ),
          const SizedBox(height: 12),
          MenuCard(
            key: const Key('profile-assessments'),
            badge: const IconBadge.pink(icon: Symbols.finance_rounded),
            title: 'Assessments',
            subtitle: Text(
              endline != null
                  ? 'Endline: ${endline.level}'
                  : baseline != null
                  ? 'Baseline: ${baseline.level}'
                  : 'None completed',
            ),
            onTap: () => context.go('/student/profile/$studentId/assessments'),
          ),
          const SizedBox(height: 12),
          MenuCard(
            key: const Key('profile-progress'),
            badge: const IconBadge(
              icon: Symbols.flag_rounded,
              background: AppColors.error100,
              foreground: AppColors.error500,
            ),
            title: 'Progress',
            subtitle: Text(
              '${v.objectivesCompleted}/${v.objectives.length} Objectives completed',
            ),
            onTap: () => context.go('/student/profile/$studentId/progress'),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.value});
  final double value;
  static const double size = 84;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CircularProgressIndicator(
            value: value,
            strokeWidth: 8,
            strokeCap: StrokeCap.round,
            backgroundColor: AppColors.primary50,
            color: AppColors.accent500,
          ),
        ),
        Text('${(value * 100).round()}%', style: AppText.body(AppText.medium)),
      ],
    ),
  );
}

/// Figma: "Student / Individual student profile / Attendance".
/// The month calendar in the design is shown here as a dated list.
class StudentAttendanceScreen extends ConsumerWidget {
  const StudentAttendanceScreen({super.key, required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(studentViewProvider(studentId));
    if (v == null) return _missing('Attendance');
    final absent = v.daysRecorded - v.daysPresent;

    Widget legend(Color c, String label, int n) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          CircleAvatar(radius: 5, backgroundColor: c),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: AppText.small())),
          Text('$n', style: AppText.small()),
        ],
      ),
    );

    return HeaderScaffold(
      title: 'Attendance',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Student summary', style: AppText.body(AppText.medium)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _Ring(
                      value: v.daysRecorded == 0
                          ? 0
                          : v.daysPresent / v.daysRecorded,
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        children: [
                          legend(
                            AppColors.accent500,
                            'Days Present',
                            v.daysPresent,
                          ),
                          legend(AppColors.error500, 'Days Absent', absent),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (v.attendance.isEmpty)
            Text(
              'No attendance has been recorded for ${v.student.firstName} yet.',
              style: AppText.body(),
            ),
          for (final a in v.attendance)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 5,
                      backgroundColor: a.status == AttendanceStatus.present
                          ? AppColors.accent500
                          : AppColors.error500,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        DateFormat('EEE, MMM d, y').format(a.date),
                        style: AppText.body(),
                      ),
                    ),
                    Text(
                      a.status == AttendanceStatus.present
                          ? 'Present'
                          : 'Absent',
                      style: AppText.small().copyWith(
                        color: AppColors.neutral500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Figma: "Student / Individual student profile / Assessments".
/// Records the level reached at baseline and endline. The design's
/// "Story-Level Questions" block is not built: its questions are not defined.
class StudentAssessmentsScreen extends ConsumerWidget {
  const StudentAssessmentsScreen({super.key, required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(studentViewProvider(studentId));
    final educator = ref.watch(currentEducatorProvider);
    if (v == null || educator == null) return _missing('Assessments');
    final levels = v.schoolClass.subject.levels;
    final name = v.student.firstName;
    final viewMode = ref.watch(isViewModeProvider);

    Future<void> take(AssessmentKind kind) async {
      final level = await showMenuSheet<String>(
        context,
        title: 'Level reached',
        items: [
          for (final l in levels) (label: l, value: l, destructive: false),
        ],
      );
      if (level == null) return;
      await ref
          .read(teachingRepositoryProvider)
          .saveAssessment(
            schoolClass: v.schoolClass,
            studentId: studentId,
            kind: kind,
            level: level,
            recordedBy: educator.id,
            now: ref.read(clockProvider)(),
          );
    }

    List<Widget> section(AssessmentKind kind, String title) {
      final a = v.assessment(kind);
      final key = kind.name;
      if (a == null) {
        return [
          Text(title, style: AppText.h5()),
          const SizedBox(height: 8),
          Text(
            '$name’s ${title.toLowerCase()} level has not been assessed yet.',
            style: AppText.small(),
          ),
          const SizedBox(height: 16),
          if (!viewMode)
            FilledButton(
              key: Key('assess-$key'),
              onPressed: () => take(kind),
              child: Text('Take ${title.toLowerCase()} assessment'),
            ),
        ];
      }
      final index = levels.indexOf(a.level);
      return [
        Row(
          children: [
            Text(title, style: AppText.h5()),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary50,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.primary100),
                  ),
                  child: Text(
                    a.level.toUpperCase(),
                    key: Key('assess-$key-level'),
                    style: AppText.small(AppText.bold)
                        .copyWith(color: AppColors.primary500),
                  ),
                ),
              ),
            ),
            const Spacer(),
            if (!viewMode)
              TextButton.icon(
                onPressed: () => take(kind),
                icon: const Icon(Symbols.edit_rounded, size: 16),
                label: const Text('Edit'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${v.schoolClass.subject.label} learning levels',
                style: AppText.body(AppText.medium),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < levels.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Text(
                                  levels[i],
                                  style:
                                      AppText.small(
                                        i >= index
                                            ? AppText.medium
                                            : AppText.regular,
                                      ).copyWith(
                                        color: i >= index
                                            ? AppColors.primary500
                                            : AppColors.neutral500,
                                      ),
                                ),
                                const SizedBox(width: 8),
                                if (i < index)
                                  const Icon(
                                    Symbols.check_rounded,
                                    size: 16,
                                    color: AppColors.neutral500,
                                  ),
                                if (i == index)
                                  const CircleAvatar(
                                    radius: 4,
                                    backgroundColor: AppColors.accent500,
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  _Ring(value: (index + 1) / levels.length),
                ],
              ),
            ],
          ),
        ),
      ];
    }

    return HeaderScaffold(
      title: 'Assessments',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...section(AssessmentKind.baseline, 'Baseline'),
          const SizedBox(height: 32),
          ...section(AssessmentKind.endline, 'Endline'),
        ],
      ),
    );
  }
}

/// Figma: "Student / Individual student profile / Progress" and
/// "Add progress".
class StudentProgressScreen extends ConsumerWidget {
  const StudentProgressScreen({super.key, required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(studentViewProvider(studentId));
    final educator = ref.watch(currentEducatorProvider);
    if (v == null || educator == null) return _missing('Progress');
    final c = v.schoolClass;
    final currentWeek = c.weekOf(ref.watch(clockProvider)());
    final viewMode = ref.watch(isViewModeProvider);

    Future<void> addProgress(int week, ProgressNote? existing) async {
      final result = await showModalBottomSheet<(ProgressStatus, String)>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: AppColors.neutral100,
        builder: (_) => _ProgressForm(existing: existing),
      );
      if (result == null) return;
      await ref
          .read(teachingRepositoryProvider)
          .saveProgressNote(
            classId: c.id,
            studentId: studentId,
            week: week,
            status: result.$1,
            remarks: result.$2,
            recordedBy: educator.id,
            now: ref.read(clockProvider)(),
          );
    }

    return HeaderScaffold(
      title: 'Progress',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var w = 1; w <= c.weeks; w++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Builder(
                builder: (context) {
                  final list = v.objectives.where((o) => o.week == w).toList();
                  final done = list.where(v.completed).length;
                  final note = v.notes.where((n) => n.week == w).firstOrNull;
                  return AppCard(
                    padding: EdgeInsets.zero,
                    child: Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        key: Key('progress-week-$w'),
                        initiallyExpanded: w == (currentWeek ?? 1),
                        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          16,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                        title: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'WEEK $w',
                                style: AppText.small(AppText.bold)
                                    .copyWith(color: AppColors.primary500),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                weekRangeLabel(c, w),
                                style: AppText.xSmall(),
                              ),
                            ),
                          ],
                        ),
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Symbols.checklist_rounded,
                                size: 18,
                                color: AppColors.primary500,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '$done/${list.length} Completed',
                                  style: AppText.small(AppText.medium)
                                      .copyWith(color: AppColors.primary500),
                                ),
                              ),
                              if (!viewMode)
                                FilledButton(
                                  key: Key('progress-add-$w'),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    textStyle: AppText.xSmall(AppText.medium),
                                  ),
                                  onPressed: () => addProgress(w, note),
                                  child: Text(
                                    note == null
                                        ? 'Add progress'
                                        : 'Edit progress',
                                  ),
                                ),
                            ],
                          ),
                          if (note != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.primary50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    note.status.label,
                                    key: Key('progress-status-$w'),
                                    style: AppText.small(AppText.bold),
                                  ),
                                  if (note.remarks.isNotEmpty)
                                    Text(note.remarks, style: AppText.small()),
                                ],
                              ),
                            ),
                          ],
                          if (list.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                'No activities planned for this student this week.',
                                style: AppText.small().copyWith(
                                  color: AppColors.neutral500,
                                ),
                              ),
                            ),
                          for (final o in list)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    Symbols.flag_rounded,
                                    size: 18,
                                    fill: 1,
                                    color: v.completed(o)
                                        ? AppColors.error100
                                        : AppColors.error500,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      o.text,
                                      style: AppText.small().copyWith(
                                        color: v.completed(o)
                                            ? AppColors.neutral400
                                            : AppColors.black,
                                      ),
                                    ),
                                  ),
                                  if (v.completed(o))
                                    const Icon(
                                      Symbols.check_rounded,
                                      size: 18,
                                      color: AppColors.neutral400,
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ProgressForm extends StatefulWidget {
  const _ProgressForm({this.existing});
  final ProgressNote? existing;

  @override
  State<_ProgressForm> createState() => _ProgressFormState();
}

class _ProgressFormState extends State<_ProgressForm> {
  late ProgressStatus? _status = widget.existing?.status;
  late final _remarks = TextEditingController(
    text: widget.existing?.remarks ?? '',
  );
  bool _showError = false;

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      16,
      0,
      16,
      16 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdown<ProgressStatus>(
          key: const Key('progress-status'),
          label: 'Progress',
          hint: 'Select progress',
          value: _status,
          items: ProgressStatus.values,
          itemLabel: (s) => s.label,
          errorText: _showError && _status == null
              ? 'Please select a Progress'
              : null,
          onChanged: (v) => setState(() => _status = v),
        ),
        const SizedBox(height: 20),
        const FieldLabel('Remarks'),
        TextField(
          key: const Key('progress-remarks'),
          controller: _remarks,
          minLines: 3,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.body(),
          decoration: const InputDecoration(
            hintText: 'Type student remarks here',
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('progress-submit'),
          onPressed: () {
            if (_status == null) {
              setState(() => _showError = true);
              return;
            }
            Navigator.of(context).pop((_status!, _remarks.text));
          },
          child: const Text('Submit'),
        ),
      ],
    ),
  );
}
