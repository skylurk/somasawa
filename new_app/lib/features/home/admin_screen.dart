import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

/// Figma: "Home / Lead teacher admin", the mentor equivalent, and
/// "Program coordinator view / Home / Coordinator admin".
///
/// The menu is the same shape for all three supervisors; what differs is the
/// scope named in the copy and four coordinator-only entries.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final educator = ref.watch(currentEducatorProvider);
    if (educator == null) return const SizedBox.shrink();
    final role = educator.role;
    final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];

    // A lead teacher has exactly one school and the designs name it.
    final school = role == Role.leadTeacher && schools.length == 1
        ? schools.first.name
        : null;
    final ofSchool = school == null ? '' : ' of $school';
    final fromSchool = school == null ? '' : ' from $school';
    final isCoordinator = role == Role.programCoordinator;

    const routes = {
      'Create student profile': '/home/admin/students/new',
      'Student lists': '/home/admin/students',
      'Teacher lists': '/home/admin/teachers',
      'Lesson-off requests': '/home/admin/lesson-off',
      'School report': '/home/admin/report',
      'Send notification': '/home/admin/notify',
      'Mentor lists': '/home/admin/mentors',
      'Create educator account': '/home/admin/educators/new',
      'School lists': '/home/admin/schools',
      'Add a new school': '/home/admin/schools/new',
    };

    Widget item(String title, Widget badge) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: MenuCard(
        key: Key('admin-$title'),
        badge: badge,
        title: title,
        onTap: () => context.go(routes[title]!),
      ),
    );

    return HeaderScaffold(
      title: role.label,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            'Manage students',
            description:
                'View student lists or create new student profiles$ofSchool.',
          ),
          const SizedBox(height: 4),
          item(
            'Create student profile',
            const IconBadge.jade(icon: Symbols.face_rounded, filled: false),
          ),
          item(
            'Student lists',
            const IconBadge.jade(icon: Symbols.group_rounded),
          ),
          const SizedBox(height: 32),
          SectionHeading(
            'Manage teachers',
            description:
                'View all teacher lists and their classes, or '
                'lesson off request$fromSchool.',
          ),
          const SizedBox(height: 4),
          item(
            'Teacher lists',
            const IconBadge.pink(icon: Symbols.person_rounded),
          ),
          if (isCoordinator)
            item(
              'Mentor lists',
              const IconBadge.pink(icon: Symbols.person_rounded),
            ),
          item(
            'Lesson-off requests',
            const IconBadge.pink(icon: Symbols.confirmation_number_rounded),
          ),
          if (isCoordinator)
            item(
              'Create educator account',
              const IconBadge.pink(icon: Symbols.person_add_rounded),
            ),
          const SizedBox(height: 32),
          SectionHeading(
            'Manage school',
            description: school == null
                ? 'View school reports or send a notification to all teachers.'
                : 'View $school’s school reports or send a notification to '
                      'all teachers.',
          ),
          const SizedBox(height: 4),
          item(
            'School report',
            const IconBadge.primary(icon: Symbols.finance_rounded),
          ),
          if (isCoordinator)
            item(
              'School lists',
              const IconBadge.primary(icon: Symbols.book_5_rounded),
            ),
          item(
            'Send notification',
            const IconBadge.primary(icon: Symbols.campaign_rounded),
          ),
          if (isCoordinator)
            item(
              'Add a new school',
              const IconBadge.primary(icon: Symbols.add_home_rounded),
            ),
        ],
      ),
    );
  }
}
