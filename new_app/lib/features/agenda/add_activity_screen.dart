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
import '../common/student_picker.dart';
import 'agenda_screen.dart';

/// Figma: "Daily Agenda / Adding a daily activity" (new group) and
/// "Add an activity of existing group" (when [groupId] is given).
class AddActivityScreen extends ConsumerStatefulWidget {
  const AddActivityScreen({super.key, this.groupId, this.objectiveId});
  final String? groupId;
  final String? objectiveId;

  @override
  ConsumerState<AddActivityScreen> createState() => _AddActivityScreenState();
}

class _AddActivityScreenState extends ConsumerState<AddActivityScreen> {
  final _groupName = TextEditingController();
  final _objectiveSearch = TextEditingController();
  final _activity = TextEditingController();
  final _studentIds = <String>[];
  late String? _objectiveId = widget.objectiveId;
  String? _newObjectiveText;
  bool _nameSet = false;
  bool _showErrors = false;
  bool _saving = false;

  @override
  void dispose() {
    _groupName.dispose();
    _objectiveSearch.dispose();
    _activity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(currentClassProvider);
    if (c == null) {
      return HeaderScaffold(
        title: 'Add activity',
        body: Text('Set up a class first.', style: AppText.body()),
      );
    }
    final today = dateOnly(ref.watch(clockProvider)());
    final day = ref.watch(agendaDateProvider) ?? today;
    final week = c.weekOf(day);
    final groups =
        ref.watch(groupsProvider(c.id)).value ?? const <StudentGroup>[];
    final existing = widget.groupId == null
        ? null
        : groups.where((g) => g.id == widget.groupId).firstOrNull;
    final newGroup = existing == null;
    final students = ref.watch(classStudentsProvider);
    final byId = {for (final s in students) s.id: s};
    final weekObjectives =
        (ref.watch(objectivesProvider(c.id)).value ?? const <WeeklyObjective>[])
            .where((o) => o.week == week)
            .toList();
    final chosen = weekObjectives
        .where((o) => o.id == _objectiveId)
        .firstOrNull;

    // Default name: "Group #1" for the day's first group, then #2, and so on.
    if (newGroup && !_nameSet) {
      _groupName.text =
          'Group #${groups.where((g) => g.visibleOn(day)).length + 1}';
      _nameSet = true;
    }

    final missingName = newGroup && _groupName.text.trim().isEmpty;
    final missingStudents = newGroup && _studentIds.isEmpty;
    final missingObjective =
        week != null && chosen == null && _newObjectiveText == null;
    final missingActivity = _activity.text.trim().isEmpty;

    Future<void> submit() async {
      if (missingName ||
          missingStudents ||
          missingObjective ||
          missingActivity) {
        setState(() => _showErrors = true);
        return;
      }
      setState(() => _saving = true);
      final repo = ref.read(teachingRepositoryProvider);
      final group =
          existing ??
          await repo.addGroup(
            classId: c.id,
            name: _groupName.text,
            studentIds: List.of(_studentIds),
            day: day,
          );
      var objectiveId = chosen?.id;
      if (objectiveId == null && _newObjectiveText != null && week != null) {
        objectiveId = (await repo.addObjective(
          classId: c.id,
          week: week,
          text: _newObjectiveText!,
        )).id;
      }
      await repo.addActivity(
        classId: c.id,
        groupId: group.id,
        day: day,
        text: _activity.text,
        objectiveId: objectiveId,
      );
      if (context.mounted) context.go('/agenda');
    }

    Widget error(String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        style: AppText.xSmall().copyWith(color: AppColors.error500),
      ),
    );

    final q = _objectiveSearch.text.trim().toLowerCase();
    final objectiveMatches = q.isEmpty
        ? const <WeeklyObjective>[]
        : weekObjectives
              .where((o) => o.text.toLowerCase().contains(q))
              .take(5)
              .toList();

    Widget suggestion(Widget child, VoidCallback onTap, {Key? key}) => InkWell(
      key: key,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(
            left: BorderSide(color: AppColors.neutral400),
            right: BorderSide(color: AppColors.neutral400),
            bottom: BorderSide(color: AppColors.neutral400),
          ),
        ),
        child: child,
      ),
    );

    return HeaderScaffold(
      title: 'Add activity',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.jadeContainer,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${week == null ? 'NO WEEK' : 'WEEK $week'} - ${DateFormat('dd/MM/y').format(day)}',
                style: AppText.xSmall(AppText.bold)
                    .copyWith(color: AppColors.jadeBody),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('Add a daily activity', style: AppText.h5()),
          const SizedBox(height: 8),
          Text(
            'Create a daily activity for the assigned weekly objective and '
            'group of students.',
            style: AppText.body(),
          ),
          const SizedBox(height: 24),

          // ---- group ----
          if (!newGroup)
            AppCard(
              child: Row(
                children: [
                  const IconBadge.pink(icon: Symbols.group_rounded, size: 40),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      existing.name,
                      style: AppText.body(AppText.medium),
                    ),
                  ),
                  Text(
                    '${existing.studentIds.length} Students',
                    style: AppText.small().copyWith(
                      color: AppColors.neutral500,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            const FieldLabel('Group name'),
            TextField(
              key: const Key('activity-group-name'),
              controller: _groupName,
              onChanged: (_) => setState(() {}),
              style: AppText.body(),
              decoration: const InputDecoration(
                prefixIcon: Icon(
                  Symbols.group_rounded,
                  fill: 1,
                  color: AppColors.pinkBody,
                ),
              ),
            ),
            if (_showErrors && missingName) error('Please name the group.'),
            const SizedBox(height: 24),
            Text('Add students', style: AppText.h7()),
            const SizedBox(height: 12),
            StudentSearchField(
              label: 'Search student',
              hint: 'Search student name',
              candidates: students
                  .where((s) => !_studentIds.contains(s.id))
                  .toList(),
              onPick: (s) => setState(() => _studentIds.add(s.id)),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('activity-add-all'),
                onPressed: students.isEmpty
                    ? null
                    : () => setState(
                        () => _studentIds
                          ..clear()
                          ..addAll(students.map((s) => s.id)),
                      ),
                icon: const Icon(Symbols.add_circle_rounded, size: 18, fill: 1),
                label: const Text('Add all students of the class'),
              ),
            ),
            if (students.isEmpty)
              Text(
                'This class has no students yet. Add them from Curriculum, '
                '"Edit students".',
                style: AppText.small().copyWith(color: AppColors.neutral500),
              ),
            Wrap(
              spacing: 8,
              children: [
                for (final id in _studentIds)
                  InputChip(
                    label: Text(byId[id]?.fullName ?? '…'),
                    backgroundColor: AppColors.primary50,
                    side: const BorderSide(color: AppColors.primary100),
                    shape: const StadiumBorder(),
                    deleteIcon: const Icon(
                      Symbols.cancel_rounded,
                      fill: 1,
                      size: 18,
                      color: AppColors.primary500,
                    ),
                    onDeleted: () => setState(() => _studentIds.remove(id)),
                  ),
              ],
            ),
            if (_showErrors && missingStudents)
              error('Please add at least one student.'),
          ],
          const SizedBox(height: 24),

          // ---- weekly objective ----
          Text('Assign weekly objective', style: AppText.h7()),
          const SizedBox(height: 12),
          if (week == null)
            Text(
              'This date is outside the class’s weeks, so the activity will '
              'not be tied to a weekly objective.',
              style: AppText.small().copyWith(color: AppColors.neutral500),
            )
          else if (chosen != null || _newObjectiveText != null)
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
              child: Row(
                children: [
                  const Icon(
                    Symbols.flag_rounded,
                    size: 20,
                    fill: 1,
                    color: AppColors.error500,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      chosen?.text ?? _newObjectiveText!,
                      key: const Key('activity-objective-chosen'),
                      style: AppText.small(AppText.medium),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Change the objective',
                    onPressed: () => setState(() {
                      _objectiveId = null;
                      _newObjectiveText = null;
                    }),
                    icon: const Icon(Symbols.edit_rounded, size: 20),
                  ),
                ],
              ),
            )
          else ...[
            TextField(
              key: const Key('activity-objective-search'),
              controller: _objectiveSearch,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.sentences,
              style: AppText.body(),
              decoration: const InputDecoration(
                hintText: 'Search a weekly objective',
                prefixIcon: Icon(
                  Symbols.search_rounded,
                  color: AppColors.primary500,
                ),
              ),
            ),
            for (final o in objectiveMatches)
              suggestion(Text(o.text, style: AppText.body()), () {
                setState(() {
                  _objectiveId = o.id;
                  _objectiveSearch.clear();
                });
              }),
            if (q.isNotEmpty)
              suggestion(
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Add: ',
                        style: AppText.body().copyWith(
                          color: AppColors.primary400,
                        ),
                      ),
                      TextSpan(
                        text: _objectiveSearch.text.trim(),
                        style: AppText.body(),
                      ),
                    ],
                  ),
                ),
                () => setState(() {
                  _newObjectiveText = _objectiveSearch.text.trim();
                  _objectiveSearch.clear();
                }),
                key: const Key('activity-objective-add'),
              ),
            if (q.isEmpty && weekObjectives.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final o in weekObjectives)
                      ActionChip(
                        label: Text(
                          o.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => setState(() => _objectiveId = o.id),
                      ),
                  ],
                ),
              ),
            if (_showErrors && missingObjective)
              error('Please choose or add a weekly objective.'),
          ],
          const SizedBox(height: 24),

          // ---- activity ----
          Text('Add an activity', style: AppText.h7()),
          const SizedBox(height: 12),
          TextField(
            key: const Key('activity-text'),
            controller: _activity,
            onChanged: (_) => setState(() {}),
            minLines: 4,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: AppText.body(),
            decoration: const InputDecoration(
              hintText: 'Type your own activity',
            ),
          ),
          ...() {
            final typed = _activity.text.trim().toLowerCase();
            if (typed.length < 2) return const <Widget>[];
            final matches = ref
                .watch(activityPhrasesProvider)
                .where(
                  (p) =>
                      p.toLowerCase().contains(typed) &&
                      p.toLowerCase() != typed,
                )
                .take(3);
            return [
              for (final p in matches)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ActionChip(
                    label: Text(
                      p,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => setState(() => _activity.text = p),
                  ),
                ),
            ];
          }(),
          if (_showErrors && missingActivity) error('Please type an activity.'),
          const SizedBox(height: 32),
          FilledButton.icon(
            key: const Key('activity-create'),
            onPressed: _saving ? null : submit,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Symbols.arrow_forward_rounded, size: 18),
            label: const Text('Create now'),
          ),
        ],
      ),
    );
  }
}
