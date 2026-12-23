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
      appBar: back == null ? null : AppBar(leading: BackButton(onPressed: back)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.lg),
          child: Frame(
            maxWidth: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (back == null) const SizedBox(height: Gap.lg),
                const Wordmark(),
                const SizedBox(height: Gap.xl),
                Text(title, style: Type.display),
                if (subtitle != null) ...[
                  const SizedBox(height: Gap.sm),
                  Text(subtitle!, style: Type.small.copyWith(fontSize: 15)),
                ],
                const SizedBox(height: Gap.lg),
                ...children,
              ],
            ),
          ),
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
