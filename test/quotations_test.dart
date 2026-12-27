import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/features/billing/billing_screen.dart';
import 'package:freelance_os/features/billing/document_pdf.dart';
import 'package:freelance_os/features/billing/numbering.dart';

import 'helpers.dart';

void main() {
  test('document numbers continue from the highest and never reuse a gap', () {
    expect(nextNumber('QT', []), 'QT-0001');
    expect(nextNumber('QT', ['QT-0001', 'QT-0003']), 'QT-0004');
    expect(nextNumber('QT', ['INV-0009', 'QT-0002']), 'QT-0003');
    expect(nextNumber('A.B', ['A.B-0007']), 'A.B-0008');
  });

  group('totals', () {
    const items = [
      LineItem(description: 'a', quantity: 2, rate: 1000),
      LineItem(description: 'b', rate: 500),
    ];

    test('discount comes off before tax', () {
      final t = Totals(items, 500, 18);
      expect(t.subtotal, 2500);
      expect(t.tax, 360); // 18% of 2000
      expect(t.total, 2360);
    });

    test('a discount larger than the subtotal never makes a negative total', () {
      expect(Totals(items, 9999, 18).total, 0);
    });
  });

  test('a sent quotation past its valid date counts as expired', () {
    final now = DateTime(2026, 12, 23, 9);
    Quotation q(QuotationStatus s, DateTime until) => Quotation(
      id: 'q',
      number: 'QT-1',
      customerId: 'c',
      date: DateTime(2026, 12, 1),
      validUntil: until,
      status: s,
    );
    expect(
      q(QuotationStatus.sent, DateTime(2026, 12, 22)).effectiveStatus(now),
      QuotationStatus.expired,
    );
    expect(
      q(QuotationStatus.sent, DateTime(2026, 12, 23)).effectiveStatus(now),
      QuotationStatus.sent,
    );
    expect(
      q(QuotationStatus.accepted, DateTime(2026, 12, 1)).effectiveStatus(now),
      QuotationStatus.accepted,
    );
  });

  Finder inBilling(String text) =>
      find.descendant(of: find.byType(BillingScreen), matching: find.textContaining(text));

  testWidgets('the list shows total waiting on replies and filters by status', (tester) async {
    await pumpDemo(tester, '/billing');
    // QT-0003 is sent: (55,000 + 8,000) + 18% = 74,340.
    expect(inBilling('waiting on a reply'), findsOneWidget);
    expect(inBilling('₹74,340'), findsWidgets);
    expect(inBilling('QT-0001'), findsOneWidget);
    // QT-0001 was sent long ago and has passed its date, so it is Expired, not Sent.
    await tapVisible(tester, find.text('Expired 1'));
    expect(inBilling('QT-0001'), findsOneWidget);
    expect(inBilling('QT-0003'), findsNothing);
  });

  testWidgets('a new quotation totals live and is saved as a numbered draft', (tester) async {
    final container = await pumpDemo(tester, '/billing/quotations/new?customerId=c4');
    await tapVisible(tester, find.text('Save as draft'));
    expect(find.textContaining('Every item needs a description'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Item 1'), 'Landing page');
    await tester.enterText(find.widgetWithText(TextField, 'Rate'), '20000');
    await tester.pump();
    expect(find.text('₹23,600'), findsOneWidget); // 18% tax from the business default

    await tapVisible(tester, find.text('Save as draft'));
    final saved = container.read(quotationsProvider).first;
    expect(saved.number, 'QT-0004');
    expect(saved.status, QuotationStatus.draft);
    expect(saved.customerId, 'c4');
    expect(saved.totals.total, 23600);
    expect(container.read(routerProvider).state.uri.path, '/billing/quotations/${saved.id}');
  });

  testWidgets('items can be added and removed', (tester) async {
    await pumpDemo(tester, '/billing/quotations/new');
    await tapVisible(tester, find.text('Add item'));
    expect(find.text('Item 2'), findsOneWidget);
    await tapVisible(tester, find.text('Remove item 2'));
    expect(find.text('Item 2'), findsNothing);
  });

  testWidgets('a draft goes Sent, then Accepted, and is locked once sent', (tester) async {
    final container = await pumpDemo(tester, '/billing/quotations/q1');
    // q1 is already sent; make a fresh draft to walk through the whole flow.
    final draft = container.read(quotationsProvider).first.copyWith(status: QuotationStatus.draft);
    container.read(quotationsProvider.notifier).update(draft);
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);

    await tapVisible(tester, find.text('Mark as sent'));
    expect(container.read(quotationsProvider).first.status, QuotationStatus.sent);
    expect(find.text('Edit'), findsNothing);

    await tapVisible(tester, find.text('Mark as accepted'));
    expect(container.read(quotationsProvider).first.status, QuotationStatus.accepted);
    expect(find.text('Mark as accepted'), findsNothing);
  });

  testWidgets('only drafts can be deleted', (tester) async {
    final container = await pumpDemo(tester, '/billing/quotations/q1');
    expect(find.text('Delete draft'), findsNothing);
    final draft = container.read(quotationsProvider).first.copyWith(status: QuotationStatus.draft);
    container.read(quotationsProvider.notifier).update(draft);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Delete draft'));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(container.read(quotationsProvider).any((q) => q.id == 'q1'), isFalse);
  });

  testWidgets('Download PDF hands a real PDF to the share sheet', (tester) async {
    Uint8List? bytes;
    String? name;
    await pumpDemo(
      tester,
      '/billing/quotations/q1',
      overrides: [
        pdfSharerProvider.overrideWithValue((b, n, {subject, body, emails}) async {
          bytes = b;
          name = n;
          return true;
        }),
      ],
    );
    await tester.ensureVisible(find.text('Download PDF'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Download PDF'));
      for (var i = 0; i < 50 && bytes == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();
    expect(name, 'QT-0003.pdf');
    expect(String.fromCharCodes(bytes!.take(5)), '%PDF-');
    expect(bytes!.length, greaterThan(5000));
  });
}
