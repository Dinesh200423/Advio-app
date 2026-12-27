import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../ui/widgets.dart';

/// Shared frame for the screens people see before they are signed in.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.back,
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final VoidCallback? back;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Palette.lime,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              padding: EdgeInsets.fromLTRB(
                Gap.lg,
                MediaQuery.paddingOf(context).top + Gap.md,
                Gap.lg,
                28,
              ),
              child: Frame(
                maxWidth: 420,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          if (back != null)
                            Transform.translate(
                              offset: const Offset(-12, 0),
                              child: BackButton(onPressed: back),
                            ),
                          const Wordmark(),
                        ],
                      ),
                    ),
                    const SizedBox(height: Gap.lg),
                    Text(title, style: Type.display),
                    if (subtitle != null) ...[
                      const SizedBox(height: Gap.xs),
                      Text(subtitle!, style: Type.body),
                    ],
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(Gap.lg),
                child: Frame(
                  maxWidth: 420,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? requiredField(String? v, String message) =>
    (v == null || v.trim().isEmpty) ? message : null;

String? emailField(String? v) {
  final text = v?.trim() ?? '';
  if (text.isEmpty) return 'Enter your email address.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
    return 'This email address is not valid.';
  }
  return null;
}

String? passwordField(String? v) {
  if (v == null || v.isEmpty) return 'Enter your password.';
  if (v.length < 8) return 'Use at least 8 characters.';
  return null;
}

/// A message under a form when the server refuses, in the error colour and announced to
/// screen readers.
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Semantics(
        liveRegion: true,
        child: Text(message!, style: Type.small.copyWith(color: Palette.clay)),
      ),
    );
  }
}

/// Shown for the moment after launch while the saved sign-in is checked.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wordmark(),
            SizedBox(height: Gap.lg),
            SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, semanticsLabel: 'Loading'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A password box with an eye button to show or hide what is typed.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.helperText,
    this.validator,
    this.autofillHints = const [AutofillHints.password],
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? helperText;
  final FormFieldValidator<String>? validator;
  final Iterable<String> autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helperText,
        suffixIcon: IconButton(
          tooltip: _hidden ? 'Show password' : 'Hide password',
          icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
      validator: widget.validator,
      onFieldSubmitted: widget.onSubmitted,
    );
  }
}
