import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../core/widgets/success_screen.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

String lessonOffDates(LessonOffRequest r) {
  final f = DateFormat('MMM d, y');
  return dateOnly(r.startDate) == dateOnly(r.endDate)
      ? f.format(r.startDate)
      : '${f.format(r.startDate)} - ${f.format(r.endDate)}';
}

/// Figma: "Home / Apply for a Lesson Off".
class LessonOffScreen extends ConsumerStatefulWidget {
  const LessonOffScreen({super.key});

  @override
  ConsumerState<LessonOffScreen> createState() => _LessonOffScreenState();
}

class _LessonOffScreenState extends ConsumerState<LessonOffScreen> {
  final _notes = TextEditingController();
  DateTimeRange? _range;
  bool _showErrors = false;
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final today = dateOnly(ref.read(clockProvider)());
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      // The picker opens on, and highlights, the app's "today".
      currentDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      initialDateRange: _range,
      helpText: 'Select date(s)',
    );
    if (picked != null) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final educator = ref.watch(currentEducatorProvider);
    if (educator == null) return const SizedBox.shrink();
    final mine =
        ref.watch(myLessonOffProvider).value ?? const <LessonOffRequest>[];
    final classes = ref.watch(myClassesProvider).value ?? const <SchoolClass>[];
    final missingDate = _range == null;
    final missingNotes = _notes.text.trim().isEmpty;

    Future<void> submit() async {
      if (missingDate || missingNotes) {
        setState(() => _showErrors = true);
        return;
      }
      setState(() => _saving = true);
      final r = await ref
          .read(teachingRepositoryProvider)
          .applyLessonOff(
            educator: educator,
            start: _range!.start,
            end: _range!.end,
            reason: _notes.text,
            classIds: classes.map((c) => c.id).toList(),
            now: ref.read(clockProvider)(),
          );
      if (!context.mounted) return;
      await SuccessScreen.show(
        context,
        title: 'Successfully submitted lesson-off request',
        headline: lessonOffDates(r),
        detail: '${r.schoolDays} school day${r.schoolDays == 1 ? '' : 's'}',
      );
      if (context.mounted) context.go('/home');
    }

    final f = DateFormat('MMMM d, y');
    return HeaderScaffold(
      title: 'Apply for a lesson off',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PickerField(
            key: const Key('lessonoff-date'),
            label: 'Date',
            hint: 'Select date(s)',
            value: _range == null
                ? null
                : _range!.start == _range!.end
                ? f.format(_range!.start)
                : '${f.format(_range!.start)} - ${f.format(_range!.end)}',
            errorText: _showErrors && missingDate
                ? 'Please select a Date'
                : null,
            onTap: _pick,
          ),
          const SizedBox(height: 24),
          FieldLabel('Additional notes', error: _showErrors && missingNotes),
          TextField(
            key: const Key('lessonoff-notes'),
            controller: _notes,
            onChanged: (_) => setState(() {}),
            minLines: 4,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: AppText.body(),
            decoration: InputDecoration(
              hintText: 'Type reasons for applying a lesson off',
              fillColor: _showErrors && missingNotes
                  ? AppColors.error100
                  : null,
              errorText: _showErrors && missingNotes
                  ? 'Please enter a reason for applying a lesson off'
                  : null,
            ),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            key: const Key('lessonoff-submit'),
            onPressed: _saving ? null : submit,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Symbols.arrow_forward_rounded, size: 18),
            label: const Text('Submit leave request'),
          ),
          if (mine.isNotEmpty) ...[
            const SizedBox(height: 32),
            Text('Your requests', style: AppText.h6()),
            for (final r in mine)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: AppCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lessonOffDates(r),
                              style: AppText.body(AppText.medium),
                            ),
                            Text(
                              r.reason,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.small().copyWith(
                                color: AppColors.neutral500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _StatusChip(r.status),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final LessonOffStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (status) {
      LessonOffStatus.pending => (
        AppColors.warning100,
        AppColors.black,
        'Pending',
      ),
      LessonOffStatus.approved => (
        AppColors.success100,
        AppColors.black,
        'Approved',
      ),
      LessonOffStatus.denied => (
        AppColors.error100,
        AppColors.error600,
        'Denied',
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: AppText.xSmall(AppText.medium).copyWith(color: fg),
      ),
    );
  }
}
