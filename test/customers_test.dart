import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/billing.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/features/customers/customers_screen.dart';
import 'package:freelance_os/ui/contact.dart';

import 'helpers.dart';

void main() {
  testWidgets('what each customer owes comes from unpaid invoices only', (tester) async {
    final container = await pumpDemo(tester, '/customers');
    final owed = container.read(customerBalancesProvider);
    // Kreative Kids: 47,500 + 18% = 56,050, less 25,000 paid. Pillai: 60,000 + 18% = 70,800, less 20,000.
    expect(owed['c1'], 31050);
    expect(owed['c2'], 50800);
    // Joshi Studio paid 40,000 of 40,000, Rao Foods only has a draft.
    expect(owed.containsKey('c3'), isFalse);
    expect(owed.containsKey('c4'), isFalse);
  });

  testWidgets('the list is alphabetical, searchable, and shows balances', (tester) async {
    await pumpDemo(tester, '/customers');
    Finder inList(String text) =>
        find.descendant(of: find.byType(CustomersScreen), matching: find.textContaining(text));
    expect(inList('Kreative Kids'), findsOneWidget);
    expect(inList('₹31,050'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'joshi');
    await tester.pumpAndSettle();
    expect(inList('Joshi Studio'), findsOneWidget);
    expect(inList('Kreative Kids'), findsNothing);
  });

  testWidgets('a new customer needs only a name and opens its page', (tester) async {
    final container = await pumpDemo(tester, '/customers/new');
    await tapVisible(tester, find.text('Save customer'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the contact name.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Contact name'), 'Nisha Rao');
    await tapVisible(tester, find.text('Save customer'));
    await tester.pumpAndSettle();
    expect(container.read(customersProvider).first.name, 'Nisha Rao');
    expect(find.text('Nisha Rao'), findsWidgets);
    expect(find.text('Nothing logged yet.'), findsOneWidget);
  });

  testWidgets('saving a customer who is already a lead warns first', (tester) async {
    final container = await pumpDemo(tester, '/customers/new');
    final before = container.read(customersProvider).length;
    await tester.enterText(find.widgetWithText(TextFormField, 'Contact name'), 'Rahul Menon');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '98765 43210');
    await tapVisible(tester, find.text('Save customer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lead: Rahul Menon'), findsOneWidget);
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(container.read(customersProvider), hasLength(before));
    expect(find.text('New customer'), findsOneWidget);
  });

  testWidgets('the customer page gathers their work and money together', (tester) async {
    await pumpDemo(tester, '/customers/c1');
    expect(find.text('Kreative Kids'), findsWidgets);
    expect(find.text('₹31,050'), findsOneWidget);
    expect(find.text('Kreative Kids website'), findsOneWidget);
    expect(find.text('QT-0002'), findsOneWidget);
    expect(find.text('INV-0004'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Shared the homepage design for approval'), findsOneWidget);
  });

  testWidgets('logging a note and archiving a customer', (tester) async {
    final container = await pumpDemo(tester, '/customers/c4');
    await tester.enterText(
      find.widgetWithText(TextField, 'Log a call, message or meeting'),
      'Asked for a revised quote',
    );
    await tapVisible(tester, find.text('Add'));
    expect(
      container.read(customersProvider).firstWhere((c) => c.id == 'c4').history.single.text,
      'Asked for a revised quote',
    );

    await tapVisible(tester, find.text('Archive customer'));
    expect(container.read(customersProvider).firstWhere((c) => c.id == 'c4').archived, isTrue);
    expect(
      find.descendant(of: find.byType(CustomersScreen), matching: find.textContaining('Rao Foods')),
      findsNothing,
    );
    await tester.tap(find.text('Archived 1'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(CustomersScreen), matching: find.textContaining('Rao Foods')),
      findsOneWidget,
    );
  });

  testWidgets('a converted lead links through to its customer', (tester) async {
    final container = await pumpDemo(tester, '/leads/l1');
    await tapVisible(tester, find.text('Convert to customer'));
    await tester.tap(find.widgetWithText(TextButton, 'Convert'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('View customer'));
    final customer = container.read(customersProvider).first;
    expect(container.read(routerProvider).state.uri.path, '/customers/${customer.id}');
    expect(find.text('Menon Textiles'), findsWidgets);
    expect(find.text('Lead'), findsOneWidget);
  });

  testWidgets('Call from the customer page uses the customer number', (tester) async {
    final opened = <Uri>[];
    await pumpDemo(
      tester,
      '/customers/c1',
      overrides: [
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    await tapVisible(tester, find.text('Call'));
    expect(opened.single.toString(), 'tel:+919884022110');
  });
}
