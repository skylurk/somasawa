import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../common/student_picker.dart';

/// Figma: "Student Profiles / Empty" and "Student / First Students Roster".
/// Individual profiles and assessments arrive in phase 2.
class RosterScreen extends ConsumerStatefulWidget {
  const RosterScreen({super.key});

  @override
  ConsumerState<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends ConsumerState<RosterScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(currentClassProvider);
    if (c == null) {
      return HeaderScaffold(
        title: 'Students',
        body: EmptyState(
          icon: Symbols.face_rounded,
          title: 'No student profiles',
          message: 'Please set up a new class to see its students here.',
          actionLabel: 'Set up a new class',
          onAction: () => context.go('/curriculum/setup'),
        ),
      );
    }
    final students = ref.watch(classStudentsProvider);
    final q = _search.text.trim().toLowerCase();
    final shown = students
        .where((s) => q.isEmpty || s.fullName.toLowerCase().contains(q))
        .toList();

    return HeaderScaffold(
      title: 'Students - ${c.subject.label}',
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
                  text: '${students.length}',
                  style: AppText.small(AppText.bold)
                      .copyWith(color: AppColors.primary500),
                ),
                TextSpan(
                  text: ' Students',
                  style: AppText.small().copyWith(color: AppColors.neutral500),
                ),
              ],
            ),
            key: const Key('roster-count'),
          ),
          if (students.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'This class has no students yet. Add them from Curriculum, '
                '"Edit students".',
                style: AppText.body(),
              ),
            ),
          for (final s in shown)
            StudentRow(
              name: s.fullName,
              onTap: () => context.go('/student/profile/${s.id}'),
            ),
          if (!ref.watch(isViewModeProvider)) ...[
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              'Go to all student lists to find all student profiles of your '
              'school.',
              style: AppText.small(),
            ),
            const SizedBox(height: 12),
            MenuCard(
              badge: const IconBadge.jade(icon: Symbols.group_rounded),
              title: 'All student lists',
              key: const Key('roster-all'),
              onTap: () => context.go('/student/all'),
            ),
            const SizedBox(height: 12),
            MenuCard(
              badge: const IconBadge.jade(
                icon: Symbols.face_rounded,
                filled: false,
              ),
              title: 'Create student profile',
              key: const Key('roster-create'),
              onTap: () => context.go('/student/all/new'),
            ),
          ],
        ],
      ),
    );
  }
}
