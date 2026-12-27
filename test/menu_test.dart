import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/features/shell/app_menu.dart';

import 'helpers.dart';

void main() {
  testWidgets('the menu button drops down a menu with the options for this role', (tester) async {
    await pumpDemo(tester, '/');
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    for (final label in ['Reports', 'Expenses', 'Team', 'Business settings', 'Subscription']) {
      expect(find.descendant(of: find.byType(AppMenu), matching: find.text(label)), findsOneWidget);
    }
    expect(
      find.descendant(of: find.byType(AppMenu), matching: find.text('Terms of service')),
      findsOneWidget,
    );

    await tester.tap(find.descendant(of: find.byType(AppMenu), matching: find.text('Team')));
    await tester.pumpAndSettle();
    expect(find.text('What each role can do'), findsOneWidget);
  });

  testWidgets('staff do not get money, team or settings in the menu', (tester) async {
    final container = await pumpDemo(tester, '/');
    container.read(previewAsProvider.notifier).set('m4');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    final drawer = find.byType(AppMenu);
    expect(find.descendant(of: drawer, matching: find.text('My profile')), findsOneWidget);
    for (final label in ['Reports', 'Expenses', 'Team', 'Business settings', 'Subscription']) {
      expect(find.descendant(of: drawer, matching: find.text(label)), findsNothing);
    }
  });

  testWidgets('the profile saves a new name and the legal pages open', (tester) async {
    final container = await pumpDemo(tester, '/profile');
    await tester.enterText(find.widgetWithText(TextFormField, 'Full name'), 'Dinesh K');
    await tapVisible(tester, find.text('Save changes'));
    expect(container.read(currentMemberProvider).name, 'Dinesh K');

    container.read(routerProvider).go('/terms');
    await tester.pumpAndSettle();
    expect(find.text('Terms of service'), findsOneWidget);
    expect(find.textContaining('Last updated'), findsOneWidget);
    container.read(routerProvider).go('/privacy');
    await tester.pumpAndSettle();
    expect(find.text('Privacy policy'), findsOneWidget);
  });
}
