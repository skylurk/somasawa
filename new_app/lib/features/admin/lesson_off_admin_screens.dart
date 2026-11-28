import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../data/teaching_repository.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';
import '../home/lesson_off_screen.dart' show lessonOffDates;

/// Requests the signed-in supervisor may see, newest first:
/// from their schools, not their own, and a mentor's only for a coordinator.
final supervisedLessonOffProvider = Provider<List<LessonOffRequest>>((ref) {
  final me = ref.watch(currentEducatorProvider);
  if (me == null || !me.role.isSupervisor) return const [];
  final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
  final seen = <String>{};
  final all = <LessonOffRequest>[];
  for (final s in schools) {
    for (final r
        in ref.watch(schoolLessonOffProvider(s.id)).value ??
            const <LessonOffRequest>[]) {
      if (r.educatorId == me.id) continue;
      if (r.educatorRole == Role.mentor && me.role != Role.programCoordinator) {
        continue;
      }
      if (seen.add(r.id)) all.add(r);
    }
  }
  return all..sort((a, b) => b.createdAt.compareTo(a.createdAt));
});

/// Figma: "Lead teacher / Lesson off requests" (pending, approved, denied).
class LessonOffRequestsScreen extends ConsumerStatefulWidget {
  const LessonOffRequestsScreen({super.key});

  @override
  ConsumerState<LessonOffRequestsScreen> createState() => _RequestsState();
}

class _RequestsState extends ConsumerState<LessonOffRequestsScreen> {
  LessonOffStatus _tab = LessonOffStatus.pending;

  @override
  Widget build(BuildContext context) {
    final schools = {
      for (final s in ref.watch(mySchoolsProvider).value ?? const <School>[])
        s.id: s,
    };
    final shown = ref
        .watch(supervisedLessonOffProvider)
        .where((r) => r.status == _tab)
        .toList();

    return HeaderScaffold(
      title: 'Lesson-off requests',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<LessonOffStatus>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: LessonOffStatus.pending,
                label: Text('Pending'),
              ),
              ButtonSegment(
                value: LessonOffStatus.approved,
                label: Text('Approved'),
              ),
              ButtonSegment(
                value: LessonOffStatus.denied,
                label: Text('Denied'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
          const SizedBox(height: 8),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'No ${_tab.name} requests.',
                textAlign: TextAlign.center,
                style: AppText.body(),
              ),
            ),
          for (final r in shown)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AppCard(
                key: Key('request-${r.id}'),
                onTap: () => context.go('/home/admin/lesson-off/${r.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const IconBadge.primary(
                          icon: Symbols.person_rounded,
                          size: 36,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.educatorName,
                                style: AppText.body(AppText.medium),
                              ),
                              Text(
                                schools[r.schoolId]?.name ?? '',
                                style: AppText.xSmall().copyWith(
                                  color: AppColors.neutral500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Symbols.chevron_right_rounded),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(lessonOffDates(r), style: AppText.body()),
                    Text(
                      r.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.small().copyWith(
                        color: AppColors.neutral500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Figma: "Lesson off request / Request detail". A decision can be changed
/// afterwards, as the designs show.
class LessonOffDetailScreen extends ConsumerWidget {
  const LessonOffDetailScreen({super.key, required this.requestId});
  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentEducatorProvider);
    final r = ref
        .watch(supervisedLessonOffProvider)
        .where((x) => x.id == requestId)
        .firstOrNull;
    if (me == null || r == null) {
      return HeaderScaffold(
        title: 'Request detail',
        body: Text('This request was not found.', style: AppText.body()),
      );
    }
    final school = (ref.watch(mySchoolsProvider).value ?? const <School>[])
        .where((s) => s.id == r.schoolId)
        .firstOrNull;
    final decider = ref.watch(educatorDirectoryProvider)[r.decidedBy];
    final f = DateFormat('MMM d, y');
    final canDecide = TeachingRepository.canDecide(me, r);

    Future<void> decide(bool approve) => ref
        .read(teachingRepositoryProvider)
        .decideLessonOff(
          request: r,
          approve: approve,
          decider: me,
          now: ref.read(clockProvider)(),
        );

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(label, style: AppText.small(AppText.medium)),
          ),
          Expanded(child: Text(value, style: AppText.small())),
        ],
      ),
    );

    return HeaderScaffold(
      title: 'Request detail',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Requested By', style: AppText.h6()),
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                const IconBadge.primary(icon: Symbols.person_rounded, size: 44),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.educatorName, style: AppText.body(AppText.medium)),
                      Text(
                        '${r.educatorRole.label}'
                        '${school == null ? '' : ' · ${school.name}'}',
                        style: AppText.small().copyWith(
                          color: AppColors.neutral500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                fact('Start Date', f.format(r.startDate)),
                fact('End Date', f.format(r.endDate)),
                fact('Number of days', '${r.schoolDays}'),
                fact('School', school?.name ?? '–'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(child: fact('Reason', r.reason)),
          const SizedBox(height: 12),
          AppCard(
            child: fact(
              'Status',
              r.status == LessonOffStatus.pending
                  ? 'Pending'
                  : '${r.status == LessonOffStatus.approved ? 'Approved' : 'Denied'}'
                        '${decider == null ? '' : ' by ${decider.fullName}'}',
            ),
          ),
          const SizedBox(height: 24),
          if (!canDecide)
            Text(
              'Only a program coordinator can decide this request.',
              textAlign: TextAlign.center,
              style: AppText.small().copyWith(color: AppColors.neutral500),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (r.status != LessonOffStatus.denied)
                  FilledButton.icon(
                    key: const Key('request-deny'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.error500,
                      minimumSize: const Size(120, 44),
                    ),
                    onPressed: () => decide(false),
                    icon: const Icon(Symbols.close_rounded, size: 18),
                    label: const Text('Deny'),
                  ),
                if (r.status == LessonOffStatus.pending)
                  const SizedBox(width: 24),
                if (r.status != LessonOffStatus.approved)
                  FilledButton.icon(
                    key: const Key('request-approve'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(120, 44),
                    ),
                    onPressed: () => decide(true),
                    icon: const Icon(Symbols.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
