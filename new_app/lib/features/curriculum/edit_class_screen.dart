import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';

/// Figma: "Curriculum / Objectives / Edit the class / Class information".
/// Term, year, start date and subject are fixed once a class exists, because
/// weeks, objectives and attendance hang off them.
class EditClassScreen extends ConsumerStatefulWidget {
  const EditClassScreen({super.key});

  @override
  ConsumerState<EditClassScreen> createState() => _EditClassScreenState();
}

class _EditClassScreenState extends ConsumerState<EditClassScreen> {
  ClassSession? _session;
  Set<String>? _levels;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(currentClassProvider);
    if (c == null) {
      return HeaderScaffold(
        title: 'Edit the class',
        body: Text('Set up a class first.', style: AppText.body()),
      );
    }
    final repo = ref.read(teachingRepositoryProvider);
    final session = _session ?? c.session;
    final levels = _levels ??= c.levels.toSet();

    return HeaderScaffold(
      title: 'Edit the class',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(c.title, style: AppText.small(AppText.medium)),
          const SizedBox(height: 24),
          AppDropdown<ClassSession>(
            key: const Key('edit-session'),
            label: 'Class time',
            hint: 'Select morning or noon',
            value: session,
            items: ClassSession.values,
            itemLabel: (s) =>
                s == ClassSession.morning ? 'AM - Morning' : 'PM - Afternoon',
            onChanged: (v) => setState(() => _session = v),
          ),
          const SizedBox(height: 24),
          const FieldLabel('Level of students'),
          Wrap(
            spacing: 8,
            children: [
              for (final l in c.subject.levels)
                FilterChip(
                  key: Key('edit-level-$l'),
                  label: Text(l),
                  selected: levels.contains(l),
                  selectedColor: AppColors.primary100,
                  checkmarkColor: AppColors.primary500,
                  onSelected: (on) =>
                      setState(() => on ? levels.add(l) : levels.remove(l)),
                ),
            ],
          ),
          const SizedBox(height: 28),
          FilledButton(
            key: const Key('edit-class-save'),
            onPressed: levels.isEmpty
                ? null
                : () async {
                    await repo.saveClass(
                      c.copyWith(
                        session: session,
                        levels: [
                          for (final l in c.subject.levels)
                            if (levels.contains(l)) l,
                        ],
                      ),
                    );
                    if (context.mounted) context.go('/curriculum');
                  },
            child: const Text('Save'),
          ),
          const SizedBox(height: 40),
          Text('Archive', style: AppText.h6()),
          const SizedBox(height: 4),
          Text(
            'An archived class leaves your tabs and moves to Past classes. '
            'Nothing is deleted and you can restore it.',
            style: AppText.small(),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('archive-class'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error500,
              side: const BorderSide(color: AppColors.error500),
            ),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Archive this class?'),
                  content: Text(c.title),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      key: const Key('archive-confirm'),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Archive'),
                    ),
                  ],
                ),
              );
              if (ok != true) return;
              await repo.saveClass(c.copyWith(archived: true));
              if (context.mounted) context.go('/curriculum');
            },
            child: const Text('Archive this class'),
          ),
        ],
      ),
    );
  }
}
