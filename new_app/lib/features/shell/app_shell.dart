import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';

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
