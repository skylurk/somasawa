import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../domain/models/models.dart';
import '../../data/auth_repository.dart';

import 'package:go_router/go_router.dart';

import '../../data/teaching_providers.dart';
import '../observation/observation_screens.dart';
import '../auth/auth_controller.dart';
import '../common/text_entry.dart';

/// Figma: "Profile". Read-only for now; editing fields arrives with the
/// "Home / Teacher's Profile" screens in phase 2.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final educator = ref.watch(currentEducatorProvider);
    if (educator == null) return const SizedBox.shrink();
    final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
    final schoolText = educator.role.seesAllSchools
        ? 'All schools'
        : schools.isEmpty
        ? '–'
        : schools.map((s) => s.name).join(', ');

    final auth = ref.read(authControllerProvider.notifier);

    Future<void> edit(
      String label,
      String current,
      Future<void> Function(String) save,
    ) async {
      final v = await showTextEntrySheet(
        context,
        title: 'Edit ${label.toLowerCase()}',
        hint: label,
        initial: current,
        lines: 1,
      );
      if (v != null) await save(v);
    }

    Future<void> changePassword() async {
      final v = await showTextEntrySheet(
        context,
        title: 'Change password',
        hint: 'New password (at least 8 characters)',
        lines: 1,
        obscure: true,
      );
      if (v == null || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      try {
        await auth.setNewPassword(v);
        messenger.showSnackBar(
          const SnackBar(content: Text('Password changed.')),
        );
      } on AuthException catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text(authFailureMessage(e.failure))),
        );
      }
    }

    Widget row(String label, String value, {Key? key, VoidCallback? onEdit}) =>
        Padding(
          padding: EdgeInsets.symmetric(vertical: onEdit == null ? 10 : 2),
          child: Row(
            crossAxisAlignment: onEdit == null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 104,
                child: Text(label, style: AppText.body(AppText.medium)),
              ),
              Expanded(
                child: Text(
                  value,
                  key: key,
                  style: AppText.small().copyWith(
                    color: AppColors.neutral500,
                    height: 24 / 14,
                  ),
                ),
              ),
              if (onEdit != null)
                IconButton(
                  key: Key('profile-edit-${label.toLowerCase()}'),
                  onPressed: onEdit,
                  tooltip: 'Edit ${label.toLowerCase()}',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
            ],
          ),
        );

    return HeaderScaffold(
      title: 'Profile',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Text(educator.fullName, style: AppText.h5()),
          const SizedBox(height: 24),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                row(
                  'Title',
                  educator.role.label,
                  key: const Key('profile-role'),
                ),
                row('School', schoolText, key: const Key('profile-school')),
              ],
            ),
          ),
          const SizedBox(height: 32),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                row('Username', educator.username),
                row(
                  'Email',
                  educator.email ?? '–',
                  key: const Key('profile-email'),
                  onEdit: () => edit(
                    'Email',
                    educator.email ?? '',
                    (v) => auth.updateContact(email: v),
                  ),
                ),
                row(
                  'Phone',
                  educator.phone ?? '–',
                  key: const Key('profile-phone'),
                  onEdit: () => edit(
                    'Phone',
                    educator.phone ?? '',
                    (v) => auth.updateContact(phone: v),
                  ),
                ),
              ],
            ),
          ),
          if ((ref.watch(myObservationsProvider).value ?? const [])
              .isNotEmpty) ...[
            const SizedBox(height: 28),
            Text('My coaching records', style: AppText.h6()),
            ObservationList(
              items: ref.watch(myObservationsProvider).value!,
              onOpen: (o) => context.go('/home/profile/coaching/${o.id}'),
            ),
          ],
          // The admin website, for people with admin access. It lives on the
          // same site as the browser version of the app.
          if (kIsWeb && (ref.watch(isAdminProvider).value ?? false)) ...[
            const SizedBox(height: 32),
            FilledButton(
              key: const Key('profile-admin'),
              onPressed: () => launchUrl(
                Uri.base.resolve('/admin'),
                webOnlyWindowName: '_self',
              ),
              child: const Text('Admin dashboard'),
            ),
          ],
          const SizedBox(height: 32),
          OutlinedButton(
            key: const Key('profile-password'),
            onPressed: changePassword,
            child: const Text('Change password'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('profile-logout'),
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
  }
}
