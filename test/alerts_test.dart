import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/alerts.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/data/session.dart';
import 'package:freelance_os/domain/entities.dart';

import 'helpers.dart';

void main() {
  testWidgets('signing in works out what is overdue, once', (tester) async {
    final container = await pumpDemo(tester, '/');
    final mine = container.read(myAlertsProvider);
    expect(mine.map((n) => n.title), contains('Task overdue'));
    // The seeded overdue invoice alert is not repeated by the sync.
    expect(mine.where((n) => n.key == 'invoice-overdue:i1'), hasLength(1));
    final count = mine.length;

    container.read(alertsProvider).syncDueAlerts();
    container.read(alertsProvider).syncDueAlerts();
    expect(container.read(myAlertsProvider), hasLength(count));
  });

  testWidgets('assigning a task to someone else alerts them, not you', (tester) async {
    final container = await pumpDemo(tester, '/work/tasks/new');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'What needs doing?'),
      'Update the portfolio',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiran Babu').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Save task'));

    final sent = container
        .read(notificationsProvider)
        .where((n) => n.title == 'A task was assigned to you');
    expect(sent.single.userId, 'm4');
    expect(sent.single.body, 'Update the portfolio');
    expect(
      container.read(myAlertsProvider).any((n) => n.title == 'A task was assigned to you'),
      isFalse,
    );
  });

  testWidgets('assigning a task to yourself sends nothing', (tester) async {
    final container = await pumpDemo(tester, '/work/tasks/new');
    await tester.enterText(find.widgetWithText(TextFormField, 'What needs doing?'), 'My own task');
    await tapVisible(tester, find.text('Save task'));
    expect(container.read(notificationsProvider).any((n) => n.body == 'My own task'), isFalse);
  });

  testWidgets('a decided quotation alerts the other admin', (tester) async {
    final container = await pumpDemo(tester, '/billing/quotations/q1');
    await tapVisible(tester, find.text('Mark as accepted'));
    final sent = container
        .read(notificationsProvider)
        .where((n) => n.key == 'quotation-accepted:q1');
    expect(sent.map((n) => n.userId), ['m2']); // Priya is the other admin
    expect(sent.single.title, 'Quotation QT-0003 was accepted');
  });

  testWidgets('the alerts list opens the item and marks it read', (tester) async {
    final container = await pumpDemo(tester, '/notifications');
    expect(find.text('Mark all as read'), findsOneWidget);
    final before = container.read(unreadAlertsProvider);
    expect(before, greaterThan(0));

    await tester.tap(find.text('Invoice INV-0004 is overdue'));
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, '/billing/invoices/i1');
    expect(container.read(unreadAlertsProvider), before - 1);

    container.read(routerProvider).go('/notifications');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(container.read(unreadAlertsProvider), 0);
    expect(find.text('Mark all as read'), findsNothing);
  });

  testWidgets('a new account has no alerts and says so', (tester) async {
    final container = await pumpApp(tester);
    container.read(sessionProvider.notifier).register(name: 'Asha', email: 'asha@example.com');
    container.read(sessionProvider.notifier).confirmEmail();
    container
        .read(sessionProvider.notifier)
        .finishOnboarding(const Business(name: 'Asha Studio', type: 'Freelancer'));
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/notifications');
    await tester.pumpAndSettle();
    expect(find.text('No alerts yet'), findsOneWidget);
  });
}
