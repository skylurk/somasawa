import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/auth_repository.dart';
import '../../data/providers.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import 'admin_common.dart';

Widget _schoolRow(BuildContext context, School s) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: Material(
    color: AppColors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: const BorderSide(color: AppColors.neutral200),
    ),
    child: InkWell(
      key: Key('school-${s.id}'),
      onTap: () => context.go('/home/admin/schools/${s.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 12,
              backgroundColor: AppColors.primary50,
              child: Icon(
                Symbols.book_5_rounded,
                size: 16,
                color: AppColors.primary500,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(s.name, style: AppText.body())),
            const Icon(Symbols.chevron_right_rounded),
          ],
        ),
      ),
    ),
  ),
);

/// Figma: "Program coordinator / Add a new school / School list".
class SchoolListsScreen extends ConsumerStatefulWidget {
  const SchoolListsScreen({super.key});

  @override
  ConsumerState<SchoolListsScreen> createState() => _SchoolListsState();
}

class _SchoolListsState extends ConsumerState<SchoolListsScreen> {
  final _search = TextEditingController();
  bool _descending = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allSchoolsProvider).value ?? const <School>[];
    final q = _search.text.trim().toLowerCase();
    final shown = all
        .where((s) => q.isEmpty || s.name.toLowerCase().contains(q))
        .toList();
    if (_descending) shown.sort((a, b) => b.name.compareTo(a.name));
    final active = shown.where((s) => s.active).toList();
    final inactive = shown.where((s) => !s.active).toList();

    return HeaderScaffold(
      title: 'School lists',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: SearchBox(
                  label: 'Search school',
                  hint: 'Type school name',
                  controller: _search,
                  onChanged: () => setState(() {}),
                ),
              ),
              IconButton(
                key: const Key('schools-sort'),
                tooltip: _descending ? 'Sort A to Z' : 'Sort Z to A',
                icon: const Icon(
                  Symbols.tune_rounded,
                  color: AppColors.primary500,
                ),
                onPressed: () => setState(() => _descending = !_descending),
              ),
            ],
          ),
          const SizedBox(height: 20),
          CountLine(
            all.where((s) => s.active).length,
            'Schools',
            key: const Key('schools-count'),
          ),
          for (final s in active) _schoolRow(context, s),
          if (all.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'There are no schools yet. Add the first one below.',
                style: AppText.body(),
              ),
            ),
          // Shown only when there is an inactivated school, per the designs.
          if (inactive.isNotEmpty) ...[
            const SizedBox(height: 24),
            CountLine(
              inactive.length,
              inactive.length == 1
                  ? 'Inactivated school'
                  : 'Inactivated schools',
            ),
            for (final s in inactive) _schoolRow(context, s),
          ],
          const SizedBox(height: 24),
          OutlinedButton(
            key: const Key('schools-add'),
            onPressed: () => context.go('/home/admin/schools/new'),
            child: const Text('Add a new school'),
          ),
        ],
      ),
    );
  }
}

/// Figma: "School profile / school list" and its inactivated version.
class SchoolProfileScreen extends ConsumerWidget {
  const SchoolProfileScreen({super.key, required this.schoolId});
  final String schoolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final school = (ref.watch(allSchoolsProvider).value ?? const <School>[])
        .where((s) => s.id == schoolId)
        .firstOrNull;
    if (school == null) {
      return HeaderScaffold(
        title: 'School profile',
        body: Text('This school was not found.', style: AppText.body()),
      );
    }

    Future<void> setActive(bool active) async {
      final ok = await confirmSheet(
        context,
        title: active
            ? 'Confirm to activate the profile'
            : 'Confirm to inactivate the profile',
        message: active
            ? 'The school will be added back to the program.'
            : 'You will still be able to view school records and remove '
                  'access from others to this profile.',
        actionLabel: active
            ? 'Confirm activating profile'
            : 'Confirm inactivating profile',
        destructive: !active,
      );
      if (!ok || !context.mounted) return;
      try {
        await ref
            .read(schoolRepositoryProvider)
            .saveSchool(school.copyWith(active: active));
        refreshDirectory(ref);
      } on AdminException catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(adminFailureMessage(e.failure))));
      }
    }

    return HeaderScaffold(
      title: 'School profile',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Row(
              children: [
                const IconBadge.primary(icon: Symbols.book_5_rounded, size: 52),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(school.name, style: AppText.body(AppText.medium)),
                      if ((school.tscCode ?? '').isNotEmpty)
                        Text(
                          '(TSC: ${school.tscCode})',
                          style: AppText.small(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FactsCard([
            ('Phone', school.phone ?? ''),
            ('Address', school.address),
            if (!school.active) ('Status', 'Inactivated'),
          ]),
          if (school.active) ...[
            const SizedBox(height: 12),
            MenuCard(
              key: const Key('school-report'),
              badge: const IconBadge.primary(
                icon: Symbols.bar_chart_rounded,
                size: 40,
              ),
              title: 'School report',
              onTap: () {
                ref.read(adminSchoolIdProvider.notifier).select(school.id);
                context.go('/home/admin/report');
              },
            ),
          ],
          const SizedBox(height: 28),
          const SectionHeading(
            'Edit school profile',
            description: 'Change existing information on the school profile.',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('school-edit'),
            icon: const Icon(Symbols.edit_rounded, size: 18),
            label: const Text('Edit school profile'),
            onPressed: () =>
                context.go('/home/admin/schools/${school.id}/edit'),
          ),
          const SizedBox(height: 28),
          if (school.active) ...[
            const SectionHeading(
              'Inactivate school profile',
              description:
                  'Inactivate the school profile when it is no longer a '
                  'part of the SomaSawa program.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('school-inactivate'),
              icon: const Icon(Symbols.person_off_rounded, size: 18),
              label: const Text('Inactivate the school profile'),
              onPressed: () => setActive(false),
            ),
          ] else ...[
            const SectionHeading(
              'Activate school profile',
              description:
                  'Activate the school profile to add the school back to '
                  'the program.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('school-activate'),
              icon: const Icon(Symbols.add_circle_rounded, size: 18),
              label: const Text('Activate the school profile'),
              onPressed: () => setActive(true),
            ),
          ],
        ],
      ),
    );
  }
}

/// Figma: "Add a new school" and "Edit school profile". With [schoolId] it
/// edits that school, otherwise it creates one.
class SchoolFormScreen extends ConsumerStatefulWidget {
  const SchoolFormScreen({super.key, this.schoolId});
  final String? schoolId;

  @override
  ConsumerState<SchoolFormScreen> createState() => _SchoolFormState();
}

class _SchoolFormState extends ConsumerState<SchoolFormScreen> {
  final _name = TextEditingController();
  final _tsc = TextEditingController();
  final _phone = TextEditingController();
  final _zone = TextEditingController();
  final _subCounty = TextEditingController();
  final _county = TextEditingController();
  bool _filled = false;
  bool _showErrors = false;
  bool _saving = false;
  String? _nameError;

  @override
  void dispose() {
    for (final c in [_name, _tsc, _phone, _zone, _subCounty, _county]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _clean(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) {
    final editing = widget.schoolId != null;
    final all = ref.watch(allSchoolsProvider).value;
    final existing = all?.where((s) => s.id == widget.schoolId).firstOrNull;
    if (editing && existing == null) {
      return HeaderScaffold(
        title: 'Edit school profile',
        body: Text(
          all == null ? 'Loading…' : 'This school was not found.',
          style: AppText.body(),
        ),
      );
    }
    if (existing != null && !_filled) {
      _filled = true;
      _name.text = existing.name;
      _tsc.text = existing.tscCode ?? '';
      _phone.text = existing.phone ?? '';
      _zone.text = existing.zone ?? '';
      _subCounty.text = existing.subCounty ?? '';
      _county.text = existing.county ?? '';
    }

    Future<void> save() async {
      final name = _name.text.trim();
      if (name.isEmpty) {
        setState(() => _showErrors = true);
        return;
      }
      final clash = (all ?? const <School>[]).any(
        (s) =>
            s.id != widget.schoolId &&
            s.name.toLowerCase() == name.toLowerCase(),
      );
      if (clash) {
        setState(() => _nameError = 'A school with this name already exists.');
        return;
      }
      setState(() {
        _saving = true;
        _nameError = null;
      });
      try {
        final saved = await ref
            .read(schoolRepositoryProvider)
            .saveSchool(
              School(
                id: widget.schoolId ?? '',
                name: name,
                tscCode: _clean(_tsc),
                phone: _clean(_phone),
                zone: _clean(_zone),
                subCounty: _clean(_subCounty),
                county: _clean(_county),
                active: existing?.active ?? true,
              ),
            );
        refreshDirectory(ref);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                editing
                    ? '${saved.name} was saved.'
                    : '${saved.name} was added.',
              ),
            ),
          );
        context.go('/home/admin/schools/${saved.id}');
      } on AdminException catch (e) {
        if (!context.mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(adminFailureMessage(e.failure))));
      }
    }

    Widget half(Widget child) => Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(widthFactor: 0.6, child: child),
    );

    return HeaderScaffold(
      title: editing ? 'Edit school profile' : 'Create school profile',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            editing ? 'Edit school' : 'Add a new school',
            style: AppText.h5(),
          ),
          const SizedBox(height: 8),
          Text(
            editing
                ? 'Update and save school profile information.'
                : 'Fill out the form to add a new school.',
            style: AppText.body(),
          ),
          const SizedBox(height: 24),
          AppTextField(
            key: const Key('school-name-field'),
            label: 'School name',
            hint: 'Type school name',
            controller: _name,
            errorText:
                _nameError ??
                (_showErrors && _name.text.trim().isEmpty
                    ? 'Please enter a school name'
                    : null),
            onChanged: (_) => setState(() => _nameError = null),
          ),
          const SizedBox(height: 20),
          half(
            AppTextField(
              key: const Key('school-tsc-field'),
              label: 'TSC Code',
              hint: 'Type TSC code',
              controller: _tsc,
              suggestions: false,
            ),
          ),
          const SizedBox(height: 20),
          AppTextField(
            key: const Key('school-phone-field'),
            label: 'Phone',
            hint: 'Type phone number',
            controller: _phone,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 20),
          half(
            AppTextField(
              label: 'Zone',
              hint: 'Type zone number',
              controller: _zone,
            ),
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Sub-county',
            hint: 'Type sub-county name',
            controller: _subCounty,
          ),
          const SizedBox(height: 20),
          AppTextField(
            key: const Key('school-county-field'),
            label: 'County',
            hint: 'Type county name',
            controller: _county,
          ),
          const SizedBox(height: 28),
          FilledButton(
            key: const Key('school-save'),
            onPressed: _saving ? null : save,
            child: Text(
              editing ? 'Save school profile' : 'Create school profile',
            ),
          ),
        ],
      ),
    );
  }
}
