import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

/// The school the admin pages are showing. A lead teacher has one school so
/// it is just a label; mentors and coordinators can switch.
class SchoolPickerCard extends ConsumerWidget {
  const SchoolPickerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
    final school = ref.watch(adminSchoolProvider);
    if (school == null) {
      return Text(
        'You are not assigned to a school yet.',
        style: AppText.body(),
      );
    }
    return AppCard(
      key: const Key('school-picker'),
      onTap: schools.length < 2
          ? null
          : () async {
              final id = await showMenuSheet<String>(
                context,
                title: 'Switch school',
                items: [
                  for (final s in schools)
                    (label: s.name, value: s.id, destructive: false),
                ],
              );
              if (id != null) {
                ref.read(adminSchoolIdProvider.notifier).select(id);
              }
            },
      child: Row(
        children: [
          IconBadge.primary(
            icon: schools.length < 2
                ? Symbols.account_balance_rounded
                : Symbols.swap_horiz_rounded,
            filled: false,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              school.name,
              key: const Key('school-name'),
              style: AppText.body(AppText.medium),
            ),
          ),
        ],
      ),
    );
  }
}

/// "N Things" count line used above lists.
class CountLine extends StatelessWidget {
  const CountLine(this.count, this.noun, {super.key});
  final int count;
  final String noun;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$count',
          style: AppText.small(AppText.bold)
              .copyWith(color: AppColors.primary500),
        ),
        TextSpan(
          text: ' $noun',
          style: AppText.small().copyWith(color: AppColors.neutral500),
        ),
      ],
    ),
  );
}

/// Search box with the magnifier, as on every list page.
class SearchBox extends StatelessWidget {
  const SearchBox({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
  });
  final String label;
  final String hint;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label),
      TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        style: AppText.body(),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(
            Symbols.search_rounded,
            color: AppColors.primary500,
          ),
        ),
      ),
    ],
  );
}

/// Attendance colour bands from the school report design:
/// 90% or higher green, 80 to 90% yellow, below 80% red.
Color attendanceColor(double rate) => rate >= 0.9
    ? AppColors.success500
    : rate >= 0.8
    ? AppColors.warning500
    : AppColors.error500;

/// Label and value rows inside one card ("Position  Mentor").
class FactsCard extends StatelessWidget {
  const FactsCard(this.facts, {super.key});
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Column(
      children: [
        for (final (label, value) in facts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(label, style: AppText.small(AppText.medium)),
                ),
                Expanded(
                  child: Text(
                    value.isEmpty ? '–' : value,
                    style: AppText.small().copyWith(
                      color: AppColors.neutral500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Figma: "Bottom Sheets / Action button". Returns true when confirmed.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  bool destructive = false,
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    backgroundColor: AppColors.white,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, textAlign: TextAlign.center, style: AppText.h7()),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppText.small().copyWith(color: AppColors.neutral500),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('confirm-action'),
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: AppColors.error500)
                  : null,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    ),
  );
  return ok ?? false;
}

/// Tick list of schools. With [single] it behaves like a radio list, for
/// teachers and lead teachers, who belong to exactly one school.
class SchoolChecklist extends StatelessWidget {
  const SchoolChecklist({
    super.key,
    required this.schools,
    required this.selected,
    required this.single,
    required this.onChanged,
  });

  final List<School> schools;
  final List<String> selected;
  final bool single;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: const BorderSide(color: AppColors.neutral400),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, s) in schools.indexed) ...[
          if (i > 0) const Divider(),
          CheckboxListTile(
            key: Key('pick-school-${s.id}'),
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: AppColors.primary500,
            title: Text(s.name, style: AppText.body()),
            value: selected.contains(s.id),
            onChanged: (on) => onChanged(
              single
                  ? [if (on ?? false) s.id]
                  : [
                      for (final id in selected)
                        if (id != s.id) id,
                      if (on ?? false) s.id,
                    ],
            ),
          ),
        ],
        if (schools.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'There are no schools yet. Add a school first.',
              style: AppText.body(),
            ),
          ),
      ],
    ),
  );
}
