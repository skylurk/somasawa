import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/auth_repository.dart';
import 'auth_controller.dart';

/// Figma: Regular teacher's view / "New password".
/// Shown right after login while the educator still has the temporary
/// password a coordinator gave them.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> {
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!isAcceptablePassword(_password.text)) {
      setState(() => _error = authFailureMessage(AuthFailure.weakPassword));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .setNewPassword(_password.text);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = authFailureMessage(e.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => HeaderScaffold(
    title: 'New password',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Setting a new password', style: AppText.h5()),
        const SizedBox(height: 8),
        Text('Type new password and login.', style: AppText.body()),
        const SizedBox(height: 24),
        AppTextField(
          key: const Key('new-password'),
          label: 'New password',
          hint: 'Type new password',
          controller: _password,
          obscure: true,
          errorText: _error,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 32),
        FilledButton(
          key: const Key('new-password-submit'),
          onPressed: _busy ? null : _submit,
          child: const Text('Login'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy
              ? null
              : () => ref.read(authControllerProvider.notifier).signOut(),
          child: const Text('Back to login'),
        ),
      ],
    ),
  );
}
