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
import '../common/text_entry.dart';

/// The card naming the class in view; tapping it switches class.
/// Figma: "Card / Switch Classes".
class ClassSwitchCard extends ConsumerWidget {
  const ClassSwitchCard({super.key, required this.current});
  final SchoolClass current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(myClassesProvider).value ?? const <SchoolClass>[];
    final viewMode = ref.watch(isViewModeProvider);
    return AppCard(
      onTap: viewMode || classes.length < 2
          ? null
          : () async {
              final id = await showMenuSheet<String>(
                context,
                title: 'Switch class',
                items: [
                  for (final c in classes)
                    (label: c.title, value: c.id, destructive: false),
                ],
              );
              if (id != null) {
                ref.read(selectedClassIdProvider.notifier).select(id);
              }
            },
      child: Row(
        children: [
          const IconBadge.primary(
            icon: Symbols.swap_horiz_rounded,
            filled: false,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current.title,
                  key: const Key('class-title'),
                  style: AppText.small(AppText.medium),
                ),
                if (current.levels.isNotEmpty)
                  Text(
                    current.levels.join(', '),
                    style: AppText.small().copyWith(
                      color: AppColors.neutral500,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String weekRangeLabel(SchoolClass c, int week) {
  final a = c.weekStart(week), b = c.weekEnd(week);
  final f = DateFormat('MMM d');
  return '${f.format(a)} - ${f.format(b)}, ${b.year}'.toUpperCase();
}

/// Figma: "Curriculum / Objectives (Empty)" and "3. Curriculum / Objectives".
class CurriculumScreen extends ConsumerWidget {
  const CurriculumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(myClassesProvider);
    final c = ref.watch(currentClassProvider);

    if (classes.isLoading && !classes.hasValue) {
      return const HeaderScaffold(
        title: 'Curriculum',
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (c == null) {
      return HeaderScaffold(
        title: 'Curriculum',
        body: EmptyState(
          icon: Symbols.book_5_rounded,
          title: 'No class',
          message: 'Please set up a new class in our learning app to start.',
          actionLabel: 'Set up a new class',
          actionKey: const Key('curriculum-setup'),
          onAction: () => context.go('/curriculum/setup'),
          footer: const PastClasses(),
        ),
      );
    }

    final repo = ref.read(teachingRepositoryProvider);
    final today = dateOnly(ref.watch(clockProvider)());
    final currentWeek = c.weekOf(today);
    // A supervisor viewing this class can read it but not change it.
    final viewMode = ref.watch(isViewModeProvider);

    return HeaderScaffold(
      title: 'Curriculum',
      trailing: viewMode
          ? null
          : FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary100,
                foregroundColor: AppColors.primary500,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: AppText.xSmall(AppText.medium),
              ),
              onPressed: () => context.go('/curriculum/setup'),
              icon: const Icon(Symbols.add_circle_rounded, size: 16),
              label: const Text('Add new class'),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClassSwitchCard(current: c),
          const SizedBox(height: 28),
          Text('Term goal', style: AppText.h5()),
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    c.termGoal ?? 'No goal added yet.',
                    key: const Key('term-goal'),
                    style: AppText.body(),
                  ),
                ),
                if (!viewMode)
                  IconButton(
                    key: const Key('term-goal-edit'),
                    tooltip: 'Edit the term goal',
                    icon: const Icon(Symbols.edit_rounded, size: 20),
                    onPressed: () async {
                      final text = await showTextEntrySheet(
                        context,
                        title: 'Edit the term goal',
                        hint: 'Type your goal statement',
                        initial: c.termGoal ?? '',
                      );
                      if (text != null) {
                        await repo.saveClass(c.copyWith(termGoal: text));
                      }
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text('Weekly objectives', style: AppText.h5()),
          const SizedBox(height: 4),
          Text(
            'Start planning the class by setting objectives',
            style: AppText.small(),
          ),
          for (var w = 1; w <= c.weeks; w++)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Opacity(
                // Past weeks are greyed but stay tappable.
                opacity: currentWeek != null && w < currentWeek ? 0.55 : 1,
                child: AppCard(
                  key: Key('week-$w'),
                  onTap: () => context.go('/curriculum/week/$w'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Row(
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
                          style: AppText.small(),
                        ),
                      ),
                      const Icon(Symbols.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
          if (!viewMode) ...[
            const SizedBox(height: 20),
            Center(
              child: TextButton(
                key: const Key('add-week'),
                onPressed: () {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text('Add week ${c.weeks + 1} to this class?'),
                        action: SnackBarAction(
                          label: 'Add',
                          onPressed: () =>
                              repo.saveClass(c.copyWith(weeks: c.weeks + 1)),
                        ),
                      ),
                    );
                },
                child: Column(
                  children: [
                    Text(
                      'Add extra week',
                      style: AppText.body(AppText.medium)
                          .copyWith(color: AppColors.primary500),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary500),
                      ),
                      child: const Icon(
                        Symbols.add_rounded,
                        color: AppColors.primary500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text('Edit the class setting', style: AppText.h5()),
            const SizedBox(height: 4),
            Text(
              'You can edit the class setting such as student lists.',
              style: AppText.small(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('edit-students'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: () => context.go('/curriculum/students'),
                  icon: const Icon(Symbols.group_rounded, size: 18),
                  label: const Text('Edit students'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  key: const Key('edit-class'),
                  onPressed: () => context.go('/curriculum/edit'),
                  icon: const Icon(Symbols.settings_rounded, size: 18),
                  label: const Text('Edit the class'),
                ),
              ],
            ),
            const PastClasses(),
          ],
        ],
      ),
    );
  }
}

/// Archived classes with a way to bring one back.
/// Figma: "Add / Navigate to archived classes" (browsing them read-only is
/// not built yet).
class PastClasses extends ConsumerWidget {
  const PastClasses({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final past =
        ref.watch(myPastClassesProvider).value ?? const <SchoolClass>[];
    if (past.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 28),
        Text('Past classes', style: AppText.h5()),
        for (final c in past)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AppCard(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(c.title, style: AppText.small(AppText.medium)),
                  ),
                  TextButton(
                    key: Key('restore-${c.id}'),
                    onPressed: () => ref
                        .read(teachingRepositoryProvider)
                        .saveClass(c.copyWith(archived: false)),
                    child: const Text('Restore'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
