import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/data/session.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/features/reports/report_logic.dart';

import 'helpers.dart';

void main() {
  testWidgets('saving settings updates the business and checks the prefix', (tester) async {
    final container = await pumpDemo(tester, '/settings');
    await tester.enterText(find.widgetWithText(TextFormField, 'Business name'), 'Orbit Labs');
    await tester.enterText(find.widgetWithText(TextFormField, 'Invoice prefix'), 'IN-9');
    await tapVisible(tester, find.text('Save settings'));
    expect(find.text('Use 1 to 6 letters.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Invoice prefix'), 'bill');
    await tapVisible(tester, find.text('Save settings'));
    final b = container.read(businessProvider);
    expect(b.name, 'Orbit Labs');
    expect(b.invoicePrefix, 'BILL');
  });

  testWidgets('a manager cannot change settings', (tester) async {
    final container = await pumpDemo(tester, '/settings');
    container.read(previewAsProvider.notifier).set('m3');
    await tester.pumpAndSettle();
    expect(find.text('Only owners and admins change settings'), findsOneWidget);
  });

  testWidgets('adding an expense needs a title and an amount, then lists it', (tester) async {
    final container = await pumpDemo(tester, '/expenses/new');
    await tapVisible(tester, find.text('Save expense'));
    expect(find.text('Enter what this expense was for.'), findsOneWidget);
    expect(find.text('Enter the amount paid.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'What was it for'), 'Stock photos');
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount (INR)'), '1,500');
    await tapVisible(tester, find.text('Save expense'));
    final saved = container.read(expensesProvider).first;
    expect(saved.title, 'Stock photos');
    expect(saved.amount, 1500);
    expect(saved.byId, 'm1');
  });

  testWidgets('the expense list totals the chosen range and deleting removes it', (tester) async {
    final container = await pumpDemo(tester, '/expenses');
    // This month holds the Figma plan and the domain renewals.
    final now = container.read(nowProvider);
    final month = Period.of(ReportRange.month, now);
    final expected = container
        .read(expensesProvider)
        .where((e) => month.contains(e.date))
        .fold(0.0, (s, e) => s + e.amount);
    expect(expected, greaterThan(0));
    expect(find.textContaining('Spent, '), findsOneWidget);

    container.read(routerProvider).go('/expenses/x1');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Delete expense'));
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')));
    await tester.pumpAndSettle();
    expect(container.read(expensesProvider).any((e) => e.id == 'x1'), isFalse);
  });

  test('expenses total only counts the period', () {
    final now = DateTime(2026, 6, 15);
    final p = Period.of(ReportRange.month, now);
    final expenses = [
      Expense(id: 'a', title: 'In June', amount: 100, date: DateTime(2026, 6, 2)),
      Expense(id: 'b', title: 'In May', amount: 900, date: DateTime(2026, 5, 30)),
    ];
    expect(expensesTotal(expenses, p), 100);
  });
}
