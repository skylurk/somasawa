import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../core/widgets/success_screen.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../attendance/attendance_screen.dart';
import '../auth/auth_controller.dart';
import '../curriculum/curriculum_screen.dart';

String greetingFor(DateTime now) => switch (now.hour) {
  < 12 => 'Good morning,',
  < 17 => 'Good afternoon,',
  _ => 'Good evening,',
};

/// Figma: "Home" for every role. Until classes exist (phase 1) this shows
/// the designed "no class" state. Supervisors also get the building icon
/// that opens their admin area.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.now});

  /// Injectable clock for tests.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final educator = ref.watch(currentEducatorProvider);
    if (educator == null) return const SizedBox.shrink();
    final today = now ?? ref.watch(clockProvider)();
    final schoolClass = ref.watch(currentClassProvider);
    final viewMode = ref.watch(isViewModeProvider);
    final requestsThisMonth =
        (ref.watch(myLessonOffProvider).value ?? const <LessonOffRequest>[])
            .where(
              (r) =>
                  r.createdAt.year == today.year &&
                  r.createdAt.month == today.month,
            )
            .length;
    final unread =
        (ref.watch(myNotificationsProvider).value ?? const <AppNotification>[])
            .where((n) => !n.read)
            .length;

    return HeaderScaffold(
      header: _HomeHeader(
        educator: educator,
        greeting: greetingFor(today),
        schoolClass: schoolClass,
        unread: unread,
        viewMode: viewMode,
        owner: viewMode
            ? ref.watch(educatorDirectoryProvider)[schoolClass?.teacherId]
            : null,
        onExit: () {
          ref.read(viewedClassProvider.notifier).exit();
          context.go('/home/admin/teachers');
        },
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(
            'To do list',
            trailing: Text(
              DateFormat('MMMM d, y').format(today).toUpperCase(),
              style: AppText.overline(),
            ),
          ),
          const SizedBox(height: 12),
          if (schoolClass == null)
            Text('No class set for this term.', style: AppText.body())
          else ...[
            if (!viewMode) ...[
              _LogHoursCard(schoolClass: schoolClass, educator: educator),
              const SizedBox(height: 12),
            ],
            _AttendanceCard(schoolClass: schoolClass),
          ],
          if (!viewMode) ...[
            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 28),
            const SectionHeading('Request for lesson off'),
            const SizedBox(height: 16),
            MenuCard(
              badge: const IconBadge.pink(
                icon: Symbols.confirmation_number_rounded,
              ),
              title: 'Apply for a lesson off',
              subtitle: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$requestsThisMonth',
                      style: AppText.small(AppText.bold),
                    ),
                    const TextSpan(text: ' reports this month'),
                  ],
                ),
                key: const Key('home-lessonoff-count'),
              ),
              onTap: () => context.go('/home/lesson-off'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.educator,
    required this.greeting,
    this.schoolClass,
    this.unread = 0,
    this.viewMode = false,
    this.owner,
    this.onExit,
  });

  final Educator educator;
  final String greeting;
  final SchoolClass? schoolClass;
  final int unread;
  final bool viewMode;
  final Educator? owner;
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    Widget action(
      IconData icon,
      String tooltip,
      VoidCallback onPressed, {
      Key? key,
    }) => IconButton(
      key: key,
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, color: AppColors.white, size: 28),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (viewMode)
          Row(
            children: [
              Expanded(
                child: Text(
                  '${owner?.firstName ?? 'Teacher'}’s class',
                  key: const Key('viewmode-title'),
                  style: AppText.h3(AppText.medium)
                      .copyWith(color: AppColors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              FilledButton.tonalIcon(
                key: const Key('viewmode-exit'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.neutral300,
                  foregroundColor: AppColors.black,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: AppText.xSmall(AppText.medium),
                ),
                onPressed: onExit,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Symbols.close_rounded, size: 16),
                label: const Text('Exit'),
              ),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      style: AppText.large().copyWith(color: AppColors.white),
                    ),
                    Text(
                      educator.firstName,
                      key: const Key('home-name'),
                      style: AppText.h3(AppText.bold)
                          .copyWith(color: AppColors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                offset: const Offset(-6, 6),
                child: action(
                  Symbols.notifications_rounded,
                  'Notifications',
                  () => context.go('/home/notifications'),
                  key: const Key('home-notifications'),
                ),
              ),
              action(
                Symbols.person_rounded,
                'Profile',
                () => context.go('/home/profile'),
                key: const Key('home-profile'),
              ),
              if (educator.role.isSupervisor)
                action(
                  Symbols.account_balance_rounded,
                  educator.role.label,
                  () => context.go('/home/admin'),
                  key: const Key('home-admin'),
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (schoolClass != null)
          ClassSwitchCard(current: schoolClass!)
        else
          AppCard(
            onTap: () => context.go('/curriculum'),
            child: Row(
              children: [
                const IconBadge.primary(
                  icon: Symbols.swap_horiz_rounded,
                  filled: false,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text('NO CLASS', style: AppText.body(AppText.medium)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Figma: the "Take attendance" card in the Home to-do list.
class _AttendanceCard extends ConsumerWidget {
  const _AttendanceCard({required this.schoolClass});
  final SchoolClass schoolClass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(todaysAttendanceProvider);
    final recorded = saved.isNotEmpty;
    final present = saved.values
        .where((s) => s == AttendanceStatus.present)
        .length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge.jade(icon: Symbols.how_to_reg_rounded),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Take attendance',
                      style: AppText.body(AppText.medium),
                    ),
                    Text(
                      recorded
                          ? '$present of ${saved.length} students attended.'
                          : 'You have not recorded attendance.',
                      key: const Key('home-attendance-status'),
                      style: AppText.small().copyWith(
                        color: AppColors.neutral500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (recorded)
            OutlinedButton(
              key: const Key('home-attendance'),
              onPressed: () => context.go('/home/attendance'),
              child: const Text('Edit attendance'),
            )
          else
            FilledButton(
              key: const Key('home-attendance'),
              onPressed: () => context.go('/home/attendance'),
              child: const Text('Record attendance'),
            ),
        ],
      ),
    );
  }
}

/// Figma: the "Log hours" card (not clocked in, clocked in, clocked out).
class _LogHoursCard extends ConsumerWidget {
  const _LogHoursCard({required this.schoolClass, required this.educator});
  final SchoolClass schoolClass;
  final Educator educator;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final today = dateOnly(now());
    final record =
        (ref.watch(myHoursProvider).value ?? const <TeacherAttendance>[])
            .where(
              (h) => h.classId == schoolClass.id && dateOnly(h.date) == today,
            )
            .firstOrNull;
    final repo = ref.read(teachingRepositoryProvider);
    final time = DateFormat('h:mm a');
    final clockedIn = record?.clockIn != null;
    final clockedOut = record?.clockOut != null;

    Widget line(String label, DateTime t) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: AppText.small().copyWith(color: AppColors.neutral500),
          ),
          TextSpan(text: time.format(t), style: AppText.small(AppText.medium)),
        ],
      ),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge.green(icon: Symbols.schedule_rounded),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  key: const Key('home-hours-status'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Log hours', style: AppText.body(AppText.medium)),
                    if (!clockedIn)
                      Text(
                        'You have not clocked in yet.',
                        style: AppText.small().copyWith(
                          color: AppColors.neutral500,
                        ),
                      ),
                    if (clockedIn) line('Clocked in at', record!.clockIn!),
                    if (clockedOut) line('Clocked out at', record!.clockOut!),
                  ],
                ),
              ),
            ],
          ),
          if (!clockedOut) ...[
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('home-clock'),
              onPressed: () async {
                final t = now();
                if (!clockedIn) {
                  await repo.clockIn(
                    educatorId: educator.id,
                    classId: schoolClass.id,
                    now: t,
                  );
                  if (context.mounted) {
                    await SuccessScreen.show(
                      context,
                      title: 'Successfully clocked in',
                      columns: [(value: time.format(t), label: 'Clock in')],
                    );
                  }
                } else {
                  await repo.clockOut(record!, t);
                  if (context.mounted) {
                    await SuccessScreen.show(
                      context,
                      title: 'Successfully clocked out',
                      columns: [
                        (
                          value: time.format(record.clockIn!),
                          label: 'Clock in',
                        ),
                        (value: time.format(t), label: 'Clock out'),
                      ],
                    );
                  }
                }
              },
              child: Text(clockedIn ? 'Clock out now' : 'Clock in now'),
            ),
          ],
        ],
      ),
    );
  }
}
