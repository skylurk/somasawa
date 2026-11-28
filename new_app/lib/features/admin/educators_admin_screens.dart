import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/auth_repository.dart';
import '../../data/providers.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';
import 'admin_common.dart';

String _schoolNames(Educator e, List<School> schools) {
  final byId = {for (final s in schools) s.id: s.name};
  return e.schoolIds.map((id) => byId[id]).whereType<String>().join(', ');
}

void _showFailure(BuildContext context, AdminException e) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(adminFailureMessage(e.failure))));

/// Figma: "Program coordinator / Managing teachers / Mentor lists".
class MentorListsScreen extends ConsumerStatefulWidget {
  const MentorListsScreen({super.key});

  @override
  ConsumerState<MentorListsScreen> createState() => _MentorListsState();
}

class _MentorListsState extends ConsumerState<MentorListsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final schools = ref.watch(allSchoolsProvider).value ?? const <School>[];
    final mentors =
        (ref.watch(allEducatorsProvider).value ?? const <Educator>[])
            .where((e) => e.role == Role.mentor)
            .toList();
    final q = _search.text.trim().toLowerCase();
    // The coordinator can search by the mentor's name or by a school.
    final shown = mentors
        .where(
          (m) =>
              q.isEmpty ||
              m.fullName.toLowerCase().contains(q) ||
              _schoolNames(m, schools).toLowerCase().contains(q),
        )
        .toList();
    final active = shown.where((m) => m.active).toList();
    final inactive = shown.where((m) => !m.active).toList();

    Widget row(Educator m) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: MenuCard(
        key: Key('mentor-${m.id}'),
        badge: const IconBadge.primary(icon: Symbols.person_rounded, size: 40),
        title: m.fullName,
        subtitle: Text(
          m.active
              ? (_schoolNames(m, schools).isEmpty
                    ? 'No charge school'
                    : _schoolNames(m, schools))
              : 'Inactivated account',
        ),
        onTap: () => context.go('/home/admin/educators/${m.id}'),
      ),
    );

    return HeaderScaffold(
      title: 'Mentor lists',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchBox(
            label: 'Search mentor',
            hint: 'Mentor’s name, school...',
            controller: _search,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 20),
          CountLine(
            mentors.where((m) => m.active).length,
            'Mentors',
            key: const Key('mentors-count'),
          ),
          for (final m in active) row(m),
          if (mentors.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('There are no mentors yet.', style: AppText.body()),
            ),
          if (inactive.isNotEmpty) ...[
            const SizedBox(height: 24),
            CountLine(
              inactive.length,
              inactive.length == 1
                  ? 'Inactivated mentor'
                  : 'Inactivated mentors',
            ),
            for (final m in inactive) row(m),
          ],
        ],
      ),
    );
  }
}

/// Figma: "Mentor lists / Mentor profile" and the coordinator's version of
/// "Teacher profile". One page for every position.
class EducatorProfileScreen extends ConsumerWidget {
  const EducatorProfileScreen({super.key, required this.educatorId});
  final String educatorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentEducatorProvider);
    final all = ref.watch(allEducatorsProvider).value;
    final e = all?.where((x) => x.id == educatorId).firstOrNull;
    final schools = ref.watch(allSchoolsProvider).value ?? const <School>[];
    if (e == null || me == null) {
      return HeaderScaffold(
        title: 'Account profile',
        body: Text(
          all == null ? 'Loading…' : 'This account was not found.',
          style: AppText.body(),
        ),
      );
    }
    final noun = e.role.label.toLowerCase();
    // A program coordinator's account is managed by admins only.
    final canManage =
        e.role != Role.programCoordinator ||
        (ref.watch(isAdminProvider).value ?? false);
    final charge = schools.where((s) => e.schoolIds.contains(s.id)).toList();

    Future<void> setActive(bool active) async {
      final ok = await confirmSheet(
        context,
        title: active ? 'Activate account' : 'Inactivate account',
        message: active
            ? 'Activate the account to let the $noun have access to the '
                  'app and login.'
            : 'Inactivating the account will keep the account and all '
                  'records. The $noun can’t log in with this account.',
        actionLabel: active
            ? 'Confirm activating account'
            : 'Confirm inactivating account',
        destructive: !active,
      );
      if (!ok || !context.mounted) return;
      try {
        await ref
            .read(schoolRepositoryProvider)
            .updateEducator(e.copyWith(active: active));
        refreshDirectory(ref);
      } on AdminException catch (x) {
        if (context.mounted) _showFailure(context, x);
      }
    }

    return HeaderScaffold(
      title: '${e.role == Role.mentor ? 'Mentor' : 'Account'} profile',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Row(
              children: [
                const IconBadge.primary(icon: Symbols.person_rounded, size: 52),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.fullName, style: AppText.body(AppText.medium)),
                      if (charge.isNotEmpty)
                        Text(
                          charge.map((s) => s.name).join(', '),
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
            ('Position', e.role.label),
            ('Username', e.username),
            ('Email', e.email ?? ''),
            ('Phone', e.phone ?? ''),
            if (!e.active) ('Status', 'Inactivated'),
          ]),
          const SizedBox(height: 16),
          if (!canManage)
            Text(
              'Only an admin can change a program coordinator’s account.',
              key: const Key('educator-locked'),
              style: AppText.small().copyWith(color: AppColors.neutral500),
            )
          else
            OutlinedButton.icon(
              key: const Key('educator-edit'),
              icon: const Icon(Symbols.edit_rounded, size: 18),
              label: Text('Edit $noun profile'),
              onPressed: () => context.go('/home/admin/educators/${e.id}/edit'),
            ),
          if (e.role != Role.programCoordinator) ...[
            const SizedBox(height: 28),
            Text(
              e.role == Role.mentor ? 'Charge schools' : 'School',
              style: AppText.h6(),
            ),
            const SizedBox(height: 8),
            CountLine(charge.length, charge.length == 1 ? 'School' : 'Schools'),
            for (final s in charge)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: AppCard(
                  key: Key('charge-${s.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  onTap: () => context.go('/home/admin/schools/${s.id}'),
                  child: Row(
                    children: [
                      const Icon(
                        Symbols.book_5_rounded,
                        size: 18,
                        color: AppColors.primary500,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          (s.tscCode ?? '').isEmpty
                              ? s.name
                              : '${s.name} (${s.tscCode})',
                          style: AppText.body(),
                        ),
                      ),
                      const Icon(Symbols.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
          ],
          // Nobody switches their own account off.
          if (e.id != me.id && canManage) ...[
            const SizedBox(height: 28),
            if (e.active) ...[
              SectionHeading(
                'Inactivate account',
                description:
                    'Inactivate the account when the $noun no longer work.',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('educator-inactivate'),
                icon: const Icon(Symbols.person_off_rounded, size: 18),
                label: Text('Inactivate the $noun account'),
                onPressed: () => setActive(false),
              ),
            ] else ...[
              SectionHeading(
                'Activate account',
                description:
                    'Activate the $noun’s account when the $noun came back '
                    'to the program.',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('educator-activate'),
                icon: const Icon(Symbols.add_circle_rounded, size: 18),
                label: Text('Activate the $noun account'),
                onPressed: () => setActive(true),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Figma: "Edit account profile" and "Edit charge schools", on one page so
/// position and schools are always checked together.
class EducatorEditScreen extends ConsumerStatefulWidget {
  const EducatorEditScreen({super.key, required this.educatorId});
  final String educatorId;

  @override
  ConsumerState<EducatorEditScreen> createState() => _EducatorEditState();
}

class _EducatorEditState extends ConsumerState<EducatorEditScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  Role? _role;
  List<String> _schoolIds = const [];
  bool _filled = false;
  bool _showErrors = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentEducatorProvider);
    final all = ref.watch(allEducatorsProvider).value;
    final e = all?.where((x) => x.id == widget.educatorId).firstOrNull;
    final schools = (ref.watch(allSchoolsProvider).value ?? const <School>[])
        .where((s) => s.active || (e?.schoolIds.contains(s.id) ?? false))
        .toList();
    if (e == null || me == null) {
      return HeaderScaffold(
        title: 'Edit account profile',
        body: Text(
          all == null ? 'Loading…' : 'This account was not found.',
          style: AppText.body(),
        ),
      );
    }
    if (!_filled) {
      _filled = true;
      _first.text = e.firstName;
      _last.text = e.lastName;
      _email.text = e.email ?? '';
      _phone.text = e.phone ?? '';
      _role = e.role;
      _schoolIds = e.schoolIds;
    }
    final role = _role!;
    final schoolError = schoolAssignmentError(role, _schoolIds);
    final missingFirst = _first.text.trim().isEmpty;
    final missingLast = _last.text.trim().isEmpty;

    Future<void> save() async {
      if (missingFirst || missingLast || schoolError != null) {
        setState(() => _showErrors = true);
        return;
      }
      setState(() => _saving = true);
      try {
        await ref
            .read(schoolRepositoryProvider)
            .updateEducator(
              Educator(
                id: e.id,
                username: e.username,
                firstName: _first.text.trim(),
                lastName: _last.text.trim(),
                role: role,
                schoolIds: role == Role.programCoordinator
                    ? const []
                    : _schoolIds,
                email: _email.text.trim().isEmpty ? null : _email.text.trim(),
                phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
                tscCode: e.tscCode,
                active: e.active,
                mustChangePassword: e.mustChangePassword,
              ),
            );
        refreshDirectory(ref);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Changes saved.')));
        context.go('/home/admin/educators/${e.id}');
      } on AdminException catch (x) {
        if (!context.mounted) return;
        setState(() => _saving = false);
        _showFailure(context, x);
      }
    }

    return HeaderScaffold(
      title: 'Edit account profile',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            key: const Key('edit-first'),
            label: 'First name',
            controller: _first,
            errorText: _showErrors && missingFirst
                ? 'Please enter a first name'
                : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          AppTextField(
            key: const Key('edit-last'),
            label: 'Last name',
            controller: _last,
            errorText: _showErrors && missingLast
                ? 'Please enter a last name'
                : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          AppTextField(
            key: const Key('edit-email'),
            label: 'Email',
            hint: 'Type email account',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            suggestions: false,
          ),
          const SizedBox(height: 20),
          AppTextField(
            key: const Key('edit-phone'),
            label: 'Phone number',
            hint: 'Type phone number',
            controller: _phone,
            keyboardType: TextInputType.phone,
          ),
          // Changing your own position could lock you out of this page.
          if (e.id != me.id) ...[
            const SizedBox(height: 20),
            AppDropdown<Role>(
              key: const Key('edit-role'),
              label: 'Position',
              hint: 'Select an educator’s position',
              value: role,
              items: ref.watch(assignableRolesProvider),
              itemLabel: (r) => r.label,
              onChanged: (r) => setState(() => _role = r ?? role),
            ),
          ],
          if (role != Role.programCoordinator) ...[
            const SizedBox(height: 24),
            FieldLabel(
              role == Role.mentor ? 'Charge schools' : 'Assigned school',
              error: _showErrors && schoolError != null,
            ),
            SchoolChecklist(
              schools: schools,
              selected: _schoolIds,
              single: role != Role.mentor,
              onChanged: (ids) => setState(() => _schoolIds = ids),
            ),
            if (_showErrors && schoolError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 16),
                child: Text(
                  schoolError,
                  key: const Key('edit-school-error'),
                  style: AppText.xSmall().copyWith(color: AppColors.error500),
                ),
              ),
          ],
          const SizedBox(height: 28),
          FilledButton(
            key: const Key('edit-save'),
            onPressed: _saving ? null : save,
            child: const Text('Save changes'),
          ),
        ],
      ),
    );
  }
}

/// Figma: "Create educator account", steps 1 and 2 and the complete page.
class CreateEducatorScreen extends ConsumerStatefulWidget {
  const CreateEducatorScreen({super.key});

  @override
  ConsumerState<CreateEducatorScreen> createState() => _CreateEducatorState();
}

class _CreateEducatorState extends ConsumerState<CreateEducatorScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  Role? _role;
  List<String> _schoolIds = const [];
  int _step = 0;
  bool _showErrors = false;
  bool _saving = false;
  bool _usernameTaken = false;
  Educator? _created;

  List<TextEditingController> get _fields => [
    _first,
    _last,
    _username,
    _password,
    _email,
    _phone,
  ];

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  void _reset() => setState(() {
    for (final c in _fields) {
      c.clear();
    }
    _role = null;
    _schoolIds = const [];
    _step = 0;
    _showErrors = false;
    _saving = false;
    _usernameTaken = false;
    _created = null;
  });

  String get _cleanUsername => _username.text.trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final everyone =
        ref.watch(allEducatorsProvider).value ?? const <Educator>[];
    final schools = (ref.watch(allSchoolsProvider).value ?? const <School>[])
        .where((s) => s.active)
        .toList();

    if (_created != null) return _done(context, _created!);

    final missingFirst = _first.text.trim().isEmpty;
    final missingLast = _last.text.trim().isEmpty;
    final badUsername =
        _cleanUsername.isEmpty ||
        !RegExp(r'^[a-z0-9._-]+$').hasMatch(_cleanUsername);
    final weak = !isAcceptablePassword(_password.text);

    Future<void> toSchools() async {
      if (missingFirst || missingLast || badUsername || weak || _role == null) {
        setState(() => _showErrors = true);
        return;
      }
      if (everyone.any((e) => e.username.toLowerCase() == _cleanUsername)) {
        setState(() => _usernameTaken = true);
        return;
      }
      // The designs double-check before making a second account for what
      // looks like the same person.
      final first = _first.text.trim().toLowerCase();
      final last = _last.text.trim().toLowerCase();
      final twin = everyone.any(
        (e) =>
            e.firstName.toLowerCase() == first &&
            e.lastName.toLowerCase() == last,
      );
      if (twin) {
        final go = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Possible duplicate'),
            content: Text(
              'An account named ${_first.text.trim()} ${_last.text.trim()} '
              'already exists. Create another?',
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
      setState(() {
        _step = 1;
        _showErrors = false;
        if (_role == Role.programCoordinator) _schoolIds = const [];
      });
    }

    Future<void> create() async {
      final role = _role!;
      if (schoolAssignmentError(role, _schoolIds) != null) {
        setState(() => _showErrors = true);
        return;
      }
      setState(() => _saving = true);
      try {
        final created = await ref
            .read(schoolRepositoryProvider)
            .createEducator(
              Educator(
                id: '',
                username: _cleanUsername,
                firstName: _first.text.trim(),
                lastName: _last.text.trim(),
                role: role,
                schoolIds: _schoolIds,
                email: _email.text.trim().isEmpty ? null : _email.text.trim(),
                phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
              ),
              password: _password.text,
            );
        refreshDirectory(ref);
        if (mounted) setState(() => _created = created);
      } on AdminException catch (x) {
        if (!context.mounted) return;
        setState(() {
          _saving = false;
          if (x.failure == AdminFailure.usernameTaken) {
            _usernameTaken = true;
            _step = 0;
          }
        });
        _showFailure(context, x);
      }
    }

    final header = StepHeader(
      labels: [_step == 0 ? 'Personal info' : 'Account info', 'Assign school'],
      current: _step,
    );

    if (_step == 0) {
      return HeaderScaffold(
        title: 'Create educator account',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 24),
            Text('Personal information', style: AppText.h6()),
            const SizedBox(height: 4),
            Text(
              'Fill the fields below to input personal information.',
              style: AppText.small(),
            ),
            const SizedBox(height: 20),
            AppTextField(
              key: const Key('new-first'),
              label: 'First name',
              hint: 'Type first name',
              controller: _first,
              errorText: _showErrors && missingFirst
                  ? 'Please enter a first name'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            AppTextField(
              key: const Key('new-last'),
              label: 'Last name',
              hint: 'Type last name',
              controller: _last,
              errorText: _showErrors && missingLast
                  ? 'Please enter a last name'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            AppTextField(
              key: const Key('new-username'),
              label: 'Username (to log-in)',
              hint: 'Type lower cases',
              controller: _username,
              suggestions: false,
              keyboardType: TextInputType.emailAddress,
              errorText: _usernameTaken
                  ? adminFailureMessage(AdminFailure.usernameTaken)
                  : _showErrors && badUsername
                  ? 'Use lower-case letters and numbers without spaces.'
                  : null,
              onChanged: (_) => setState(() => _usernameTaken = false),
            ),
            const SizedBox(height: 6),
            Text(
              '* Suggestion: make username in first and last name in lower '
              'cases without spaces.',
              style: AppText.xSmall().copyWith(color: AppColors.neutral500),
            ),
            const SizedBox(height: 20),
            AppTextField(
              key: const Key('new-temp-password'),
              label: 'Password (to log-in)',
              hint: 'Type password',
              controller: _password,
              obscure: true,
              suggestions: false,
              errorText: _showErrors && weak
                  ? adminFailureMessage(AdminFailure.weakPassword)
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            Text(
              '* Suggestion: make a temporary and easy password of at least '
              '8 characters. The educator is asked to choose their own the '
              'first time they log in.',
              style: AppText.xSmall().copyWith(color: AppColors.neutral500),
            ),
            const SizedBox(height: 20),
            AppTextField(
              key: const Key('new-email'),
              label: 'Email',
              hint: 'Type email account',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              suggestions: false,
            ),
            const SizedBox(height: 20),
            AppTextField(
              key: const Key('new-phone'),
              label: 'Phone number',
              hint: 'Type phone number',
              controller: _phone,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 20),
            AppDropdown<Role>(
              key: const Key('new-role'),
              label: 'Position',
              hint: 'Select an educator’s position',
              value: _role,
              items: ref.watch(assignableRolesProvider),
              itemLabel: (r) => r.label,
              errorText: _showErrors && _role == null
                  ? 'Please select a Position'
                  : null,
              onChanged: (r) => setState(() {
                _role = r;
                _schoolIds = const [];
              }),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              key: const Key('new-continue'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Symbols.arrow_forward_rounded, size: 18),
              label: const Text('Continue to assign school'),
              onPressed: toSchools,
            ),
          ],
        ),
      );
    }

    final role = _role!;
    final schoolError = schoolAssignmentError(role, _schoolIds);
    return HeaderScaffold(
      title: 'Create educator account',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                const IconBadge.primary(icon: Symbols.person_rounded, size: 52),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_first.text.trim()} ${_last.text.trim()}',
                        style: AppText.body(AppText.medium),
                      ),
                      Text(role.label, style: AppText.small()),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Assign school', style: AppText.h6()),
          const SizedBox(height: 4),
          Text(switch (role) {
            Role.programCoordinator =>
              'Program coordinator will have access to every schools.',
            Role.mentor => 'Tick the school(s) to assign.',
            _ => 'Tick the school to assign.',
          }, style: AppText.small()),
          if (role != Role.programCoordinator) ...[
            const SizedBox(height: 20),
            FieldLabel(
              'Assigned school(s)',
              error: _showErrors && schoolError != null,
            ),
            SchoolChecklist(
              schools: schools,
              selected: _schoolIds,
              single: role != Role.mentor,
              onChanged: (ids) => setState(() => _schoolIds = ids),
            ),
            if (_showErrors && schoolError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 16),
                child: Text(
                  schoolError,
                  style: AppText.xSmall().copyWith(color: AppColors.error500),
                ),
              ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('new-create'),
            onPressed: _saving ? null : create,
            child: Text(_saving ? 'Creating…' : 'Create an educator account'),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('new-back'),
            onPressed: _saving ? null : () => setState(() => _step = 0),
            child: const Text('Back to personal info'),
          ),
        ],
      ),
    );
  }

  Widget _done(BuildContext context, Educator created) => HeaderScaffold(
    title: 'Create educator account',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 32),
        const Icon(
          Symbols.check_circle_rounded,
          size: 96,
          color: AppColors.primary500,
        ),
        const SizedBox(height: 24),
        Text(
          'Account created',
          key: const Key('new-done'),
          textAlign: TextAlign.center,
          style: AppText.h5(),
        ),
        const SizedBox(height: 8),
        Text(
          '${created.fullName} can now log in as “${created.username}” with '
          'the password you set, and will be asked to choose a new one.\n'
          'Continue add another account, or go back to admin menu.',
          textAlign: TextAlign.center,
          style: AppText.body(),
        ),
        const SizedBox(height: 28),
        OutlinedButton(
          key: const Key('new-another'),
          onPressed: _reset,
          child: const Text('Create another account'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('new-to-admin'),
          onPressed: () => context.go('/home/admin'),
          child: const Text('Go back to admin'),
        ),
      ],
    ),
  );
}
