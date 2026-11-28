import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

enum AttendanceSort { firstName, lastName, absentFirst }

/// Today's saved attendance for the current class: studentId -> status.
/// Empty when nothing has been recorded today.
final todaysAttendanceProvider = Provider<Map<String, AttendanceStatus>>((ref) {
  final c = ref.watch(currentClassProvider);
  if (c == null) return const {};
  final today = dateOnly(ref.watch(clockProvider)());
  final all =
      ref.watch(attendanceProvider(c.id)).value ?? const <StudentAttendance>[];
  return {
    for (final a in all)
      if (dateOnly(a.date) == today) a.studentId: a.status,
  };
});

/// Figma: "Attendance" (default, select all, sorted, submitted).
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  final _search = TextEditingController();
  Set<String>? _present; // null until first build seeds it
  AttendanceSort _sort = AttendanceSort.firstName;
  bool _submitted = false;
  bool _saving = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(currentClassProvider);
    final educator = ref.watch(currentEducatorProvider);
    if (c == null || educator == null) {
      return HeaderScaffold(
        title: 'Attendance',
        body: Text('Set up a class first.', style: AppText.body()),
      );
    }
    final students = ref.watch(classStudentsProvider);
    final now = ref.watch(clockProvider);
    final today = dateOnly(now());

    if (_submitted) return _success(c, today);

    // Wait for both the roster and today's saved marks before choosing the
    // starting ticks. Deciding on half-loaded data would mark everyone
    // absent, or wipe out marks that were already saved.
    final rosterReady = ref.watch(schoolStudentsProvider(c.schoolId)).hasValue;
    final marksReady = ref.watch(attendanceProvider(c.id)).hasValue;
    if (!rosterReady || !marksReady) {
      return HeaderScaffold(
        title: 'Attendance',
        body: Text('Loading…', style: AppText.body()),
      );
    }

    // Start from what was saved today, or everyone present by default.
    final saved = ref.watch(todaysAttendanceProvider);
    final present = _present ??= saved.isEmpty
        ? students.map((s) => s.id).toSet()
        : {
            for (final e in saved.entries)
              if (e.value == AttendanceStatus.present) e.key,
          };

    if (students.isEmpty) {
      return HeaderScaffold(
        title: 'Attendance',
        body: EmptyState(
          icon: Symbols.group_rounded,
          title: 'No students in this class',
          message: 'Add students to the class before recording attendance.',
          actionLabel: 'Edit students',
          onAction: () => context.go('/curriculum/students'),
        ),
      );
    }

    final q = _search.text.trim().toLowerCase();
    final shown =
        students
            .where((s) => q.isEmpty || s.fullName.toLowerCase().contains(q))
            .toList()
          ..sort((a, b) {
            int byFirst() =>
                a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
            switch (_sort) {
              case AttendanceSort.firstName:
                return byFirst();
              case AttendanceSort.lastName:
                final l = a.lastName.toLowerCase().compareTo(
                  b.lastName.toLowerCase(),
                );
                return l != 0 ? l : byFirst();
              case AttendanceSort.absentFirst:
                final pa = present.contains(a.id) ? 1 : 0;
                final pb = present.contains(b.id) ? 1 : 0;
                return pa != pb ? pa - pb : byFirst();
            }
          });
    final allSelected = present.length == students.length;

    Future<void> submit() async {
      setState(() => _saving = true);
      await ref
          .read(teachingRepositoryProvider)
          .recordAttendance(
            schoolClass: c,
            day: today,
            presentStudentIds: present,
            recordedBy: educator.id,
            now: now(),
          );
      if (mounted) setState(() => _submitted = true);
    }

    return HeaderScaffold(
      title: 'Attendance',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Search student'),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: AppText.body(),
            decoration: const InputDecoration(
              hintText: 'Type student name',
              prefixIcon: Icon(
                Symbols.search_rounded,
                color: AppColors.primary500,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${present.length}',
                  style: AppText.small(AppText.bold)
                      .copyWith(color: AppColors.primary500),
                ),
                TextSpan(
                  text: ' Students attended',
                  style: AppText.small().copyWith(color: AppColors.neutral500),
                ),
              ],
            ),
            key: const Key('attendance-count'),
          ),
          Row(
            children: [
              Checkbox(
                key: const Key('attendance-all'),
                value: allSelected,
                activeColor: AppColors.primary500,
                onChanged: (_) => setState(
                  () => allSelected
                      ? present.clear()
                      : present.addAll(students.map((s) => s.id)),
                ),
              ),
              Text(
                allSelected ? 'Deselect All' : 'Select All',
                style: AppText.xSmall(AppText.bold)
                    .copyWith(color: AppColors.primary500),
              ),
              const Spacer(),
              TextButton.icon(
                key: const Key('attendance-sort'),
                onPressed: () async {
                  final s = await showMenuSheet<AttendanceSort>(
                    context,
                    title: 'Sort',
                    items: const [
                      (
                        label: 'First name (A to Z)',
                        value: AttendanceSort.firstName,
                        destructive: false,
                      ),
                      (
                        label: 'Last name (A to Z)',
                        value: AttendanceSort.lastName,
                        destructive: false,
                      ),
                      (
                        label: 'Absent first',
                        value: AttendanceSort.absentFirst,
                        destructive: false,
                      ),
                    ],
                  );
                  if (s != null) setState(() => _sort = s);
                },
                icon: const Icon(Symbols.swap_vert_rounded, size: 18),
                label: const Text('Sort'),
              ),
            ],
          ),
          for (final s in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                  side: const BorderSide(color: AppColors.neutral200),
                ),
                child: CheckboxListTile(
                  key: Key('attendance-${s.id}'),
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primary500,
                  title: Text(s.fullName, style: AppText.body()),
                  value: present.contains(s.id),
                  onChanged: (v) => setState(
                    () => v == true ? present.add(s.id) : present.remove(s.id),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('attendance-confirm'),
            onPressed: _saving ? null : submit,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Symbols.arrow_forward_rounded, size: 18),
            label: const Text('Confirm attendance'),
          ),
        ],
      ),
    );
  }

  Widget _success(SchoolClass c, DateTime today) => Scaffold(
    backgroundColor: AppColors.primary500,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Symbols.check_circle_rounded,
              size: 140,
              color: AppColors.white,
            ),
            const SizedBox(height: 24),
            Text(
              'Successfully submitted attendance',
              textAlign: TextAlign.center,
              style: AppText.h3(AppText.bold).copyWith(color: AppColors.white),
            ),
            const SizedBox(height: 32),
            Text(
              '${DateFormat('MMMM d').format(today)}, '
              '${c.session.shortLabel} session',
              textAlign: TextAlign.center,
              style: AppText.h5().copyWith(color: AppColors.white),
            ),
            if (c.levels.isNotEmpty)
              Text(
                'Level of student: ${c.levels.join(', ')}',
                textAlign: TextAlign.center,
                style: AppText.body().copyWith(color: AppColors.white),
              ),
            const SizedBox(height: 40),
            OutlinedButton(
              key: const Key('attendance-home'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.white,
                side: const BorderSide(color: AppColors.white),
              ),
              onPressed: () => context.go('/home'),
              child: const Text('Back to Home'),
            ),
          ],
        ),
      ),
    ),
  );
}
