import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/domain/permissions.dart';

import 'helpers.dart';

void main() {
  test('nobody can hand out a role above their own', () {
    expect(Role.owner.canAssign, [Role.admin, Role.manager, Role.staff]);
    expect(Role.admin.canAssign, [Role.manager, Role.staff]);
    expect(Role.manager.canAssign, isEmpty);
    expect(Role.admin.canManage(Role.admin), isFalse);
    expect(Role.admin.canManage(Role.owner), isFalse);
    expect(Role.owner.canManage(Role.owner), isFalse);
  });

  testWidgets('the owner adds a person and rejects a duplicate email', (tester) async {
    final container = await pumpDemo(tester, '/team/new');
    await tester.enterText(find.widgetWithText(TextFormField, 'Full name'), 'Meena Iyer');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'priya@orbitstudio.in');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Add person'));
    expect(find.text('Someone with this email is already on the team.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'meena@orbitstudio.in');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Add person'));
    final added = container.read(membersProvider).firstWhere((m) => m.name == 'Meena Iyer');
    expect(added.role, Role.staff);
    expect(added.active, isTrue);
  });

  testWidgets('the owner can be neither edited into another role nor deactivated', (tester) async {
    await pumpDemo(tester, '/team/m1');
    expect(find.text('You cannot change your own role.'), findsOneWidget);
    expect(find.text('Deactivate'), findsNothing);
  });

  testWidgets('deactivating a person asks first and keeps their record', (tester) async {
    final container = await pumpDemo(tester, '/team/m4');
    await tapVisible(tester, find.text('Deactivate'));
    expect(find.text('Deactivate Kiran?'), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Deactivate')),
    );
    await tester.pumpAndSettle();
    final kiran = container.read(membersProvider).firstWhere((m) => m.id == 'm4');
    expect(kiran.active, isFalse);
  });

  testWidgets('an admin cannot open another admin or the owner', (tester) async {
    final container = await pumpDemo(tester, '/team');
    container.read(previewAsProvider.notifier).set('m2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dinesh Kumar'));
    await tester.pumpAndSettle();
    expect(find.text('You cannot change this person'), findsOneWidget);
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arun Prakash'));
    await tester.pumpAndSettle();
    expect(find.text('You cannot change this person'), findsNothing);
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('staff see only their own work and no money', (tester) async {
    final container = await pumpDemo(tester, '/leads');
    final all = container.read(leadsProvider).length;
    container.read(previewAsProvider.notifier).set('m4');
    await tester.pumpAndSettle();
    final mine = container.read(visibleLeadsProvider);
    expect(mine.length, lessThan(all));
    expect(mine.every((l) => l.ownerId == 'm4'), isTrue);

    container.read(routerProvider).go('/billing');
    await tester.pumpAndSettle();
    expect(find.text('Billing is for managers, admins and the owner'), findsOneWidget);

    container.read(routerProvider).go('/reports');
    await tester.pumpAndSettle();
    expect(find.text('Reports are for managers, admins and the owner'), findsOneWidget);

    container.read(routerProvider).go('/team');
    await tester.pumpAndSettle();
    expect(find.text('Only owners and admins manage the team'), findsOneWidget);
  });
}
