import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/auth_repository.dart';
import 'auth_controller.dart';

/// Figma: Regular teacher's view / "Login".
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _usernameError;
  String? _passwordError;
  String? _formError;
  bool _busy = false;

  /// On the website the app lives under /app and the site has its own
  /// sign-in page at the front door, laid out for a computer screen.
  /// Signed-out visitors are sent there instead of seeing this phone form.
  static final bool _siteHasLoginPage =
      kIsWeb && Uri.base.path.startsWith('/app');

  @override
  void initState() {
    super.initState();
    if (_siteHasLoginPage) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => launchUrl(Uri.base.resolve('/'), webOnlyWindowName: '_self'),
      );
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final username = _username.text.trim();
    final password = _password.text;
    setState(() {
      _usernameError = username.isEmpty ? 'Type your username.' : null;
      _passwordError = password.isEmpty ? 'Type your password.' : null;
      _formError = null;
    });
    if (username.isEmpty || password.isEmpty) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .signIn(username, password);
      // The router redirects once the auth state changes.
    } on AuthException catch (e) {
      if (mounted) setState(() => _formError = authFailureMessage(e.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _forgotPassword() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Forgot password?'),
      content: const Text(
        'Ask your program coordinator to give you a new temporary '
        'password. You will choose your own after you log in.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => _siteHasLoginPage
      ? const Scaffold(body: SizedBox.shrink())
      : _form(context);

  Widget _form(BuildContext context) => HeaderScaffold(
    title: 'Login',
    body: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          AppTextField(
            key: const Key('login-username'),
            label: 'Username',
            hint: 'Type username or email',
            controller: _username,
            errorText: _usernameError,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            // Email-style keyboard: no auto-capitals, no autocorrect.
            keyboardType: TextInputType.emailAddress,
            suggestions: false,
          ),
          const SizedBox(height: 32),
          AppTextField(
            key: const Key('login-password'),
            label: 'Password',
            hint: 'Type password',
            controller: _password,
            obscure: true,
            errorText: _passwordError,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _submit(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _forgotPassword,
              child: const Text('Forgot password?'),
            ),
          ),
          if (_formError != null) ...[
            const SizedBox(height: 8),
            Text(
              _formError!,
              key: const Key('login-error'),
              style: AppText.small().copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('login-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Logging in…' : 'Login'),
          ),
        ],
      ),
    ),
  );
}
