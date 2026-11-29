import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

/// The four-tab frame every signed-in screen sits in.
/// Figma: Component Library / "Core App Layout Components" (bottom nav).
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _tabs = [
    (label: 'Home', icon: Symbols.home_rounded),
    (label: 'Agenda', icon: Symbols.list_alt_rounded),
    (label: 'Curriculum', icon: Symbols.book_5_rounded),
    (label: 'Student', icon: Symbols.face_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewMode = ref.watch(isViewModeProvider);
    if (isWideLayout(context)) {
      return _DesktopShell(
        navigationShell: navigationShell,
        viewMode: viewMode,
        tabs: _tabs,
      );
    }
    return Scaffold(
      body: ViewModeScope(active: viewMode, child: navigationShell),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(top: BorderSide(color: AppColors.neutral200)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (var i = 0; i < _tabs.length; i++)
                    Expanded(
                      child: _NavItem(
                        key: Key('nav-${_tabs[i].label.toLowerCase()}'),
                        label: _tabs[i].label,
                        icon: _tabs[i].icon,
                        selected: navigationShell.currentIndex == i,
                        viewMode: viewMode,
                        // Tapping the current tab returns to its first page.
                        onTap: () => navigationShell.goBranch(
                          i,
                          initialLocation: i == navigationShell.currentIndex,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.viewMode = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool viewMode;

  @override
  Widget build(BuildContext context) {
    final active = viewMode ? AppColors.viewMode : AppColors.primary500;
    final color = selected ? active : AppColors.neutral500;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              height: 3,
              color: selected
                  ? (viewMode ? AppColors.viewMode : AppColors.accent500)
                  : Colors.transparent,
            ),
            const Spacer(),
            Icon(icon, color: color, size: 26, fill: selected ? 1 : 0),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppText.xSmall(selected ? AppText.medium : AppText.regular)
                  .copyWith(color: color, height: 16 / 12),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

/// The frame on a computer screen: a sidebar with the four sections, a top
/// bar with the account menu, and the page beside them.
class _DesktopShell extends ConsumerWidget {
  const _DesktopShell({
    required this.navigationShell,
    required this.viewMode,
    required this.tabs,
  });

  final StatefulNavigationShell navigationShell;
  final bool viewMode;
  final List<({String label, IconData icon})> tabs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentEducatorProvider);
    final admin = ref.watch(isAdminProvider).value ?? false;
    final unread =
        (ref.watch(myNotificationsProvider).value ?? const <AppNotification>[])
            .where((n) => !n.read)
            .length;
    final dark = viewMode ? AppColors.viewMode : AppColors.headerTop;

    Widget item(
      String label,
      IconData icon,
      bool selected,
      VoidCallback onTap, {
      Key? key,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 22,
                  fill: selected ? 1 : 0,
                  color: selected ? AppColors.accent500 : AppColors.primary100,
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style:
                      AppText.body(selected ? AppText.medium : AppText.regular)
                          .copyWith(
                            color: selected
                                ? AppColors.white
                                : AppColors.primary100,
                          ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final sidebar = Container(
      width: 240,
      decoration: BoxDecoration(
        gradient: viewMode
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.headerTop, AppColors.primary500],
              ),
        color: viewMode ? AppColors.viewMode : null,
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 22, 16, 22),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Image.asset(
                  'assets/images/logo_10_af3eae.png',
                  key: const Key('sidebar-logo'),
                  height: 64,
                  semanticLabel: 'SomaSawa',
                ),
              ),
            ),
            for (var i = 0; i < tabs.length; i++)
              item(
                tabs[i].label,
                tabs[i].icon,
                navigationShell.currentIndex == i,
                () => navigationShell.goBranch(
                  i,
                  initialLocation: i == navigationShell.currentIndex,
                ),
                key: Key('nav-${tabs[i].label.toLowerCase()}'),
              ),
            if (viewMode) ...[
              const Spacer(),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'You are viewing another teacher’s class.',
                  style: AppText.small().copyWith(color: AppColors.primary100),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final initial = (me?.firstName.isNotEmpty ?? false)
        ? me!.firstName[0].toUpperCase()
        : '?';
    final topBar = Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.neutral200)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tabs[navigationShell.currentIndex].label,
              style: AppText.h6(),
            ),
          ),
          Badge(
            isLabelVisible: unread > 0,
            label: Text('$unread'),
            offset: const Offset(-6, 6),
            child: IconButton(
              tooltip: 'Notifications',
              onPressed: () => context.go('/home/notifications'),
              icon: const Icon(
                Symbols.notifications_rounded,
                color: AppColors.primary500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            key: const Key('account-menu'),
            tooltip: 'Account menu',
            position: PopupMenuPosition.under,
            color: AppColors.white,
            onSelected: (choice) {
              switch (choice) {
                case 'profile':
                  context.go('/home/profile');
                case 'educator-admin':
                  context.go('/home/admin');
                case 'admin':
                  launchUrl(
                    Uri.base.resolve('/admin'),
                    webOnlyWindowName: '_self',
                  );
                case 'signout':
                  ref.read(authControllerProvider.notifier).signOut();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me?.fullName ?? '',
                      style: AppText.body(AppText.medium)
                          .copyWith(color: AppColors.black),
                    ),
                    Text(
                      me?.role.label ?? '',
                      style: AppText.small().copyWith(
                        color: AppColors.neutral500,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'profile', child: Text('Profile')),
              if (me?.role.isSupervisor ?? false)
                PopupMenuItem(
                  value: 'educator-admin',
                  child: Text('${me!.role.label} menu'),
                ),
              // The admin website, for people with admin access.
              if (kIsWeb && admin)
                const PopupMenuItem(
                  value: 'admin',
                  child: Text('Admin dashboard'),
                ),
              const PopupMenuItem(value: 'signout', child: Text('Sign out')),
            ],
            child: CircleAvatar(
              radius: 19,
              backgroundColor: AppColors.accent500,
              child: Text(
                initial,
                style: AppText.body(AppText.bold).copyWith(color: dark),
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.neutral100,
      body: Row(
        children: [
          sidebar,
          Expanded(
            child: Column(
              children: [
                topBar,
                Expanded(
                  child: ViewModeScope(
                    active: viewMode,
                    child: navigationShell,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
