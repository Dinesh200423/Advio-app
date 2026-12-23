import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/features/leads/duplicates.dart';
import 'package:freelance_os/features/leads/leads_screen.dart';
import 'package:freelance_os/ui/contact.dart';

import 'helpers.dart';

void main() {
  group('duplicate detection', () {
    final lead = Lead(
      id: 'a',
      name: 'A',
      source: LeadSource.other,
      createdAt: DateTime(2026),
      phone: '+91 98765 43210',
      email: 'Rahul@Menon.in',
    );
    final customer = Customer(id: 'c', name: 'C', createdAt: DateTime(2026), phone: '09123456789');

    test('matches a phone number written another way', () {
      final found = findDuplicates(
        phone: '9876543210',
        email: '',
        leads: [lead],
        customers: [customer],
      );
      expect(found.single.reason, 'same phone number');
    });

    test('matches email ignoring case, and customers too', () {
      expect(
        findDuplicates(
          phone: '',
          email: 'rahul@menon.IN',
          leads: [lead],
          customers: [],
        ).single.reason,
        'same email',
      );
      expect(
        findDuplicates(phone: '9123456789', email: '', leads: [], customers: [customer]),
        hasLength(1),
      );
    });

    test('ignores the lead being edited and short numbers', () {
      expect(
        findDuplicates(
          phone: '9876543210',
          email: '',
          leads: [lead],
          customers: [],
          ignoreLeadId: 'a',
        ),
        isEmpty,
      );
      expect(
        findDuplicates(
          phone: '123',
          email: '',
          leads: [
            Lead(
              id: 'b',
              name: 'B',
              source: LeadSource.other,
              createdAt: DateTime(2026),
              phone: '123',
            ),
          ],
          customers: [],
        ),
        isEmpty,
      );
    });
  });

  test('WhatsApp links get an Indian country code when none is given', () {
    expect(whatsappLink('98765 43210').toString(), 'https://wa.me/919876543210');
    expect(whatsappLink('+44 7700 900123').toString(), 'https://wa.me/447700900123');
    expect(whatsappLink(''), isNull);
  });

  testWidgets('the list filters by stage and by search', (tester) async {
    await pumpDemo(tester, '/leads');
    Finder inList(String text) =>
        find.descendant(of: find.byType(LeadsScreen), matching: find.textContaining(text));
    expect(inList('Menon Textiles'), findsOneWidget);
    await tapVisible(tester, find.text('Proposal 1'));
    expect(inList('Shah Logistics'), findsOneWidget);
    expect(inList('Menon Textiles'), findsNothing);

    await tapVisible(tester, find.text('All 8'));
    await tester.enterText(find.byType(TextField), 'bakery');
    await tester.pumpAndSettle();
    expect(inList('Bloom Bakery'), findsOneWidget);
    expect(inList('Shah Logistics'), findsNothing);
  });

  testWidgets('a new lead needs a way to reach them, then opens its page', (tester) async {
    final container = await pumpDemo(tester, '/leads/new');
    await tester.enterText(find.widgetWithText(TextFormField, 'Contact name'), 'Nisha Rao');
    await tapVisible(tester, find.text('Save lead'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add a phone number or an email'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '90000 11111');
    await tapVisible(tester, find.text('Save lead'));
    await tester.pumpAndSettle();
    expect(container.read(leadsProvider).first.name, 'Nisha Rao');
    expect(find.text('Nisha Rao'), findsWidgets);
    expect(find.text('Convert to customer'), findsOneWidget);
  });

  testWidgets('saving a lead with an existing phone number asks first', (tester) async {
    final container = await pumpDemo(tester, '/leads/new');
    final before = container.read(leadsProvider).length;
    await tester.enterText(find.widgetWithText(TextFormField, 'Contact name'), 'Someone Else');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '9876543210');
    await tapVisible(tester, find.text('Save lead'));
    await tester.pumpAndSettle();
    expect(find.text('This may already exist'), findsOneWidget);
    expect(
      find.textContaining('Lead: Rahul Menon, Menon Textiles (same phone number)'),
      findsOneWidget,
    );

    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(container.read(leadsProvider), hasLength(before));
    expect(
      find.text('New lead'),
      findsOneWidget,
      reason: 'closing the warning should leave the form open',
    );

    await tapVisible(tester, find.text('Save lead'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save anyway'));
    await tester.pumpAndSettle();
    expect(container.read(leadsProvider), hasLength(before + 1));
  });

  group('lead page', () {
    testWidgets('moving the stage and logging a note both land in the history', (tester) async {
      final container = await pumpDemo(tester, '/leads/l1');
      await tapVisible(tester, find.text('Contacted'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Log a call, message or meeting'),
        'Sent the price list',
      );
      await tapVisible(tester, find.text('Add'));

      final lead = container.read(leadsProvider).firstWhere((l) => l.id == 'l1');
      expect(lead.stage, LeadStage.contacted);
      expect(lead.history.map((h) => h.text), ['Sent the price list', 'Moved to Contacted']);
    });

    testWidgets('Call and WhatsApp open the right links', (tester) async {
      final opened = <Uri>[];
      await pumpDemo(
        tester,
        '/leads/l1',
        overrides: [
          linkOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
      );
      await tapVisible(tester, find.text('Call'));
      await tapVisible(tester, find.text('WhatsApp'));
      expect(opened.map((u) => u.toString()), ['tel:+919876543210', 'https://wa.me/919876543210']);
    });

    testWidgets('converting makes a customer and marks the lead won', (tester) async {
      final container = await pumpDemo(tester, '/leads/l1');
      final customers = container.read(customersProvider).length;
      await tapVisible(tester, find.text('Convert to customer'));
      await tester.tap(find.widgetWithText(TextButton, 'Convert'));
      await tester.pumpAndSettle();

      final lead = container.read(leadsProvider).firstWhere((l) => l.id == 'l1');
      expect(lead.stage, LeadStage.won);
      expect(lead.customerId, isNotNull);
      expect(container.read(customersProvider), hasLength(customers + 1));
      expect(container.read(customersProvider).first.company, 'Menon Textiles');
      expect(find.text('This lead is now a customer.'), findsOneWidget);
    });

    testWidgets('archiving hides the lead from the list and it can be restored', (tester) async {
      final container = await pumpDemo(tester, '/leads/l6');
      await tapVisible(tester, find.text('Archive lead'));
      expect(container.read(leadsProvider).firstWhere((l) => l.id == 'l6').archived, isTrue);
      container.read(routerProvider).go('/leads');
      await tester.pumpAndSettle();
      expect(find.textContaining('Sri Sai Clinic'), findsNothing);
      await tapVisible(tester, find.text('Archived 1'));
      expect(find.textContaining('Sri Sai Clinic'), findsOneWidget);
    });
  });
}
