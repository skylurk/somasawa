import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';
import '../common/student_picker.dart';
import '../observation/observation_screens.dart';
import 'admin_common.dart';

/// Figma: "Lead teacher / Managing teachers / Teacher lists" and the mentor
/// version, which groups teachers by school.
class TeacherListsScreen extends ConsumerStatefulWidget {
  const TeacherListsScreen({super.key});

  @override
  ConsumerState<TeacherListsScreen> createState() => _TeacherListsState();
}

class _TeacherListsState extends ConsumerState<TeacherListsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentEducatorProvider);
    final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
    if (me == null) return const SizedBox.shrink();
    final q = _search.text.trim().toLowerCase();
    var total = 0;
    final sections = <Widget>[];
    for (final school in schools) {
      final teachers = ref
          .watch(schoolTeachersProvider(school.id))
          .where((t) => t.id != me.id)
          .where((t) => q.isEmpty || t.fullName.toLowerCase().contains(q))
          .toList();
      total += teachers.length;
      if (teachers.isEmpty) continue;
      if (schools.length > 1) {
        sections.add(
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text(school.name, style: AppText.h7()),
          ),
        );
      }
      for (final t in teachers) {
        sections.add(
          StudentRow(
            key: Key('teacher-${t.id}'),
            name: t.fullName,
            onTap: () => context.go('/home/admin/teachers/${t.id}'),
          ),
        );
      }
    }

    // Only a program coordinator sees inactivated teachers, listed last.
    final inactive = me.role != Role.programCoordinator
        ? const <Educator>[]
        : (ref.watch(allEducatorsProvider).value ?? const <Educator>[])
              .where(
                (t) =>
                    !t.active &&
                    (t.role == Role.teacher || t.role == Role.leadTeacher) &&
                    (q.isEmpty || t.fullName.toLowerCase().contains(q)),
              )
              .toList();

    return HeaderScaffold(
      title: 'Teacher lists',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchBox(
            label: 'Search teacher',
            hint: 'Type teacher name',
            controller: _search,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 20),
          CountLine(total, 'Teachers', key: const Key('teachers-count')),
          ...sections,
          if (total == 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('No teachers found.', style: AppText.body()),
            ),
          if (inactive.isNotEmpty) ...[
            const SizedBox(height: 24),
            CountLine(
              inactive.length,
              inactive.length == 1
                  ? 'Inactivated teacher'
                  : 'Inactivated teachers',
            ),
            for (final t in inactive)
              StudentRow(
                key: Key('teacher-${t.id}'),
                name: t.fullName,
                onTap: () => context.go('/home/admin/educators/${t.id}'),
              ),
          ],
        ],
      ),
    );
  }
}

/// Figma: "Teacher lists / Teacher profile". Tapping one of the teacher's
/// classes opens it in view mode.
class TeacherProfileScreen extends ConsumerWidget {
  const TeacherProfileScreen({super.key, required this.teacherId});
  final String teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teacher = ref.watch(educatorDirectoryProvider)[teacherId];
    final schools = {
      for (final s in ref.watch(mySchoolsProvider).value ?? const <School>[])
        s.id: s,
    };
    if (teacher == null) {
      return HeaderScaffold(
        title: 'Teacher profile',
        body: Text('This teacher was not found.', style: AppText.body()),
      );
    }
    final classes = <SchoolClass>[
      for (final sid in teacher.schoolIds.where(schools.containsKey))
        ...(ref.watch(schoolClassesProvider(sid)).value ??
                const <SchoolClass>[])
            .where((c) => c.teacherId == teacherId),
    ];
    final schoolNames = teacher.schoolIds
        .map((id) => schools[id]?.name)
        .whereType<String>()
        .join(', ');

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: AppText.small(AppText.medium)),
          ),
          Expanded(
            child: Text(
              value,
              style: AppText.small().copyWith(color: AppColors.neutral500),
            ),
          ),
        ],
      ),
    );

    return HeaderScaffold(
      title: 'Teacher profile',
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
                      Text(
                        teacher.fullName,
                        style: AppText.body(AppText.medium),
                      ),
                      Text(
                        [
                          schoolNames,
                          if (teacher.tscCode != null)
                            'TSC: ${teacher.tscCode}',
                        ].where((s) => s.isNotEmpty).join(' · '),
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                fact('Position', teacher.role.label),
                fact('Username', teacher.username),
                fact('Email', teacher.email ?? '–'),
                fact('Phone', teacher.phone ?? '–'),
              ],
            ),
          ),
          // Only a coordinator can edit the profile or inactivate the account.
          if (ref.watch(currentEducatorProvider)?.role ==
              Role.programCoordinator) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('teacher-manage'),
              icon: const Icon(Symbols.edit_rounded, size: 18),
              label: const Text('Edit or inactivate account'),
              onPressed: () => context.go('/home/admin/educators/$teacherId'),
            ),
          ],
          ..._observations(context, ref, teacher, schools),
          const SizedBox(height: 24),
          // Hidden when the teacher has no current class, per the designs.
          if (classes.isNotEmpty) ...[
            Text('Current classes', style: AppText.h6()),
            for (final c in classes)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: AppCard(
                  key: Key('teacher-class-${c.id}'),
                  onTap: () {
                    ref.read(viewedClassProvider.notifier).open(c);
                    context.go('/home');
                  },
                  child: Row(
                    children: [
                      c.subject == Subject.literacy
                          ? const IconBadge.green(
                              icon: Symbols.menu_book_rounded,
                              size: 40,
                            )
                          : const IconBadge.pink(
                              icon: Symbols.calculate_rounded,
                              size: 40,
                            ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${c.subject.label} (${c.session.shortLabel})',
                              style: AppText.body(AppText.medium),
                            ),
                            Text(
                              '${c.studentIds.length} students'
                              '${c.levels.isEmpty ? '' : ' · ${c.levels.join(', ')}'}',
                              style: AppText.small().copyWith(
                                color: AppColors.neutral500,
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
        ],
      ),
    );
  }
}

/// Observing a lesson and the teacher's past observations, for the people
/// who may observe (Sawa mentors and coordinators).
List<Widget> _observations(
  BuildContext context,
  WidgetRef ref,
  Educator teacher,
  Map<String, School> schools,
) {
  final me = ref.watch(currentEducatorProvider);
  final schoolId = teacher.schoolIds.where(schools.containsKey).firstOrNull;
  if (me == null || schoolId == null || !canObserve(me)) return const [];
  final past =
      ref
          .watch(
            observationsProvider((teacherId: teacher.id, schoolId: schoolId)),
          )
          .value ??
      const <Observation>[];
  return [
    const SizedBox(height: 16),
    FilledButton(
      key: const Key('teacher-observe'),
      onPressed: () => context.go('/home/admin/teachers/${teacher.id}/observe'),
      child: const Text('Observe a lesson'),
    ),
    if (past.isNotEmpty) ...[
      const SizedBox(height: 24),
      Text('Observations', style: AppText.h6()),
      ObservationList(
        items: past,
        onOpen: (o) => context.go(
          '/home/admin/teachers/${teacher.id}/observations/${o.id}',
        ),
      ),
    ],
  ];
}
