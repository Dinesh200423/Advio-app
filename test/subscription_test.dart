import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/data/session.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';

import 'helpers.dart';

void main() {
  final now = DateTime(2026, 6, 15, 10);

  test('trials, plans and cancellations lock at the right moment', () {
    Subscription trial(int days) => Subscription(
      state: SubscriptionState.trialing,
      trialEndsAt: now.add(Duration(days: days)),
    );
    expect(trial(7).isLocked(now), isFalse);
    expect(trial(7).trialDaysLeft(now), 7);
    expect(trial(0).isLocked(now), isTrue);
    expect(trial(-1).trialDaysLeft(now), 0);

    final cancelled = Subscription(
      state: SubscriptionState.cancelled,
      trialEndsAt: now.subtract(const Duration(days: 40)),
      renewsAt: now.add(const Duration(days: 5)),
    );
    expect(cancelled.isLocked(now), isFalse);
    expect(cancelled.isLocked(now.add(const Duration(days: 6))), isTrue);
    expect(cancelled.copyWith(state: SubscriptionState.active).isLocked(now), isFalse);
  });

  testWidgets('an ended trial closes the app, and subscribing opens it again', (tester) async {
    final container = await pumpDemo(tester, '/leads');
    container.read(subscriptionProvider.notifier).previewTrial(0);
    await tester.pumpAndSettle();
    expect(find.text('Your free trial has ended.'), findsOneWidget);

    // Other pages are not reachable while closed.
    container.read(routerProvider).go('/customers');
    await tester.pumpAndSettle();
    expect(find.text('Your free trial has ended.'), findsOneWidget);

    await tester.tap(find.text('Choose a plan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your free trial ended on'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Subscribe'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Subscribe')),
    );
    await tester.pumpAndSettle();

    expect(container.read(subscriptionProvider).state, SubscriptionState.active);
    expect(find.text('Your free trial has ended.'), findsNothing);
    expect(find.text('Home'), findsWidgets);
  });

  testWidgets('someone who is not the owner is told to ask the owner', (tester) async {
    final container = await pumpDemo(tester, '/');
    container.read(previewAsProvider.notifier).set('m2');
    container.read(subscriptionProvider.notifier).previewTrial(0);
    await tester.pumpAndSettle();
    expect(find.textContaining('Only the owner can renew'), findsOneWidget);
    expect(find.text('Choose a plan'), findsNothing);
  });

  testWidgets('cancelling keeps the plan working until the paid date', (tester) async {
    final container = await pumpDemo(tester, '/subscription');
    container.read(subscriptionProvider.notifier).subscribe();
    await tester.pumpAndSettle();
    expect(find.text('Your plan is active.'), findsOneWidget);

    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'Cancel subscription'));
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Cancel subscription')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your plan is cancelled.'), findsOneWidget);
    expect(container.read(lockedProvider), isFalse);
  });

  testWidgets('the trial note on Today is only a link for the owner', (tester) async {
    final container = await pumpDemo(tester, '/');
    expect(find.text('Choose a plan'), findsOneWidget);
    container.read(previewAsProvider.notifier).set('m3');
    await tester.pumpAndSettle();
    expect(find.textContaining('left in your free trial'), findsOneWidget);
    expect(find.text('Choose a plan'), findsNothing);
  });
}
