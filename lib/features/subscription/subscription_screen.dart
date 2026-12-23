import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';

class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberProvider);
    final locked = ref.watch(lockedProvider);

    Widget scaffold(Widget body) => Scaffold(
      appBar: AppBar(
        title: const Text('Subscription'),
        // A closed workspace has nowhere to go back to except the lock screen.
        leading: locked ? BackButton(onPressed: () => context.go('/locked')) : null,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(child: body),
        ),
      ),
    );

    if (!me.role.canManageSubscription) {
      return scaffold(
        const EmptyNote(
          title: 'Only the owner manages the subscription',
          body: 'Ask your owner if the plan needs to change.',
        ),
      );
    }

    final sub = ref.watch(subscriptionProvider);
    final now = ref.watch(nowProvider);
    final currency = ref.watch(businessProvider).currency;
    final demo = ref.watch(sessionProvider.select((s) => s.demo));
    final notifier = ref.read(subscriptionProvider.notifier);

    final (headline, detail) = switch (sub.state) {
      SubscriptionState.trialing when locked => (
        'Your free trial ended on ${shortDate(sub.trialEndsAt, now)}.',
        'Choose a plan to open your workspace again. Nothing has been deleted.',
      ),
      SubscriptionState.trialing => (
        sub.trialDaysLeft(now) == 0
            ? 'Your free trial ends today.'
            : '${plural(sub.trialDaysLeft(now), 'day')} left in your free trial.',
        'It ends on ${shortDate(sub.trialEndsAt, now)}. Subscribe any time before then and nothing changes.',
      ),
      SubscriptionState.active => (
        'Your plan is active.',
        'It renews on ${shortDate(sub.renewsAt ?? now, now)}.',
      ),
      SubscriptionState.cancelled when locked => (
        'Your plan has ended.',
        'Choose a plan to open your workspace again. Nothing has been deleted.',
      ),
      SubscriptionState.cancelled => (
        'Your plan is cancelled.',
        'It keeps working until ${shortDate(sub.renewsAt ?? now, now)} and will not renew.',
      ),
      SubscriptionState.pastDue => (
        'Your last payment did not go through.',
        'Update your payment to keep the workspace open.',
      ),
      _ => ('Your workspace is closed.', 'Choose a plan to open it again.'),
    };
    final payInApp = notifier.canPayInApp;
    final canSubscribe = payInApp && sub.state != SubscriptionState.active;

    Future<void> confirm({
      required String title,
      required String body,
      required String action,
      required VoidCallback onConfirm,
    }) async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Not now'),
            ),
            TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(action)),
          ],
        ),
      );
      if (ok == true) onConfirm();
    }

    return scaffold(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(headline, style: Type.display),
          const SizedBox(height: Gap.sm),
          Text(detail, style: Type.body),
          const SectionHeader('The plan'),
          Figure(money(monthlyPrice, currency), 'per month, for your whole team'),
          const SizedBox(height: Gap.md),
          for (final line in const [
            'Leads, customers, tasks and projects with no limits.',
            'Quotations and invoices with PDF downloads, and payment tracking.',
            'Reports, expenses and alerts.',
            'Owner, admin, manager and staff roles.',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.xs),
              child: Text(line, style: Type.small),
            ),
          const SizedBox(height: Gap.lg),
          if (canSubscribe)
            FilledButton(
              onPressed: () => confirm(
                title: 'Start the monthly plan?',
                body:
                    '${money(monthlyPrice, currency)} a month. You can cancel any time and keep working until the month you paid for ends.',
                action: 'Subscribe',
                onConfirm: () {
                  notifier.subscribe();
                  if (locked) context.go('/');
                },
              ),
              child: Text(
                sub.state == SubscriptionState.trialing ? 'Subscribe' : 'Choose this plan',
              ),
            ),
          if (payInApp && sub.state == SubscriptionState.active)
            OutlinedButton(
              onPressed: () => confirm(
                title: 'Cancel your subscription?',
                body:
                    'It will not renew. You can keep working until ${shortDate(sub.renewsAt ?? now, now)}, and your data stays safe after that.',
                action: 'Cancel subscription',
                onConfirm: notifier.cancel,
              ),
              child: const Text('Cancel subscription'),
            ),
          const SizedBox(height: Gap.sm),
          Text(
            payInApp
                ? 'Payments are taken securely by our payment provider. Until it is connected, subscribing here only switches the plan on in this app.'
                : 'Online payment is being set up. To subscribe or change your plan now, contact ADVIO and we will switch it on for you. Your workspace updates the moment the plan changes.',
            style: Type.micro,
          ),
          if (demo) ...[
            const SectionHeader('Try the trial states'),
            Text('Sample workspace only.', style: Type.small),
            const SizedBox(height: Gap.sm),
            FilterChips<int>(
              options: const [(7, 'Seven days left'), (2, 'Two days left'), (0, 'Trial ended')],
              selected: -1,
              onSelected: (days) {
                notifier.previewTrial(days);
                if (days <= 0) context.go('/locked');
              },
            ),
          ],
        ],
      ),
    );
  }
}
