import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/features/shell/app_menu.dart';
import 'package:freelance_os/features/shell/dock.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  test('magnification is full under the finger and fades with distance', () {
    expect(dockMagnification(0), 1);
    expect(dockMagnification(1), lessThan(dockMagnification(0.5)));
    expect(dockMagnification(1), greaterThan(0));
    expect(dockMagnification(3), 0);
  });

  Finder icon(IconData data) => find.descendant(of: find.byType(Dock), matching: find.byIcon(data));

  testWidgets('icons swell under a finger, and letting go on one opens it', (tester) async {
    final container = await pumpDemo(tester, '/');
    final work = icon(Icons.folder_open_outlined);
    final leads = icon(Icons.person_search_outlined);
    final rest = tester.getRect(work);
    final farRest = tester.getRect(leads);

    final finger = await tester.startGesture(tester.getCenter(icon(Icons.groups_outlined)));
    await tester.pump();
    await finger.moveBy(const Offset(30, 0));
    await finger.moveTo(rest.center);
    await tester.pump(const Duration(milliseconds: 200));
    final raised = tester.getRect(work);
    expect(raised.width, greaterThan(rest.width * 1.3));
    expect(raised.center.dy, lessThan(rest.center.dy - 8));
    expect(tester.getRect(leads).center.dx, lessThan(farRest.center.dx - 2), reason: 'makes room');

    await finger.up();
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, '/work');
    expect(tester.getRect(icon(Icons.folder_open)).height, closeTo(rest.height, 0.1));
  });

  testWidgets('a mouse magnifies without pressing, and a tap still works', (tester) async {
    final container = await pumpDemo(tester, '/');
    final leads = icon(Icons.person_search_outlined);
    final rest = tester.getRect(leads);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(rest.center);
    await tester.pumpAndSettle();
    expect(tester.getRect(leads).width, greaterThan(rest.width * 1.3));
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(tester.getRect(leads).width, closeTo(rest.width, 0.1));
    await tester.tap(leads);
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, '/leads');
  });

  testWidgets('the menu rows cascade in, top first, and it can be closed', (tester) async {
    await pumpDemo(tester, '/leads');
    await tester.tap(find.byTooltip('Menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 230));
    double shown(String label) =>
        tester
            .widgetList<Opacity>(
              find.ancestor(of: find.text(label), matching: find.byType(Opacity)),
            )
            .firstOrNull
            ?.opacity ??
        1;
    expect(shown('Reports'), greaterThan(shown('Team')));
    expect(shown('Team'), greaterThan(shown('Sign out')));
    await tester.pumpAndSettle();
    expect(shown('Sign out'), 1);
    await tester.tap(find.descendant(of: find.byType(AppMenu), matching: find.byType(IconButton)));
    await tester.pumpAndSettle();
    expect(find.byType(AppMenu), findsNothing);
  });

  testWidgets('with reduced motion nothing moves', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpDemo(tester, '/');
    final work = icon(Icons.folder_open_outlined);
    final rest = tester.getRect(work);
    final finger = await tester.startGesture(rest.center);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getRect(work), rest);
    await finger.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu').hitTestable());
    await tester.pump();
    await tester.pump();
    expect(find.text('Sign out').hitTestable(), findsOneWidget);
  });
}
