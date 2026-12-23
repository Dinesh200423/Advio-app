import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/backend/backend.dart';
import '../../data/session.dart';
import 'auth_layout.dart';

/// Busy and error state for a form that talks to the server.
mixin _Submitting<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  bool busy = false;
  String? error;

  Future<void> submit(Future<void> Function() run) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await run();
    } on BackendFailure catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with _Submitting {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    submit(() => ref.read(sessionProvider.notifier).signIn(_email.text.trim(), _password.text));
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Sign in',
      subtitle: 'Manage your business, from leads to payments.',
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: emailField,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: _password,
                  obscureText: _hidden,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    suffixIcon: TextButton(
                      onPressed: () => setState(() => _hidden = !_hidden),
                      child: Text(_hidden ? 'Show' : 'Hide'),
                    ),
                  ),
                  validator: passwordField,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Gap.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => context.go('/forgot'),
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: Gap.sm),
                FormError(error),
                FilledButton(
                  onPressed: busy ? null : _submit,
                  child: Text(busy ? 'Signing in…' : 'Sign in'),
                ),
                const SizedBox(height: Gap.sm),
                OutlinedButton(
                  onPressed: () => context.go('/register'),
                  child: const Text('Create an account'),
                ),
                const SizedBox(height: Gap.lg),
                Center(
                  child: TextButton(
                    onPressed: ref.read(sessionProvider.notifier).useDemo,
                    child: const Text('Look around with sample data'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> with _Submitting {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _agreed = false;
  bool _showAgreeError = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final valid = _form.currentState!.validate();
    setState(() => _showAgreeError = !_agreed);
    if (!valid || !_agreed) return;
    submit(
      () => ref
          .read(sessionProvider.notifier)
          .register(name: _name.text.trim(), email: _email.text.trim(), password: _password.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Create your account',
      subtitle: 'Start a 7-day free trial. No card needed.',
      back: () => context.go('/login'),
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(labelText: 'Your name'),
                  validator: (v) => requiredField(v, 'Enter your name.'),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: emailField,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    helperText: 'At least 8 characters.',
                  ),
                  validator: passwordField,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Gap.md),
                CheckboxListTile(
                  value: _agreed,
                  onChanged: (v) => setState(() {
                    _agreed = v ?? false;
                    if (_agreed) _showAgreeError = false;
                  }),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text('I agree to the Terms and the Privacy Policy', style: Type.small),
                  subtitle: _showAgreeError
                      ? Text(
                          'Agree to the terms to create an account.',
                          style: Type.micro.copyWith(color: Palette.clay),
                        )
                      : null,
                ),
                Wrap(
                  spacing: Gap.sm,
                  children: [
                    TextButton(
                      onPressed: () => context.push('/terms'),
                      child: const Text('Read the Terms'),
                    ),
                    TextButton(
                      onPressed: () => context.push('/privacy'),
                      child: const Text('Read the Privacy Policy'),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.md),
                FormError(error),
                FilledButton(
                  onPressed: busy ? null : _submit,
                  child: Text(busy ? 'Creating account…' : 'Create account'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key});
  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> with _Submitting {
  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final notifier = ref.read(sessionProvider.notifier);
    return AuthLayout(
      title: 'Check your email',
      subtitle: 'We sent a confirmation link to ${session.email}. Open it to continue.',
      children: [
        FormError(error),
        FilledButton(
          onPressed: busy ? null : () => submit(notifier.confirmEmail),
          child: Text(busy ? 'Checking…' : 'I have confirmed my email'),
        ),
        const SizedBox(height: Gap.sm),
        OutlinedButton(
          onPressed: busy
              ? null
              : () => submit(() async {
                  await notifier.resendConfirmation();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Confirmation email sent again to ${session.email}.')),
                    );
                  }
                }),
          child: const Text('Send the email again'),
        ),
        const SizedBox(height: Gap.sm),
        Center(
          child: TextButton(
            onPressed: notifier.signOut,
            child: const Text('Use a different email'),
          ),
        ),
      ],
    );
  }
}

class ForgotScreen extends ConsumerStatefulWidget {
  const ForgotScreen({super.key});
  @override
  ConsumerState<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends ConsumerState<ForgotScreen> with _Submitting {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    submit(() async {
      await ref.read(sessionProvider.notifier).sendPasswordReset(_email.text.trim());
      if (mounted) setState(() => _sent = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Reset your password',
      subtitle: _sent
          ? 'If ${_email.text.trim()} has an account, a reset link is on its way.'
          : 'Enter your email and we will send you a link to choose a new password.',
      back: () => context.go('/login'),
      children: [
        if (_sent)
          FilledButton(onPressed: () => context.go('/login'), child: const Text('Back to sign in'))
        else
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: emailField,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Gap.lg),
                FormError(error),
                FilledButton(
                  onPressed: busy ? null : _submit,
                  child: Text(busy ? 'Sending…' : 'Send reset link'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Opened by a password-reset link: choose a new password, then carry on into the app.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});
  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> with _Submitting {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    submit(() => ref.read(sessionProvider.notifier).setNewPassword(_password.text));
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Choose a new password',
      subtitle: 'For ${ref.watch(sessionProvider).email}. You will stay signed in.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: 'New password',
                  helperText: 'At least 8 characters.',
                ),
                validator: passwordField,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _again,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Type it again'),
                validator: (v) => v == _password.text ? null : 'The two passwords are different.',
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: Gap.lg),
              FormError(error),
              FilledButton(
                onPressed: busy ? null : _submit,
                child: Text(busy ? 'Saving…' : 'Save password'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
