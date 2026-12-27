import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/backend/backend.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';
import 'support/fake_backend.dart';

/// A server that takes a moment to answer, or cannot be reached for one table.
class _SlowBackend extends FakeBackend {
  _SlowBackend(FakeBackend from, {this.broken}) : super(user: from.user) {
    tables.addAll(from.tables);
  }
  final String? broken;

  @override
  Future<List<Map<String, dynamic>>> select(
    String table, {
    String columns = '*',
    Map<String, Object> match = const {},
    String? orderBy,
    bool ascending = false,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (table == broken) throw const BackendFailure('No connection.');
    return super.select(
      table,
      columns: columns,
      match: match,
      orderBy: orderBy,
      ascending: ascending,
    );
  }
}

void main() {
  testWidgets('the web address follows pages opened on top of others', (tester) async {
    final reported = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, (
      call,
    ) async {
      if (call.method == 'routeInformationUpdated') {
        reported.add((call.arguments as Map)['uri'] as String);
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        null,
      ),
    );
    final router = (await pumpDemo(tester, '/customers')).read(routerProvider);
    router.push('/customers/c1');
    await tester.pumpAndSettle();
    expect(reported.last, '/customers/c1');
    router.push('/reports');
    await tester.pumpAndSettle();
    expect(reported.last, '/reports');
    router.pop();
    await tester.pumpAndSettle();
    expect(reported.last, '/customers/c1');
    router.pop();
    await tester.pumpAndSettle();
    expect(reported.last, '/customers');
  });

  Future<void> launchAt(WidgetTester tester, String address, FakeBackend backend) async {
    tester.platformDispatcher.defaultRouteNameTestValue = address;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await pumpApp(tester, overrides: [backendProvider.overrideWithValue(backend)]);
    // The loading screen animates nothing, so step time until every answer has arrived.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('refreshing Settings waits for the details, so saving cannot blank them', (
    tester,
  ) async {
    await launchAt(tester, '/settings', _SlowBackend(signedInOwner()));
    expect(find.text('Business settings'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Asha Photography'), findsOneWidget);
    // Nothing is underneath, so the arrow leads home.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Business settings'), findsNothing);
    expect(find.textContaining('Asha Photography'), findsOneWidget);
  });

  testWidgets('if the details cannot be loaded it goes home instead of a blank form', (
    tester,
  ) async {
    await launchAt(tester, '/settings', _SlowBackend(signedInOwner(), broken: 'businesses'));
    expect(find.text('Business settings'), findsNothing);
    expect(find.text('No connection.'), findsOneWidget);
  });

  testWidgets('a signed-out person who opens an address is asked to sign in', (tester) async {
    await launchAt(tester, '/settings', FakeBackend());
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('the legal pages can be left when opened directly', (tester) async {
    await launchAt(tester, '/privacy', FakeBackend());
    expect(find.text('Privacy policy'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });
}
