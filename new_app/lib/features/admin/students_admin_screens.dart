import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../common/student_picker.dart';
import 'admin_common.dart';

/// Figma: "Lead teacher / Managing students / Student lists".
class StudentListsScreen extends ConsumerStatefulWidget {
  const StudentListsScreen({super.key, this.base = '/home/admin/students'});

  /// Where this page lives: the admin area for supervisors, the Student tab
  /// for teachers (who reach it from their roster).
  final String base;

  @override
  ConsumerState<StudentListsScreen> createState() => _StudentListsState();
}

class _StudentListsState extends ConsumerState<StudentListsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(adminSchoolProvider);
    final students = school == null
        ? const <Student>[]
        : ref.watch(schoolStudentsProvider(school.id)).value ??
              const <Student>[];
    final q = _search.text.trim().toLowerCase();
    final shown = students
        .where((s) => q.isEmpty || s.fullName.toLowerCase().contains(q))
        .toList();

    return HeaderScaffold(
      title: 'Student lists',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SchoolPickerCard(),
          const SizedBox(height: 20),
          SearchBox(
            label: 'Search student',
            hint: 'Type student name',
            controller: _search,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 20),
          CountLine(
            students.length,
            'Students',
            key: const Key('students-count'),
          ),
          for (final s in shown)
            StudentRow(
              name: s.fullName,
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(s.fullName),
                  content: Text(
                    [
                      'School: ${school?.name ?? '–'}',
                      'Birthdate: ${s.dateOfBirth == null ? '–' : DateFormat('dd/MM/y').format(s.dateOfBirth!)}',
                      'Gender: ${s.gender ?? '–'}',
                      'Grade: ${s.grade ?? '–'}',
                    ].join('\n'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          OutlinedButton(
            key: const Key('students-create'),
            onPressed: school == null
                ? null
                : () => context.go('${widget.base}/new'),
            child: const Text('Create student profile'),
          ),
        ],
      ),
    );
  }
}

/// Figma: "Lead teacher / Managing students / Create student profile".
class CreateStudentScreen extends ConsumerStatefulWidget {
  const CreateStudentScreen({super.key, this.base = '/home/admin/students'});

  final String base;

  @override
  ConsumerState<CreateStudentScreen> createState() => _CreateStudentState();
}

class _CreateStudentState extends ConsumerState<CreateStudentScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  DateTime? _birth;
  String? _gender;
  int? _grade;
  bool _showErrors = false;
  bool _saving = false;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _first.clear();
    _last.clear();
    _birth = null;
    _gender = null;
    _grade = null;
    _showErrors = false;
    _saving = false;
  });

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(adminSchoolProvider);
    if (school == null) {
      return HeaderScaffold(
        title: 'Create student profile',
        body: Text('Choose a school first.', style: AppText.body()),
      );
    }
    final existing =
        ref.watch(schoolStudentsProvider(school.id)).value ?? const <Student>[];
    final missingFirst = _first.text.trim().isEmpty;
    final missingLast = _last.text.trim().isEmpty;
    final complete =
        !missingFirst &&
        !missingLast &&
        _birth != null &&
        _gender != null &&
        _grade != null;

    Future<void> save({required bool another}) async {
      if (!complete) {
        setState(() => _showErrors = true);
        return;
      }
      final first = _first.text.trim(), last = _last.text.trim();
      // The designs warn before creating what looks like the same child.
      final duplicate = existing.any(
        (s) =>
            s.firstName.toLowerCase() == first.toLowerCase() &&
            s.lastName.toLowerCase() == last.toLowerCase() &&
            s.dateOfBirth == _birth &&
            s.gender == _gender,
      );
      if (duplicate) {
        final go = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Possible duplicate'),
            content: Text(
              'A student named $first $last with the same birthdate and '
              'gender already exists at ${school.name}. Create another?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                key: const Key('duplicate-confirm'),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Create anyway'),
              ),
            ],
          ),
        );
        if (go != true) return;
      }
      setState(() => _saving = true);
      await ref
          .read(teachingRepositoryProvider)
          .createStudentProfile(
            schoolId: school.id,
            firstName: first,
            lastName: last,
            dateOfBirth: _birth,
            gender: _gender,
            grade: _grade,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$first $last was added.')));
      if (another) {
        _clear();
      } else {
        context.go(widget.base);
      }
    }

    String? err(bool missing, String what) =>
        _showErrors && missing ? 'Please enter $what' : null;

    return HeaderScaffold(
      title: 'Create student profile',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add student at ${school.name}', style: AppText.h5()),
          const SizedBox(height: 8),
          Text(
            'Input student information to create a student profile at '
            '${school.name}.',
            style: AppText.body(),
          ),
          const SizedBox(height: 24),
          AppTextField(
            key: const Key('student-first'),
            label: 'First name',
            hint: 'Type first name',
            controller: _first,
            errorText: err(missingFirst, 'a first name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          AppTextField(
            key: const Key('student-last'),
            label: 'Last name',
            hint: 'Type last name',
            controller: _last,
            errorText: err(missingLast, 'a last name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          PickerField(
            key: const Key('student-birth'),
            label: 'Birthdate',
            hint: 'Select date',
            value: _birth == null
                ? null
                : DateFormat('dd/MM/y').format(_birth!),
            errorText: _showErrors && _birth == null
                ? 'Please select a Birthdate'
                : null,
            onTap: () async {
              final now = ref.read(clockProvider)();
              final d = await showDatePicker(
                context: context,
                initialDate: _birth ?? DateTime(now.year - 9),
                firstDate: DateTime(now.year - 20),
                lastDate: now,
              );
              if (d != null) setState(() => _birth = d);
            },
          ),
          const SizedBox(height: 20),
          AppDropdown<String>(
            key: const Key('student-gender'),
            label: 'Gender',
            hint: 'Select',
            value: _gender,
            items: const ['Female', 'Male'],
            itemLabel: (g) => g,
            errorText: _showErrors && _gender == null
                ? 'Please select a Gender'
                : null,
            onChanged: (v) => setState(() => _gender = v),
          ),
          const SizedBox(height: 20),
          AppDropdown<int>(
            key: const Key('student-grade'),
            label: 'Grade',
            hint: 'Select',
            value: _grade,
            items: const [1, 2, 3, 4, 5, 6, 7, 8],
            itemLabel: (g) => 'Grade $g',
            errorText: _showErrors && _grade == null
                ? 'Please select a Grade'
                : null,
            onChanged: (v) => setState(() => _grade = v),
          ),
          const SizedBox(height: 16),
          Text(
            'Continue add another students at the selected school, or save '
            'the profile and finish.',
            style: AppText.small().copyWith(color: AppColors.neutral500),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('student-save-another'),
            onPressed: _saving ? null : () => save(another: true),
            child: const Text('Save and continue'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('student-save'),
            onPressed: _saving ? null : () => save(another: false),
            child: const Text('Save and finish'),
          ),
        ],
      ),
    );
  }
}
