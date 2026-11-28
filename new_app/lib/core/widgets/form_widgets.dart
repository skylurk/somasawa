import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_card.dart';

/// Label above a field; turns red with a warning icon when [error] is set,
/// as on the "Add a class info - error" design.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, this.error = false});
  final String label;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        if (error) ...[
          const Icon(
            Symbols.warning_rounded,
            size: 18,
            color: AppColors.error500,
          ),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: AppText.small(AppText.medium)
              .copyWith(color: error ? AppColors.error500 : AppColors.black),
        ),
      ],
    ),
  );
}

/// Labelled single-choice dropdown.
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
    this.errorText,
  });

  final String label;
  final String hint;
  final T? value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T?> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label, error: errorText != null),
      DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        icon: const Icon(Symbols.expand_more_rounded),
        hint: Text(
          hint,
          style: AppText.body().copyWith(color: AppColors.neutral400),
        ),
        style: AppText.body(),
        decoration: InputDecoration(
          errorText: errorText,
          fillColor: errorText != null ? AppColors.error100 : null,
        ),
        items: [
          for (final i in items)
            DropdownMenuItem(value: i, child: Text(itemLabel(i))),
        ],
        onChanged: onChanged,
      ),
    ],
  );
}

/// A field that looks like a dropdown but opens something else (a date
/// picker). Shows [value] or the [hint].
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.onTap,
    this.errorText,
  });

  final String label;
  final String hint;
  final String? value;
  final VoidCallback onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label, error: errorText != null),
      InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            errorText: errorText,
            fillColor: errorText != null ? AppColors.error100 : null,
            suffixIcon: const Icon(Symbols.expand_more_rounded),
          ),
          child: Text(
            value ?? hint,
            style: AppText.body().copyWith(
              color: value == null ? AppColors.neutral400 : AppColors.black,
            ),
          ),
        ),
      ),
    ],
  );
}

/// The numbered progress strip at the top of "Set up a class".
class StepHeader extends StatelessWidget {
  const StepHeader({super.key, required this.labels, required this.current});
  final List<String> labels;

  /// Zero-based index of the step being filled in.
  final int current;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: 28,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 3,
                              color: i == 0
                                  ? Colors.transparent
                                  : i <= current
                                  ? AppColors.accent500
                                  : AppColors.primary50,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 3,
                              color: i == labels.length - 1
                                  ? Colors.transparent
                                  : i < current
                                  ? AppColors.accent500
                                  : AppColors.primary50,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < current
                              ? AppColors.accent500
                              : i == current
                              ? AppColors.primary500
                              : AppColors.primary50,
                          border: i == current
                              ? Border.all(
                                  color: AppColors.primary100,
                                  width: 2,
                                )
                              : null,
                        ),
                        child: Text(
                          '${i + 1}',
                          style: AppText.xSmall(AppText.bold).copyWith(
                            height: 1,
                            color: i <= current
                                ? AppColors.white
                                : AppColors.primary500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: AppText.small(
                    i == current ? AppText.bold : AppText.regular,
                  ).copyWith(color: AppColors.primary500),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// "Nothing here yet" block with a title, a line of help and a button.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionKey,
    this.footer,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 24),
      Center(child: IconBadge.primary(icon: icon, size: 96, filled: false)),
      const SizedBox(height: 24),
      Text(title, textAlign: TextAlign.center, style: AppText.h5()),
      const SizedBox(height: 8),
      Text(message, textAlign: TextAlign.center, style: AppText.body()),
      if (actionLabel != null) ...[
        const SizedBox(height: 28),
        FilledButton(
          key: actionKey,
          onPressed: onAction,
          child: Text(actionLabel!),
        ),
      ],
      ?footer,
    ],
  );
}

/// Back / Continue pair used at the foot of multi-step forms.
class StepButtons extends StatelessWidget {
  const StepButtons({
    super.key,
    this.onBack,
    required this.onContinue,
    this.continueLabel = 'Continue',
    this.continueKey,
  });

  final VoidCallback? onBack;
  final VoidCallback? onContinue;
  final String continueLabel;
  final Key? continueKey;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (onBack != null) ...[
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onBack,
            icon: const Icon(Symbols.arrow_back_rounded, size: 18),
            label: const Text('Back'),
          ),
        ),
        const SizedBox(width: 16),
      ],
      Expanded(
        child: FilledButton.icon(
          key: continueKey,
          onPressed: onContinue,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Symbols.arrow_forward_rounded, size: 18),
          label: Text(continueLabel),
        ),
      ),
    ],
  );
}

/// Text-only bottom sheet menu ("Bottom Sheets / Text based menu").
/// Returns the chosen item's value, or null when dismissed.
Future<T?> showMenuSheet<T>(
  BuildContext context, {
  String? title,
  required List<({String label, T value, bool destructive})> items,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  showDragHandle: true,
  backgroundColor: AppColors.white,
  builder: (context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          Text(title, textAlign: TextAlign.center, style: AppText.h6()),
          const SizedBox(height: 12),
          const Divider(indent: 16, endIndent: 16),
        ],
        for (final i in items)
          ListTile(
            title: Text(
              i.label,
              style: AppText.body().copyWith(
                color: i.destructive ? AppColors.error500 : AppColors.black,
              ),
            ),
            onTap: () => Navigator.of(context).pop(i.value),
          ),
        const SizedBox(height: 8),
      ],
    ),
  ),
);
