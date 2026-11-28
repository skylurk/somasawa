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
import '../../data/teaching_repository.dart';
import '../common/comments_section.dart';
import '../common/text_entry.dart';

class AgendaDate extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;
  void select(DateTime day) => state = dateOnly(day);
}

/// The day the agenda is showing. Null means today.
final agendaDateProvider = NotifierProvider<AgendaDate, DateTime?>(
  AgendaDate.new,
);

/// Figma: "Daily Agenda" (empty, to-do list for selected date, today's).
class AgendaScreen extends ConsumerWidget {
  const AgendaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(currentClassProvider);
    if (c == null) {
      return HeaderScaffold(
        title: 'Daily agenda',
        body: EmptyState(
          icon: Symbols.list_alt_rounded,
          title: 'No class found',
          message: 'Please set up a new class first to plan a daily agenda.',
          actionLabel: 'Set up a new class',
          onAction: () => context.go('/curriculum/setup'),
        ),
      );
    }

    final repo = ref.read(teachingRepositoryProvider);
    final now = ref.watch(clockProvider);
    final today = dateOnly(now());
    final day = ref.watch(agendaDateProvider) ?? today;
    final week = c.weekOf(day);
    final isToday = day == today;
    // A supervisor viewing this class can read the agenda but not change it.
    final viewMode = ref.watch(isViewModeProvider);

    final groups =
        (ref.watch(groupsProvider(c.id)).value ?? const <StudentGroup>[])
            .where((g) => g.visibleOn(day))
            .toList();
    final all =
        ref.watch(activitiesProvider(c.id)).value ?? const <DailyActivity>[];
    final todays = all.where((a) => a.shownOn(today) == day).toList();
    final objectives = {
      for (final o
          in ref.watch(objectivesProvider(c.id)).value ??
              const <WeeklyObjective>[])
        o.id: o,
    };
    final busyDays = {for (final a in all) a.shownOn(today)};

    Future<void> groupMenu(StudentGroup g) async {
      final choice = await showMenuSheet<String>(
        context,
        title: g.name,
        items: const [
          (label: 'Rename the group', value: 'rename', destructive: false),
          (label: 'Delete the group', value: 'delete', destructive: true),
        ],
      );
      if (!context.mounted) return;
      if (choice == 'rename') {
        final name = await showTextEntrySheet(
          context,
          title: 'Rename the group',
          hint: 'Group name',
          initial: g.name,
        );
        if (name != null) await repo.saveGroup(g.copyWith(name: name));
      } else if (choice == 'delete') {
        await repo.deleteGroup(g, day);
      }
    }

    Future<void> activityMenu(DailyActivity a) async {
      final choice = await showMenuSheet<String>(
        context,
        items: [
          // A completed activity is done; the designs lock its text.
          if (!a.done)
            (label: 'Edit the activity', value: 'edit', destructive: false),
          (label: 'Delete the activity', value: 'delete', destructive: true),
        ],
      );
      if (!context.mounted) return;
      if (choice == 'edit') {
        final text = await showTextEntrySheet(
          context,
          title: 'Edit the activity',
          hint: 'Type your own activity',
          initial: a.text,
        );
        if (text != null) await repo.saveActivity(a.copyWith(text: text));
      } else if (choice == 'delete') {
        await repo.deleteActivity(a.id);
      }
    }

    void add({String? groupId, String? objectiveId}) => context.go(
      Uri(
        path: '/agenda/add',
        queryParameters: {'group': ?groupId, 'objective': ?objectiveId},
      ).toString(),
    );

    return HeaderScaffold(
      title: 'Daily agenda',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _WeekStrip(
            selected: day,
            today: today,
            busyDays: busyDays,
            onSelect: (d) => ref.read(agendaDateProvider.notifier).select(d),
          ),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: _WeekChip(week: week, isToday: isToday),
          ),
          const SizedBox(height: 8),
          Text(
            DateFormat('MMMM d, EEEE').format(day),
            key: const Key('agenda-date'),
            style: AppText.h5(),
          ),
          const SizedBox(height: 12),
          if (groups.isEmpty) ...[
            Text(
              'Start planning the daily agenda by adding daily activities.',
              style: AppText.body(),
            ),
            const SizedBox(height: 24),
            if (!viewMode)
              FilledButton.icon(
                key: const Key('agenda-add-first'),
                onPressed: add,
                icon: const Icon(Symbols.add_rounded, size: 20),
                label: const Text('Add daily activity'),
              ),
          ] else ...[
            for (final g in groups)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _GroupCard(
                  group: g,
                  activities: todays.where((a) => a.groupId == g.id).toList(),
                  objectives: objectives,
                  // Ticking only makes sense for today and earlier.
                  canTick: !viewMode && !day.isAfter(today),
                  readOnly: viewMode,
                  onMenu: () => groupMenu(g),
                  onActivityMenu: activityMenu,
                  onToggle: (a, v) => repo.setActivityDone(a, v, now()),
                  onAdd: (objectiveId) =>
                      add(groupId: g.id, objectiveId: objectiveId),
                ),
              ),
            const SizedBox(height: 20),
            if (!viewMode)
              Center(
                child: TextButton(
                  key: const Key('agenda-add-group'),
                  onPressed: add,
                  child: Column(
                    children: [
                      Text(
                        'Add a group',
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
            key: ValueKey('agenda-comments-$day'),
            target: CommentTarget.dailyAgenda,
            classId: c.id,
            targetId: TeachingRepository.agendaTargetId(c.id, day),
            pageOwnerId: c.teacherId,
            pageLabel:
                'Daily Agenda on ${DateFormat('MMM d').format(day).toUpperCase()}',
            link: '/agenda',
          ),
        ],
      ),
    );
  }
}

class _WeekChip extends StatelessWidget {
  const _WeekChip({required this.week, required this.isToday});
  final int? week;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final label = week == null
        ? 'OUTSIDE CLASS WEEKS'
        : isToday
        ? 'WEEK $week - Today'
        : 'WEEK $week';
    final (bg, fg) = isToday
        ? (AppColors.pinkContainer, AppColors.pinkBody)
        : (AppColors.jadeContainer, AppColors.jadeBody);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        key: const Key('agenda-week'),
        style: AppText.xSmall(AppText.bold).copyWith(color: fg),
      ),
    );
  }
}

/// One week of days with arrows to move by a week.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.selected,
    required this.today,
    required this.busyDays,
    required this.onSelect,
  });

  final DateTime selected;
  final DateTime today;
  final Set<DateTime> busyDays;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    // Weeks run Sunday to Saturday, as in the designs.
    final sunday = DateTime(
      selected.year,
      selected.month,
      selected.day - selected.weekday % 7,
    );
    DateTime shift(int days) =>
        DateTime(selected.year, selected.month, selected.day + days);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  DateFormat('MMMM y').format(selected),
                  style: AppText.small(),
                ),
              ),
              IconButton(
                key: const Key('agenda-prev-week'),
                onPressed: () => onSelect(shift(-7)),
                tooltip: 'Previous week',
                icon: const Icon(Symbols.chevron_left_rounded),
              ),
              IconButton(
                key: const Key('agenda-next-week'),
                onPressed: () => onSelect(shift(7)),
                tooltip: 'Next week',
                icon: const Icon(Symbols.chevron_right_rounded),
              ),
            ],
          ),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _Day(
                    day: DateTime(sunday.year, sunday.month, sunday.day + i),
                    selected: selected,
                    today: today,
                    busy: busyDays.contains(
                      DateTime(sunday.year, sunday.month, sunday.day + i),
                    ),
                    onSelect: onSelect,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.selected,
    required this.today,
    required this.busy,
    required this.onSelect,
  });
  final DateTime day, selected, today;
  final bool busy;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final isSel = day == selected, isToday = day == today;
    return InkWell(
      key: Key('agenda-day-${day.day}'),
      customBorder: const CircleBorder(),
      onTap: () => onSelect(day),
      child: Column(
        children: [
          Text(
            DateFormat('E').format(day)[0],
            style: AppText.small().copyWith(color: AppColors.neutral500),
          ),
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSel ? AppColors.primary500 : null,
              border: isToday && !isSel
                  ? Border.all(color: AppColors.primary500)
                  : null,
            ),
            child: Text(
              '${day.day}',
              style: AppText.body().copyWith(
                height: 1,
                color: isSel ? AppColors.white : AppColors.black,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: busy ? AppColors.accent500 : Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.activities,
    required this.objectives,
    required this.canTick,
    this.readOnly = false,
    required this.onMenu,
    required this.onActivityMenu,
    required this.onToggle,
    required this.onAdd,
  });

  final StudentGroup group;
  final List<DailyActivity> activities;
  final Map<String, WeeklyObjective> objectives;
  final bool canTick;
  final bool readOnly;
  final VoidCallback onMenu;
  final ValueChanged<DailyActivity> onActivityMenu;
  final void Function(DailyActivity, bool) onToggle;
  final ValueChanged<String?> onAdd;

  @override
  Widget build(BuildContext context) {
    // Activities are listed under their weekly objective.
    final byObjective = <String?, List<DailyActivity>>{};
    for (final a in activities) {
      byObjective.putIfAbsent(a.objectiveId, () => []).add(a);
    }

    Widget addButton(String? objectiveId) => OutlinedButton.icon(
      key: Key('group-add-${group.id}-${objectiveId ?? 'none'}'),
      onPressed: () => onAdd(objectiveId),
      icon: const Icon(Symbols.add_rounded, size: 18),
      label: const Text('Add a new activity'),
    );

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.primary50,
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    group.name,
                    style: AppText.body(AppText.bold)
                        .copyWith(color: AppColors.primary500),
                  ),
                ),
                const Icon(
                  Symbols.group_rounded,
                  size: 18,
                  fill: 1,
                  color: AppColors.primary500,
                ),
                const SizedBox(width: 6),
                Text(
                  '${group.studentIds.length} Students',
                  style: AppText.small().copyWith(color: AppColors.primary500),
                ),
                if (readOnly)
                  const SizedBox(width: 16, height: 48)
                else
                  IconButton(
                    key: Key('group-menu-${group.id}'),
                    onPressed: onMenu,
                    tooltip: 'More',
                    icon: const Icon(
                      Symbols.more_horiz_rounded,
                      color: AppColors.primary500,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (activities.isEmpty && !readOnly) addButton(null),
                if (activities.isEmpty && readOnly)
                  Text(
                    'No activities for this day.',
                    style: AppText.small().copyWith(
                      color: AppColors.neutral500,
                    ),
                  ),
                for (final entry in byObjective.entries) ...[
                  _ObjectiveHeader(
                    text: objectives[entry.key]?.text ?? 'No weekly objective',
                    done: entry.value.where((a) => a.done).length,
                    total: entry.value.length,
                  ),
                  for (final a in entry.value)
                    _ActivityRow(
                      activity: a,
                      canTick: canTick,
                      onToggle: (v) => onToggle(a, v),
                      onMenu: readOnly ? null : () => onActivityMenu(a),
                    ),
                  if (!readOnly) ...[
                    const SizedBox(height: 12),
                    addButton(entry.key),
                  ],
                  if (entry.key != byObjective.keys.last)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ObjectiveHeader extends StatelessWidget {
  const _ObjectiveHeader({
    required this.text,
    required this.done,
    required this.total,
  });
  final String text;
  final int done, total;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 2),
        child: Icon(
          Symbols.flag_rounded,
          size: 20,
          fill: 1,
          color: AppColors.error500,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(text, style: AppText.small(AppText.medium))),
      const SizedBox(width: 8),
      SizedBox(
        width: 40,
        height: 40,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: total == 0 ? 0 : done / total,
              strokeWidth: 3,
              backgroundColor: AppColors.neutral200,
              color: AppColors.accent500,
            ),
            Text('$done/$total', style: AppText.xSmall().copyWith(height: 1)),
          ],
        ),
      ),
    ],
  );
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.activity,
    required this.canTick,
    required this.onToggle,
    required this.onMenu,
  });
  final DailyActivity activity;
  final bool canTick;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.neutral200),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      children: [
        Checkbox(
          key: Key('activity-check-${activity.id}'),
          value: activity.done,
          activeColor: AppColors.primary500,
          onChanged: canTick ? (v) => onToggle(v ?? false) : null,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              activity.text,
              style: AppText.small().copyWith(
                color: activity.done ? AppColors.neutral400 : AppColors.black,
              ),
            ),
          ),
        ),
        if (onMenu != null)
          IconButton(
            onPressed: onMenu,
            tooltip: 'More',
            icon: Icon(
              Symbols.more_horiz_rounded,
              color: activity.done
                  ? AppColors.neutral400
                  : AppColors.primary500,
            ),
          ),
      ],
    ),
  );
}
