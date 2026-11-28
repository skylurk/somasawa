import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';

/// "Today", "4d", "1w", "1mo" as in the designs.
String ageLabel(DateTime then, DateTime now) {
  final days = dateOnly(now).difference(dateOnly(then)).inDays;
  if (days <= 0) return 'Today';
  if (days < 7) return '${days}d';
  if (days < 30) return '${days ~/ 7}w';
  return '${days ~/ 30}mo';
}

/// Figma: "Home / Notification" and "Home / Notification (none)".
/// Anything unread when the page opens is listed under "New", then marked
/// read so the bell clears.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  Set<String>? _newIds;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myNotificationsProvider);
    final items = async.value ?? const <AppNotification>[];
    final now = ref.watch(clockProvider)();

    if (_newIds == null && async.hasValue) {
      _newIds = {
        for (final n in items)
          if (!n.read) n.id,
      };
      if (_newIds!.isNotEmpty) {
        Future.microtask(
          () => ref.read(teachingRepositoryProvider).markRead(items),
        );
      }
    }
    final fresh = items.where((n) => _newIds?.contains(n.id) ?? false).toList();
    final earlier = items
        .where((n) => !(_newIds?.contains(n.id) ?? false))
        .toList();

    Widget card(AppNotification n) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        onTap: n.link == null ? null : () => context.go(n.link!),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconBadge.primary(icon: Symbols.forum_rounded, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(n.title, style: AppText.body(AppText.medium)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${n.body} ', style: AppText.body()),
                  TextSpan(
                    text: ageLabel(n.createdAt, now),
                    style: AppText.body().copyWith(color: AppColors.neutral500),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return HeaderScaffold(
      title: 'Notifications',
      body: items.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 48),
                Text(
                  'No notification',
                  textAlign: TextAlign.center,
                  style: AppText.h5(),
                ),
                const SizedBox(height: 8),
                Text(
                  'You will get notifications later for shared lesson '
                  'plans, lesson off request, and school notification.',
                  textAlign: TextAlign.center,
                  style: AppText.body(),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (fresh.isNotEmpty) ...[
                  Text('New', style: AppText.h5()),
                  for (final n in fresh) card(n),
                  const SizedBox(height: 24),
                ],
                if (earlier.isNotEmpty) ...[
                  Text('Earlier', style: AppText.h5()),
                  for (final n in earlier) card(n),
                ],
              ],
            ),
    );
  }
}
