import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/billing.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/features/billing/billing_screen.dart';

import 'helpers.dart';

void main() {
  group('invoice status follows payments and the due date', () {
    final now = DateTime(2026, 12, 23, 10);
    Invoice invoice({InvoiceStatus status = InvoiceStatus.issued, DateTime? due}) => Invoice(
      id: 'i',
      number: 'INV-1',
      customerId: 'c',
      issueDate: DateTime(2026, 12, 1),
      dueDate: due ?? DateTime(2026, 12, 31),
      status: status,
      items: const [LineItem(description: 'x', rate: 1000)],
    );

    test('issued, partially paid and paid', () {
      expect(invoice().effectiveStatus(0, now), InvoiceStatus.issued);
      expect(invoice().effectiveStatus(400, now), InvoiceStatus.partiallyPaid);
      expect(invoice().effectiveStatus(1000, now), InvoiceStatus.paid);
    });

    test('past the due date with a balance is overdue, even part paid', () {
      final late = invoice(due: DateTime(2026, 12, 20));
      expect(late.effectiveStatus(0, now), InvoiceStatus.overdue);
      expect(late.effectiveStatus(400, now), InvoiceStatus.overdue);
      expect(late.effectiveStatus(1000, now), InvoiceStatus.paid);
    });

    test('due today is not overdue yet', () {
      expect(invoice(due: DateTime(2026, 12, 23)).effectiveStatus(0, now), InvoiceStatus.issued);
    });

    test('drafts and cancelled invoices keep their status whatever was paid', () {
      expect(invoice(status: InvoiceStatus.draft).effectiveStatus(0, now), InvoiceStatus.draft);
      expect(
        invoice(status: InvoiceStatus.cancelled).effectiveStatus(0, now),
        InvoiceStatus.cancelled,
      );
    });
  });

  Finder inBilling(String text) =>
      find.descendant(of: find.byType(BillingScreen), matching: find.textContaining(text));

  testWidgets('the invoice list summarises what is owed and what is overdue', (tester) async {
    await pumpDemo(tester, '/billing?view=invoices');
    expect(inBilling('₹81,850'), findsOneWidget);
    expect(inBilling('₹31,050 overdue'), findsOneWidget);
    expect(inBilling('INV-0004'), findsOneWidget);
    await tapVisible(tester, find.text('Overdue 1'));
    expect(inBilling('INV-0004'), findsOneWidget);
    expect(inBilling('INV-0003'), findsNothing);
    await tapVisible(tester, find.text('Partially paid 1'));
    expect(inBilling('INV-0003'), findsOneWidget);
    expect(inBilling('₹50,800 left'), findsOneWidget);
  });

  testWidgets('an accepted quotation turns into an invoice with the same lines', (tester) async {
    final container = await pumpDemo(tester, '/billing/quotations/q2');
    await tapVisible(tester, find.text('Create invoice'));
    expect(find.text('Based on quotation QT-0002.'), findsOneWidget);
    await tapVisible(tester, find.text('Save as draft'));

    final saved = container.read(invoicesProvider).first;
    expect(saved.number, 'INV-0006');
    expect(saved.quotationId, 'q2');
    expect(saved.customerId, 'c1');
    expect(saved.status, InvoiceStatus.draft);
    expect(saved.items.map((i) => i.description), ['Marketing website', 'Class booking module']);
    expect(saved.totals.total, 112100);
    expect(find.text('QT-0002'), findsOneWidget); // links back to its quotation
  });

  testWidgets('a blank invoice needs a customer and at least one proper item', (tester) async {
    await pumpDemo(tester, '/billing/invoices/new');
    await tapVisible(tester, find.text('Save as draft'));
    expect(find.text('Choose who this invoice is for.'), findsOneWidget);
    expect(find.textContaining('Every item needs'), findsOneWidget);
  });

  group('invoice page', () {
    testWidgets('a draft is issued, then cancelled while nothing is paid', (tester) async {
      final container = await pumpDemo(tester, '/billing/invoices/i4');
      InvoiceStatus status() =>
          container.read(invoicesProvider).firstWhere((i) => i.id == 'i4').status;
      await tapVisible(tester, find.text('Issue invoice'));
      expect(find.textContaining('you cannot edit or delete it'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Go back'));
      await tester.pumpAndSettle();
      expect(status(), InvoiceStatus.draft, reason: 'backing out changes nothing');

      await tapVisible(tester, find.text('Issue invoice'));
      await tester.tap(find.widgetWithText(TextButton, 'Issue'));
      await tester.pumpAndSettle();
      expect(
        container.read(invoicesProvider).firstWhere((i) => i.id == 'i4').status,
        InvoiceStatus.issued,
      );
      expect(find.text('Edit'), findsNothing);

      await tapVisible(tester, find.text('Cancel invoice'));
      await tester.tap(find.widgetWithText(TextButton, 'Cancel invoice'));
      await tester.pumpAndSettle();
      expect(
        container.read(invoicesProvider).firstWhere((i) => i.id == 'i4').status,
        InvoiceStatus.cancelled,
      );
      expect(find.text('Record payment'), findsNothing);
    });

    testWidgets('an invoice with a payment cannot be cancelled', (tester) async {
      await pumpDemo(tester, '/billing/invoices/i2');
      expect(find.text('Cancel invoice'), findsNothing);
      expect(find.text('Record payment'), findsOneWidget);
    });

    testWidgets('recording payments takes the balance down to Paid', (tester) async {
      final container = await pumpDemo(tester, '/billing/invoices/i2');
      expect(find.text('₹50,800'), findsOneWidget);

      await tapVisible(tester, find.text('Record payment'));
      expect(find.text('Record payment'), findsWidgets);
      await tester.enterText(find.widgetWithText(TextFormField, 'Amount received (INR)'), '60000');
      await tester.tap(find.text('Save payment'));
      await tester.pumpAndSettle();
      expect(find.textContaining('more than the ₹50,800'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Amount received (INR)'), '30800');
      await tester.tap(find.text('Save payment'));
      await tester.pumpAndSettle();
      var view = container.read(invoiceViewsProvider).firstWhere((v) => v.invoice.id == 'i2');
      expect(view.balance, 20000);
      expect(view.status, InvoiceStatus.partiallyPaid);

      await tapVisible(tester, find.text('Record payment'));
      await tester.tap(find.text('Save payment')); // amount is prefilled with the balance
      await tester.pumpAndSettle();
      view = container.read(invoiceViewsProvider).firstWhere((v) => v.invoice.id == 'i2');
      expect(view.status, InvoiceStatus.paid);
      expect(find.text('Record payment'), findsNothing);
      expect(container.read(customerBalancesProvider).containsKey('c2'), isFalse);
    });

    testWidgets('removing a payment puts the balance back', (tester) async {
      final container = await pumpDemo(tester, '/billing/invoices/i2');
      await tapVisible(tester, find.text('Remove'));
      await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text('Remove')),
      );
      await tester.pumpAndSettle();
      final view = container.read(invoiceViewsProvider).firstWhere((v) => v.invoice.id == 'i2');
      expect(view.paid, 0);
      expect(find.text('Payments'), findsNothing);
    });

    testWidgets('the dashboard link for an overdue invoice opens that invoice', (tester) async {
      final container = await pumpDemo(tester, '/');
      await tester.tap(find.text('INV-0004 is overdue'));
      await tester.pumpAndSettle();
      expect(container.read(routerProvider).state.uri.path, '/billing/invoices/i1');
    });
  });
}
