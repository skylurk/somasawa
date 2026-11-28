import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';

/// The page frame used on every screen in the designs: a dark blue header
/// with the content on a light sheet whose top corners are rounded.
///
/// Pass [title] for a plain titled page (with a back arrow when the route can
/// pop), or [header] for a custom header such as the Home greeting.
/// Set [viewMode] when a supervisor is looking at someone else's class; the
/// designs switch the header to near-black to signal it.
/// Tells the page frames below it that a supervisor is viewing someone
/// else's class. The designs turn the header and nav near-black for this.
class ViewModeScope extends InheritedWidget {
  const ViewModeScope({super.key, required this.active, required super.child});
  final bool active;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ViewModeScope>()?.active ??
      false;

  @override
  bool updateShouldNotify(ViewModeScope old) => old.active != active;
}

/// True on screens wide enough for the desktop layout (a browser window on
/// a computer): a sidebar instead of the bottom tabs, and pages laid out as a
/// centred column under a banner instead of filling a phone screen.
bool isWideLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 900;

/// Widest a page's content grows on a desktop.
const double desktopContentWidth = 760;

class HeaderScaffold extends StatelessWidget {
  const HeaderScaffold({
    super.key,
    this.title,
    this.header,
    required this.body,
    this.viewMode = false,
    this.scrollable = true,
    this.trailing,
  }) : assert(title != null || header != null);

  final String? title;
  final Widget? header;
  final Widget body;
  final bool viewMode;
  final bool scrollable;

  /// Optional control at the right of a titled header.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final viewMode = this.viewMode || ViewModeScope.of(context);
    final canPop = Navigator.of(context).canPop();
    final headerContent =
        header ??
        Row(
          children: [
            if (canPop)
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(
                  Symbols.arrow_back_rounded,
                  color: AppColors.white,
                ),
                tooltip: 'Back',
              ),
            if (canPop) const SizedBox(width: 4),
            Expanded(
              child: Text(
                title!,
                style: AppText.h3(AppText.regular)
                    .copyWith(color: AppColors.white),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ?trailing,
          ],
        );

    if (isWideLayout(context)) {
      // Desktop: the header becomes a banner card and the page is a centred
      // column on the light background.
      final banner = Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: viewMode
              ? null
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.headerTop, AppColors.primary500],
                ),
          color: viewMode ? AppColors.viewMode : null,
        ),
        padding: EdgeInsets.fromLTRB(
          header == null && canPop ? 8 : 24,
          20,
          24,
          20,
        ),
        child: headerContent,
      );
      Widget column(List<Widget> children) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: desktopContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
      return Scaffold(
        backgroundColor: AppColors.neutral100,
        body: SafeArea(
          child: scrollable
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: column([banner, const SizedBox(height: 24), body]),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                  child: column([
                    banner,
                    const SizedBox(height: 16),
                    Expanded(child: body),
                  ]),
                ),
        ),
      );
    }

    final sheet = Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.neutral100,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.sheetRadius),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: scrollable
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPadding,
                24,
                AppTheme.screenPadding,
                24,
              ),
              child: body,
            )
          : body,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: viewMode ? AppColors.viewMode : AppColors.primary500,
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: viewMode
                ? null
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.headerTop, AppColors.primary500],
                    stops: [0, 0.35],
                  ),
            color: viewMode ? AppColors.viewMode : null,
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    header == null && canPop ? 4 : AppTheme.screenPadding,
                    16,
                    AppTheme.screenPadding,
                    20,
                  ),
                  child: headerContent,
                ),
                Expanded(child: sheet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
