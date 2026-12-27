import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../ui/widgets.dart';

/// Shown for an address the app does not know, such as an old or mistyped link.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Page not found')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
        child: Frame(
          child: EmptyNote(
            title: 'This page does not exist',
            body: 'The link may be old or mistyped. Your records are safe.',
            action: 'Go to home',
            onAction: () => context.go('/'),
          ),
        ),
      ),
    ),
  );
}
