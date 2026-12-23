import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/features/import_data/csv.dart';
import 'package:freelance_os/features/import_data/import_logic.dart';
import 'package:freelance_os/features/import_data/import_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

ImportPlan plan(
  String csv,
  ImportTarget target, {
  List<Lead> leads = const [],
  List<Customer> customers = const [],
}) {
  final table = parseCsv(csv);
  return planImport(
    rows: table.sublist(1),
    mapping: guessMapping(table.first, target),
    target: target,
    existingLeads: leads,
    existingCustomers: customers,
    now: DateTime(2026, 12, 23),
  );
}

void main() {
  group('csv reader', () {
    test('reads plain rows and skips blank lines', () {
      expect(parseCsv('a,b\n1,2\n\n3,4\n'), [
        ['a', 'b'],
        ['1', '2'],
        ['3', '4'],
      ]);
    });

    test('quoted cells can hold commas, quotes and line breaks', () {
      expect(parseCsv('name,note\n"Rao, Ganesh","He said ""hi""\nthen left"\n'), [
        ['name', 'note'],
        ['Rao, Ganesh', 'He said "hi"\nthen left'],
      ]);
    });

    test('handles Windows line endings, a BOM, semicolons and tabs', () {
      expect(parseCsv('\uFEFFa;b\r\n1;2\r\n'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
      expect(parseCsv('a\tb\n1\t2'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });

    test('a last row with no line break is kept', () {
      expect(parseCsv('a,b\n1,2'), hasLength(2));
    });
  });

  group('column guessing', () {
    test('recognises common headings in any style', () {
      final m = guessMapping([
        'Customer Name',
        'Mobile No.',
        'E-mail',
        'GSTIN',
        'Company Name',
        'Misc',
      ], ImportTarget.customers);
      expect(m, [
        ImportField.name,
        ImportField.phone,
        ImportField.email,
        ImportField.taxId,
        ImportField.company,
        null,
      ]);
    });

    test('lead-only fields are not offered for customers', () {
      expect(guessMapping(['Name', 'Budget'], ImportTarget.customers), [ImportField.name, null]);
      expect(guessMapping(['Name', 'Budget'], ImportTarget.leads), [
        ImportField.name,
        ImportField.value,
      ]);
    });
  });

  group('import plan', () {
    const header = 'Name,Company,Phone,Email,GSTIN\n';

    test('good rows become customers, with the state read from the GSTIN', () {
      final p = plan(
        '${header}Asha Nair,Nair Foods,98840 11111,asha@nairfoods.in,33abcde1234f1z5\n',
        ImportTarget.customers,
      );
      expect(p.skipped, isEmpty);
      final c = p.customers.single;
      expect(c.name, 'Asha Nair');
      expect(c.company, 'Nair Foods');
      expect(c.taxId, '33ABCDE1234F1Z5');
      expect(c.stateCode, '33');
    });

    test('rows that cannot be imported say why', () {
      final p = plan(
        '$header'
        ',,98840 22222,,\n'
        'Bad Email,,98840 33333,not-an-email,\n'
        'Same Phone,,98840 11111,,\n'
        'Good One,,98840 44444,,\n'
        'Same Phone Again,,+91 98840 11111,,\n',
        ImportTarget.customers,
        customers: [Customer(id: 'c', name: 'Old', phone: '9884011111', createdAt: DateTime(2026))],
      );
      expect(p.customers.map((c) => c.name), ['Good One']);
      final why = {for (final s in p.skipped) s.rowNumber: s.reason};
      expect(why[2], 'No name');
      expect(why[3], contains('does not look right'));
      expect(why[4], contains('Already saved'));
      expect(why[6], contains('Already saved'));
    });

    test('a repeated phone or email inside the file is imported once', () {
      final p = plan(
        '${header}A,,98840 55555,,\nB,,98840 55555,,\nC,,,c@x.in,\nD,,,C@X.IN,\n',
        ImportTarget.customers,
      );
      expect(p.customers.map((c) => c.name), ['A', 'C']);
      expect(p.skipped.every((s) => s.reason == 'Repeated in this file'), isTrue);
    });

    test('a company with no contact name still imports, under the company name', () {
      final p = plan('$header,Acme Traders,98840 66666,,\n', ImportTarget.customers);
      expect(p.customers.single.name, 'Acme Traders');
      expect(p.customers.single.company, '');
    });

    test('leads take source and value, and clash with customers as well as leads', () {
      final p = plan(
        'Name,Phone,Source,Budget\n'
        'Ravi,98840 77777,Instagram,"₹ 1,50,000"\n'
        'Meena,98840 88888,somewhere,\n'
        'Existing,98840 99999,,\n',
        ImportTarget.leads,
        customers: [
          Customer(id: 'c', name: 'Old', phone: '98840 99999', createdAt: DateTime(2026)),
        ],
      );
      expect(p.leads.map((l) => l.name), ['Ravi', 'Meena']);
      expect(p.leads.first.source, LeadSource.instagram);
      expect(p.leads.first.value, 150000);
      expect(p.leads.last.source, LeadSource.other);
      expect(p.skipped.single.rowNumber, 4);
    });

    test('rows past the limit are left out with a reason', () {
      final rows = [
        for (var i = 0; i < maxImportRows + 3; i++) 'P$i,98${i.toString().padLeft(8, '0')}',
      ];
      final p = plan('Name,Phone\n${rows.join('\n')}\n', ImportTarget.customers);
      expect(p.customers, hasLength(maxImportRows));
      expect(p.skipped, hasLength(3));
      expect(p.skipped.first.reason, contains('limit'));
    });
  });

  group('import screen', () {
    testWidgets('choose a file, check the match, import, and the customers appear', (tester) async {
      final container = await pumpDemo(
        tester,
        '/import',
        overrides: [
          csvPickerProvider.overrideWithValue(
            () async => const PickedFile(
              'contacts.csv',
              'Full Name,Mobile,Email\nPooja Iyer,98840 12121,pooja@iyer.in\nVikram Shah,98840 34343,\nBroken,,nope\n',
            ),
          ),
        ],
      );
      final before = container.read(customersProvider).length;
      expect(find.text('Choose a CSV file'), findsOneWidget);
      await tester.tap(find.text('Choose a CSV file'));
      await tester.pumpAndSettle();

      expect(find.textContaining('contacts.csv has 3 rows'), findsOneWidget);
      expect(find.textContaining('2 customers will be added'), findsOneWidget);
      expect(find.textContaining('Row 4: Email "nope" does not look right'), findsOneWidget);

      await tapVisible(tester, find.text('Import 2 customers'));
      expect(container.read(customersProvider), hasLength(before + 2));
      expect(container.read(customersProvider).any((c) => c.name == 'Pooja Iyer'), isTrue);
      expect(find.text('Import finished'), findsOneWidget);
      expect(find.textContaining('2 customers added. 1 rows were left out'), findsOneWidget);
    });

    testWidgets('an empty file explains what to do', (tester) async {
      await pumpDemo(
        tester,
        '/import',
        overrides: [
          csvPickerProvider.overrideWithValue(() async => const PickedFile('empty.csv', 'Name\n')),
        ],
      );
      await tester.tap(find.text('Choose a CSV file'));
      await tester.pumpAndSettle();
      expect(find.textContaining('no rows to import'), findsOneWidget);
    });

    testWidgets('without a name column the import waits', (tester) async {
      await pumpDemo(
        tester,
        '/import',
        overrides: [
          csvPickerProvider.overrideWithValue(
            () async => const PickedFile('x.csv', 'Code,Amount\n1,2\n'),
          ),
        ],
      );
      await tester.tap(find.text('Choose a CSV file'));
      await tester.pumpAndSettle();
      expect(find.text('Choose which column holds the name to continue.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });
  });
}
