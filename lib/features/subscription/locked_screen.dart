import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/widgets.dart';

/// Shown instead of the app once the trial or plan has run out. Nothing is deleted while it is shown.
class LockedScreen extends ConsumerWidget {
  const LockedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscription = ref.watch(subscriptionProvider);
    final business = ref.watch(businessProvider);
    final me = ref.watch(currentMemberProvider);
    final owner = ref.watch(membersProvider).where((m) => m.role == Role.owner).firstOrNull;
    final wasTrial = subscription.state == SubscriptionState.trialing;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.lg),
          child: Frame(
            maxWidth: 480,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Gap.xl),
                const Wordmark(),
                const SizedBox(height: Gap.xl),
                Text(
                  wasTrial ? 'Your free trial has ended.' : 'Your subscription has ended.',
                  style: Type.display,
                ),
                const SizedBox(height: Gap.md),
                Text(
                  'Everything ${business.name.isEmpty ? 'in this workspace' : 'at ${business.name}'} is safe: leads, customers, quotations, invoices and payments. It opens again as soon as a plan is active.',
                  style: Type.body,
                ),
                const SizedBox(height: Gap.lg),
                if (me.role.canManageSubscription)
                  FilledButton(
                    onPressed: () => context.go('/subscription'),
                    child: const Text('Choose a plan'),
                  )
                else
                  Text(
                    'Only the owner can renew${owner == null ? '' : ', and that is ${owner.name}'}. Ask them to choose a plan.',
                    style: Type.small.copyWith(color: Palette.ink),
                  ),
                const SizedBox(height: Gap.md),
                OutlinedButton(
                  onPressed: ref.read(sessionProvider.notifier).signOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
