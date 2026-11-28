import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../common/student_picker.dart';

/// Figma: "Curriculum / Objectives / Edit the class / Edit students".
/// Each change is saved as it is made.
class EditStudentsScreen extends ConsumerWidget {
  const EditStudentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(currentClassProvider);
    if (c == null) {
      return HeaderScaffold(
        title: 'Edit students',
        body: Text('Set up a class first.', style: AppText.body()),
      );
    }
    final repo = ref.read(teachingRepositoryProvider);
    final school =
        ref.watch(schoolStudentsProvider(c.schoolId)).value ??
        const <Student>[];
    final enrolled = ref.watch(classStudentsProvider);

    Future<void> set(List<String> ids) =>
        repo.saveClass(c.copyWith(studentIds: ids));

    return HeaderScaffold(
      title: 'Edit students',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(c.title, style: AppText.small(AppText.medium)),
          const SizedBox(height: 16),
          StudentSearchField(
            label: 'Search student',
            hint: 'Type student name',
            candidates: school
                .where((s) => !c.studentIds.contains(s.id))
                .toList(),
            onPick: (s) => set([...c.studentIds, s.id]),
            onCreate: (name) async {
              final s = await repo.createStudent(
                schoolId: c.schoolId,
                fullName: name,
              );
              await set([...c.studentIds, s.id]);
            },
          ),
          const SizedBox(height: 24),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${enrolled.length}',
                  style: AppText.small(AppText.bold)
                      .copyWith(color: AppColors.primary500),
                ),
                TextSpan(
                  text: ' Students added',
                  style: AppText.small().copyWith(color: AppColors.neutral500),
                ),
              ],
            ),
          ),
          for (final s in enrolled)
            StudentRow(
              name: s.fullName,
              onRemove: () =>
                  set(c.studentIds.where((id) => id != s.id).toList()),
            ),
        ],
      ),
    );
  }
}
