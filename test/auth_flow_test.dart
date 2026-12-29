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
    expect(find.text('Do this first'), findsOneWidget);
    await tester.tap(find.text('Create new'));
    await tester.pumpAndSettle();
    expect(find.text('Quotation'), findsOneWidget);
    await tester.tap(find.text('Lead'));
    await tester.pumpAndSettle();
    expect(find.text('New lead'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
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
    // The eye button reveals the password and hides it again.
    expect(find.byTooltip('Show password'), findsOneWidget);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Create account'));
    expect(find.text('Agree to the terms to create an account.'), findsOneWidget);
    expect(find.text('Check your email'), findsNothing);

    await tapVisible(tester, find.byType(CheckboxListTile));
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Create account'));
    expect(find.text('Check your email'), findsOneWidget);

    await tester.tap(find.text('I have confirmed my email'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Business name'), 'Asha Photography');
    // Business details for bills: the tax number is checked, and a logo is optional.
    expect(find.text('Add logo'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Business address (optional)'),
      '12 Mount Road, Chennai',
    );
    await tapVisible(tester, find.byType(SwitchListTile));
    final gstin = find.widgetWithText(TextFormField, 'GSTIN (optional)');
    await tester.enterText(gstin, '12345');
    await tapVisible(tester, find.text('Start 7-day free trial'));
    expect(find.text('A GSTIN has 15 characters, like 33ABCDE1234F1Z5.'), findsOneWidget);
    await tester.enterText(gstin, '33abcde1234f1z5');
    await tapVisible(tester, find.text('Start 7-day free trial'));

    expect(container.read(sessionProvider).stage, Stage.ready);
    expect(find.textContaining('Asha Photography'), findsOneWidget);
    expect(find.text('Your workspace is ready'), findsOneWidget);
    expect(find.text('Add your first lead'), findsOneWidget);
  });

  testWidgets('an unknown address explains itself and leads home', (tester) async {
    await pumpDemo(tester, '/no-such-page');
    expect(find.text('This page does not exist'), findsOneWidget);
    await tester.tap(find.text('Go to home'));
    await tester.pumpAndSettle();
    expect(find.text('Do this first'), findsOneWidget);
  });

  testWidgets('home shows payments as money and every action fits a narrow phone', (tester) async {
    await pumpDemo(tester, '/');
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    for (final label in ['Create new', 'Tasks to do', 'Received this month', 'Open']) {
      final box = tester.getRect(find.text(label));
      expect(box.left, greaterThanOrEqualTo(0), reason: label);
      expect(box.right, lessThanOrEqualTo(320), reason: label);
    }
    expect(find.text('Payment of ₹20,000 recorded'), findsWidgets);
  });
}
