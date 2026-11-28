import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';

/// White rounded card with a hairline border, as used across the designs.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      side: const BorderSide(color: AppColors.neutral200),
    );
    return Material(
      color: AppColors.white,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Round tinted badge holding an icon (the "container + body" accent pairs).
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    required this.background,
    required this.foreground,
    this.size = 48,
    this.filled = true,
  });

  const IconBadge.jade({
    super.key,
    required this.icon,
    this.size = 48,
    this.filled = true,
  }) : background = AppColors.jadeContainer,
       foreground = AppColors.jadeBody;
  const IconBadge.green({
    super.key,
    required this.icon,
    this.size = 48,
    this.filled = true,
  }) : background = AppColors.greenContainer,
       foreground = AppColors.greenBody;
  const IconBadge.pink({
    super.key,
    required this.icon,
    this.size = 48,
    this.filled = true,
  }) : background = AppColors.pinkContainer,
       foreground = AppColors.pinkBody;
  const IconBadge.primary({
    super.key,
    required this.icon,
    this.size = 48,
    this.filled = true,
  }) : background = AppColors.primary50,
       foreground = AppColors.primary500;

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: background, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Icon(
      icon,
      color: foreground,
      size: size * 0.5,
      fill: filled ? 1 : 0,
    ),
  );
}

/// A tappable row card: badge, title, optional subtitle and a chevron.
class MenuCard extends StatelessWidget {
  const MenuCard({
    super.key,
    required this.badge,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final Widget badge;
  final String title;
  final Widget? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: Row(
      children: [
        badge,
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: AppText.body(AppText.medium)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                DefaultTextStyle(
                  style: AppText.small().copyWith(color: AppColors.neutral500),
                  child: subtitle!,
                ),
              ],
            ],
          ),
        ),
        const Icon(Symbols.chevron_right_rounded, color: AppColors.black),
      ],
    ),
  );
}

/// Section heading with an optional explanatory line under it.
class SectionHeading extends StatelessWidget {
  const SectionHeading(
    this.title, {
    super.key,
    this.description,
    this.trailing,
  });

  final String title;
  final String? description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: Text(title, style: AppText.h5())),
          ?trailing,
        ],
      ),
      if (description != null) ...[
        const SizedBox(height: 8),
        Text(description!, style: AppText.body()),
      ],
    ],
  );
}
