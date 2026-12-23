import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:freelance_os/data/backend/codecs.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';

import 'package:freelance_os/app/router.dart';

import 'helpers.dart';

void main() {
  test('an item becomes a bill line with its price, code and tax rate', () {
    const item = CatalogItem(
      id: 'k',
      name: 'Care plan',
      description: 'Monthly updates',
      rate: 2500,
      hsn: '998313',
      taxRate: 18,
    );
    final line = item.toLine();
    expect(line.description, 'Care plan - Monthly updates');
    expect(line.rate, 2500);
    expect(line.hsn, '998313');
    expect(line.taxRate, 18);
    expect(const CatalogItem(id: 'k', name: 'Hosting', rate: 1).toLine().description, 'Hosting');
  });

  test('items survive the trip to the server and back', () {
    const item = CatalogItem(id: 'k', name: 'Logo', rate: 15000, unit: 'job', hsn: '998391');
    final back = catalogCodec.fromRow({...catalogCodec.insert(item, 'biz')});
    expect(back.name, 'Logo');
    expect(back.rate, 15000);
    expect(back.unit, 'job');
    expect(back.taxRate, isNull);
  });

  testWidgets('adding, editing and archiving an item', (tester) async {
    final container = await pumpDemo(tester, '/catalog');
    expect(find.text('Business website'), findsOneWidget);

    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Save item'));
    expect(find.text('Enter a name for this item.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Item name'), 'SEO audit');
    await tester.enterText(find.widgetWithText(TextFormField, 'Price (INR)'), '8,000');
    await tester.enterText(find.widgetWithText(TextFormField, 'HSN/SAC (optional)'), '998314');
    await tapVisible(tester, find.text('Save item'));
    final saved = container.read(catalogProvider).firstWhere((i) => i.name == 'SEO audit');
    expect(saved.rate, 8000);
    expect(saved.hsn, '998314');

    await tester.tap(find.text('SEO audit'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byType(SwitchListTile));
    await tapVisible(tester, find.text('Save changes'));
    expect(container.read(catalogProvider).firstWhere((i) => i.id == saved.id).archived, isTrue);
    expect(find.text('Archived'), findsOneWidget);
  });

  testWidgets('picking an item fills the line and prices the bill', (tester) async {
    final container = await pumpDemo(tester, '/billing/invoices/new');
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kreative Kids').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Pick item 1 from catalogue'));
    await tester.tap(find.text('Website care plan'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Website care plan'), findsOneWidget);
    expect(find.widgetWithText(TextField, '2500'), findsOneWidget);
    expect(find.widgetWithText(TextField, '998313'), findsOneWidget);

    await tapVisible(tester, find.text('Save as draft'));
    final saved = container.read(invoicesProvider).first;
    expect(saved.items.single.description, 'Website care plan');
    expect(saved.items.single.hsn, '998313');
    expect(saved.totals.subtotal, 2500);
  });

  testWidgets('staff cannot open the catalogue', (tester) async {
    final container = await pumpDemo(tester, '/');
    container.read(previewAsProvider.notifier).set('m4');
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/catalog');
    await tester.pumpAndSettle();
    expect(find.text('The catalogue is for managers, admins and the owner'), findsOneWidget);
  });
}
