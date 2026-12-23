import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/session.dart';

import 'helpers.dart';

void main() {
  testWidgets('sample data opens a dashboard that says what is due', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Look around with sample data'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Orbit Studio'), findsOneWidget);
    expect(find.text('Needs your attention'), findsOneWidget);
    expect(find.text('Add lead'), findsOneWidget);
    expect(find.text('Waiting to be paid'), findsOneWidget);
  });

  testWidgets('sign in checks the email and password first', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('a new account goes through verification and setup to an empty workspace', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Your name'), 'Asha Nair');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'asha@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'longenough1');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Create account'));
    expect(find.text('Agree to the terms to create an account.'), findsOneWidget);
    expect(find.text('Check your email'), findsNothing);

    await tapVisible(tester, find.byType(CheckboxListTile));
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Create account'));
    expect(find.text('Check your email'), findsOneWidget);

    await tester.tap(find.text('I have confirmed my email'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Business name'), 'Asha Photography');
    await tapVisible(tester, find.text('Start 7-day free trial'));

    expect(container.read(sessionProvider).stage, Stage.ready);
    expect(find.textContaining('Asha Photography'), findsOneWidget);
    expect(find.text('Your workspace is ready'), findsOneWidget);
    expect(find.text('Add your first lead'), findsOneWidget);
  });
}
