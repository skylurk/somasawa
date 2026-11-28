import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../../data/teaching_repository.dart';
import '../common/comments_section.dart';
import '../common/text_entry.dart';

/// Figma: "Curriculum / Objectives / Week N".
class WeekObjectivesScreen extends ConsumerWidget {
  const WeekObjectivesScreen({super.key, required this.week});
  final int week;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(currentClassProvider);
    final title = 'Week $week objectives';
    if (c == null || week < 1 || week > c.weeks) {
      return HeaderScaffold(
        title: title,
        body: Text(
          'This week is not part of the class.',
          style: AppText.body(),
        ),
      );
    }
    final repo = ref.read(teachingRepositoryProvider);
    final viewMode = ref.watch(isViewModeProvider);
    final objectives =
        (ref.watch(objectivesProvider(c.id)).value ?? const <WeeklyObjective>[])
            .where((o) => o.week == week)
            .toList();
    final activities =
        ref.watch(activitiesProvider(c.id)).value ?? const <DailyActivity>[];
    final f = DateFormat('MMMM d');
    final range =
        '${f.format(c.weekStart(week))} - ${f.format(c.weekEnd(week))}, ${c.weekEnd(week).year}';

    Future<void> add() async {
      final text = await showTextEntrySheet(
        context,
        title: 'Add a weekly objective',
        hint: 'Type your weekly objective',
        suggestions: ref.read(objectivePhrasesProvider),
      );
      if (text != null) {
        await repo.addObjective(classId: c.id, week: week, text: text);
      }
    }

    Future<void> menu(WeeklyObjective o) async {
      final choice = await showMenuSheet<String>(
        context,
        items: const [
          (label: 'Edit the objective', value: 'edit', destructive: false),
          (label: 'Delete the objective', value: 'delete', destructive: true),
        ],
      );
      if (!context.mounted) return;
      if (choice == 'edit') {
        final text = await showTextEntrySheet(
          context,
          title: 'Edit the weekly objective',
          hint: 'Type your weekly objective',
          initial: o.text,
        );
        if (text != null) await repo.saveObjective(o.copyWith(text: text));
      } else if (choice == 'delete') {
        await repo.deleteObjective(o.id);
      }
    }

    return HeaderScaffold(
      title: title,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(range, style: AppText.h5()),
          const SizedBox(height: 16),
          if (objectives.isEmpty)
            EmptyState(
              icon: Symbols.checklist_rounded,
              title: 'No objectives',
              message:
                  'Please add your teaching objectives in our learning '
                  'app to start planning.',
              actionLabel: viewMode ? null : '+  Add a weekly objective',
              actionKey: const Key('add-objective'),
              onAction: add,
            )
          else ...[
            for (final o in objectives)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ObjectiveCard(
                  objective: o,
                  activities: activities
                      .where((a) => a.objectiveId == o.id)
                      .toList(),
                  onMenu: viewMode ? null : () => menu(o),
                ),
              ),
            const SizedBox(height: 12),
            if (!viewMode)
              Center(
                child: TextButton(
                  key: const Key('add-objective'),
                  onPressed: add,
                  child: Column(
                    children: [
                      Text(
                        'Add new objective',
                        style: AppText.body(AppText.medium)
                            .copyWith(color: AppColors.primary500),
                      ),
                      const SizedBox(height: 8),
                      const CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primary500,
                        child: Icon(
                          Symbols.add_rounded,
                          color: AppColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 28),
          CommentsSection(
            target: CommentTarget.weeklyObjective,
            classId: c.id,
            targetId: TeachingRepository.weekTargetId(c.id, week),
            pageOwnerId: c.teacherId,
            pageLabel: 'Week $week Curriculum',
            link: '/curriculum/week/$week',
          ),
        ],
      ),
    );
  }
}

class _ObjectiveCard extends StatelessWidget {
  const _ObjectiveCard({
    required this.objective,
    required this.activities,
    required this.onMenu,
  });
  final WeeklyObjective objective;
  final List<DailyActivity> activities;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final done = activities.where((a) => a.done).length;
    final total = activities.length;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: IconBadge(
                  icon: Symbols.flag_rounded,
                  background: AppColors.error100,
                  foreground: AppColors.error500,
                  size: 32,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    objective.text,
                    style: AppText.body(AppText.medium),
                  ),
                ),
              ),
              if (onMenu == null)
                const SizedBox(width: 12)
              else
                IconButton(
                  onPressed: onMenu,
                  tooltip: 'More',
                  icon: const Icon(
                    Symbols.more_horiz_rounded,
                    color: AppColors.primary500,
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, top: 8),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: total == 0 ? 0 : done / total,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                  backgroundColor: AppColors.neutral200,
                  color: AppColors.accent500,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Icon(
                      Symbols.checklist_rounded,
                      size: 18,
                      color: AppColors.neutral500,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$done/$total',
                      style: AppText.small().copyWith(
                        color: AppColors.neutral500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
