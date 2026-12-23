import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/session.dart';
import 'package:freelance_os/domain/entities.dart';

import 'helpers.dart';

void main() {
  testWidgets('reports open on this month and spell out what each money figure means', (
    tester,
  ) async {
    await pumpDemo(tester, '/reports');
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Invoiced'), findsWidgets);
    expect(find.text('Received'), findsWidgets);
    expect(find.textContaining('what ADVIO counts as revenue'), findsOneWidget);
    // Outstanding is the same figure the dashboard shows.
    expect(find.text('₹81,850'), findsOneWidget);
  });

  testWidgets('changing the range changes the numbers', (tester) async {
    await pumpDemo(tester, '/reports');
    final month = tester.widgetList(find.text('Leads added')).length;
    expect(month, 1);
    await tapVisible(tester, find.text('All time'));
    // All eight sample leads are counted over all time.
    expect(find.text('8'), findsWidgets);
  });

  testWidgets('a new workspace shows empty reports without dividing by zero', (tester) async {
    final container = await pumpApp(tester);
    container.read(sessionProvider.notifier).register(name: 'Asha', email: 'asha@example.com');
    container.read(sessionProvider.notifier).confirmEmail();
    container
        .read(sessionProvider.notifier)
        .finishOnboarding(const Business(name: 'Asha Studio', type: 'Freelancer'));
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/reports');
    await tester.pumpAndSettle();
    expect(find.text('No data'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
