import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';

import 'helpers.dart';

/// Every main screen, as a person would reach it.
const _screens = [
  '/',
  '/leads',
  '/leads/l1',
  '/leads/new',
  '/customers',
  '/customers/c1',
  '/work',
  '/work?view=projects',
  '/work/tasks/t1',
  '/work/projects/p1',
  '/billing',
  '/billing?view=invoices',
  '/billing/quotations/q1',
  '/billing/invoices/i1',
  '/billing/invoices/i1/payment',
  '/notifications',
  '/reports',
  '/team',
  '/team/m2',
  '/expenses',
  '/expenses/new',
  '/settings',
  '/subscription',
  '/search',
  '/catalog',
  '/catalog/new',
  '/catalog/k1',
  '/import',
  '/customers/new',
  '/billing/quotations/new',
  '/billing/invoices/new',
  '/work/tasks/new',
  '/work/projects/new',
  '/team/new',
  '/no-such-page',
  '/more',
  '/profile',
  '/terms',
  '/privacy',
];

void main() {
  for (final scale in [1.0, 1.6]) {
    testWidgets('no screen overflows on a narrow phone at text size x$scale', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      final container = await pumpDemo(tester, '/');
      // After pumpDemo, which sets its own size.
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      final problems = <String>[];
      for (final path in _screens) {
        container.read(routerProvider).go(path);
        await tester.pumpAndSettle();
        final problem = tester.takeException();
        if (problem != null) problems.add('$path: ${'$problem'.split('\n').first}');
      }
      expect(problems, isEmpty);
    });
  }

  testWidgets('buttons are big enough to tap and carry a label', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDemo(tester, '/');
    for (final path in ['/', '/leads', '/billing', '/more', '/expenses/new']) {
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      container.read(routerProvider).go(path);
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: path);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: path);
    }
    handle.dispose();
  });
}
