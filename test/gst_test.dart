import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:freelance_os/data/backend/codecs.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/tax.dart';
import 'package:freelance_os/features/billing/document_pdf.dart';

import 'helpers.dart';

void main() {
  group('totals with a rate per line', () {
    test('one rate everywhere is the same as before', () {
      final t = Totals(const [LineItem(description: 'A', quantity: 3, rate: 1000)], 500, 12);
      expect(t.tax, 300);
      expect(t.total, 2800);
      expect(t.uniformRate, 12);
    });

    test('lines use their own rate, falling back to the document rate', () {
      final t = Totals(
        const [
          LineItem(description: 'Design', rate: 10000, taxRate: 18),
          LineItem(description: 'Books', quantity: 2, rate: 500, taxRate: 0),
          LineItem(description: 'Hosting', rate: 2000),
        ],
        0,
        18,
      );
      expect(t.subtotal, 13000);
      expect(t.tax, 2160);
      expect(t.total, 15160);
      expect(t.uniformRate, isNull);
    });

    test('the discount is shared across lines before tax', () {
      final t = Totals(
        const [
          LineItem(description: 'A', rate: 8000, taxRate: 18),
          LineItem(description: 'B', rate: 2000, taxRate: 5),
        ],
        1000,
        18,
      );
      expect(t.tax, 1386);
      expect(t.total, 10386);
    });

    test('a discount bigger than the subtotal gives no tax and no negative total', () {
      final t = Totals(const [LineItem(description: 'A', rate: 100)], 500, 18);
      expect(t.tax, 0);
      expect(t.total, 0);
    });
  });

  group('CGST, SGST and IGST', () {
    final t = Totals(const [LineItem(description: 'A', rate: 1001)], 0, 18); // tax 180.18

    test('same state splits in two, with the odd paisa on SGST', () {
      expect(t.cgst(TaxMode.intra), 90.09);
      expect(t.sgst(TaxMode.intra), closeTo(90.09, 0.001));
      expect(t.cgst(TaxMode.intra) + t.sgst(TaxMode.intra), closeTo(t.tax, 0.0001));
      expect(t.igst(TaxMode.intra), 0);
    });

    test('another state is all IGST', () {
      expect(t.igst(TaxMode.inter), t.tax);
      expect(t.cgst(TaxMode.inter), 0);
    });

    test('an odd total never loses a paisa', () {
      final odd = Totals(const [LineItem(description: 'A', rate: 5)], 0, 5); // tax 0.25
      expect(odd.cgst(TaxMode.intra) + odd.sgst(TaxMode.intra), closeTo(0.25, 0.0001));
    });

    test('the mode depends on tax name and both states', () {
      TaxMode mode(String label, String mine, String theirs) =>
          taxModeFor(taxLabel: label, businessState: mine, placeOfSupply: theirs);
      expect(mode('GST', '33', '33'), TaxMode.intra);
      expect(mode('GST', '33', '27'), TaxMode.inter);
      expect(mode('GST', '33', '96'), TaxMode.inter);
      expect(mode('GST', '', '27'), TaxMode.single);
      expect(mode('GST', '33', ''), TaxMode.single);
      expect(mode('VAT', '33', '27'), TaxMode.single);
    });
  });

  test('the place of supply hint says what this bill will show', () {
    String hint(String mine, String theirs) =>
        placeOfSupplyHint(businessState: mine, placeOfSupply: theirs);
    expect(hint('33', '33'), contains('CGST and SGST'));
    expect(hint('33', '27'), contains('IGST'));
    expect(hint('33', ''), contains('Where the customer is'));
    expect(hint('', '27'), contains('Business settings'));
  });

  group('states and codes', () {
    test('a GSTIN tells us the state', () {
      expect(stateFromGstin('33ABCDE1234F1Z5'), '33');
      expect(stateFromGstin('27abcde1234f1z5'), '27');
      expect(stateFromGstin('33ABC'), '');
      expect(stateFromGstin('99ABCDE1234F1Z5'), '');
    });

    test('HSN and SAC codes have 4 to 8 digits', () {
      expect(validateHsn(''), isNull);
      expect(validateHsn('998314'), isNull);
      expect(validateHsn('12'), isNotNull);
      expect(validateHsn('ABCD'), isNotNull);
      expect(validateHsn('123456789'), isNotNull);
    });

    test('every state name has a label', () {
      expect(stateLabel('33'), 'Tamil Nadu (33)');
      expect(knownState('00'), '');
    });
  });

  test('line rates, HSN codes and states survive the trip to and from the server', () {
    const item = LineItem(description: 'Design', rate: 100, hsn: '998314', taxRate: 12);
    final row = invoicePatch(
      Invoice(
        id: 'i',
        number: 'INV-1',
        customerId: 'c',
        issueDate: DateTime(2026, 1, 1),
        dueDate: DateTime(2026, 1, 15),
        items: const [
          item,
          LineItem(description: 'Plain', rate: 5),
        ],
        placeOfSupply: '27',
      ),
    );
    expect(row['place_of_supply'], '27');
    final items = (row['items'] as List).cast<Map<String, dynamic>>();
    expect(items.first['hsn'], '998314');
    expect(items.first['tax_rate'], 12);
    expect(items.last['tax_rate'], isNull);

    final back = invoiceCodec.fromRow({
      'id': 'i',
      'number': 'INV-1',
      'customer_id': 'c',
      'issue_date': '2026-01-01',
      'due_date': '2026-01-15',
      'items': items,
      'place_of_supply': '27',
    });
    expect(back.items.first.hsn, '998314');
    expect(back.items.first.taxRate, 12);
    expect(back.items.last.taxRate, isNull);
    expect(back.placeOfSupply, '27');
  });

  group('printed', () {
    DocumentData doc(String place) => DocumentData(
      title: 'Invoice',
      number: 'INV-0001',
      business: const Business(
        name: 'Neo',
        type: 'Studio',
        stateCode: '33',
        taxId: '33ABCDE1234F1Z5',
      ),
      customer: Customer(id: 'c', name: 'Ravi', createdAt: DateTime(2026, 1, 1), stateCode: '27'),
      dates: const [],
      items: const [LineItem(description: 'Design', rate: 1000, hsn: '998314')],
      totals: Totals(const [LineItem(description: 'Design', rate: 1000, hsn: '998314')], 0, 18),
      placeOfSupply: place,
    );

    test('the PDF builds for each way of showing the tax', () async {
      for (final place in ['33', '27', '']) {
        final bytes = await buildDocumentPdf(doc(place));
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }
    });

    test('the document knows how its tax splits', () {
      expect(doc('33').taxMode, TaxMode.intra);
      expect(doc('27').taxMode, TaxMode.inter);
      expect(doc('').taxMode, TaxMode.single);
    });
  });

  group('on screen', () {
    Future<void> pickCustomer(WidgetTester tester, String name) async {
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    testWidgets('a customer in the same state gets CGST and SGST, another state gets IGST', (
      tester,
    ) async {
      await pumpDemo(tester, '/billing/invoices/new');
      await pickCustomer(tester, 'Kreative Kids'); // Tamil Nadu, like the business
      await tester.enterText(find.widgetWithText(TextField, 'Item 1'), 'Website');
      await tester.enterText(find.widgetWithText(TextField, 'Rate'), '10000');
      await tester.pumpAndSettle();
      expect(find.textContaining('Tamil Nadu'), findsWidgets);
      expect(find.text('CGST (9%)'), findsOneWidget);
      expect(find.text('SGST (9%)'), findsOneWidget);
      expect(find.text('IGST (18%)'), findsNothing);
    });

    testWidgets('a customer in another state gets IGST', (tester) async {
      await pumpDemo(tester, '/billing/invoices/new');
      await pickCustomer(tester, 'Joshi Studio'); // Maharashtra
      await tester.enterText(find.widgetWithText(TextField, 'Item 1'), 'Website');
      await tester.enterText(find.widgetWithText(TextField, 'Rate'), '10000');
      await tester.pumpAndSettle();
      expect(find.text('IGST (18%)'), findsOneWidget);
      expect(find.text('CGST (9%)'), findsNothing);
    });

    testWidgets('a line can carry its own HSN code and tax rate into the saved invoice', (
      tester,
    ) async {
      final container = await pumpDemo(tester, '/billing/invoices/new');
      await pickCustomer(tester, 'Kreative Kids');
      await tester.enterText(find.widgetWithText(TextField, 'Item 1'), 'Book');
      await tester.enterText(find.widgetWithText(TextField, 'Rate'), '1000');
      await tester.enterText(find.widgetWithText(TextField, 'HSN/SAC'), '4901');
      await tester.enterText(find.widgetWithText(TextField, 'GST %'), '0');
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Save as draft'));
      final saved = container.read(invoicesProvider).first;
      expect(saved.items.single.hsn, '4901');
      expect(saved.items.single.taxRate, 0);
      expect(saved.placeOfSupply, '33');
      expect(saved.totals.tax, 0);
    });
  });
}
