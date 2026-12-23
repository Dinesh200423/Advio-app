import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:freelance_os/app/app.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/session.dart';

/// Opens the whole app on a phone-sized screen.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AdvioApp()));
  await tester.pumpAndSettle();
  return container;
}

/// Signs in to the sample workspace and opens [path].
Future<ProviderContainer> pumpDemo(
  WidgetTester tester,
  String path, {
  List<Override> overrides = const [],
}) async {
  final container = await pumpApp(tester, overrides: overrides);
  container.read(sessionProvider.notifier).useDemo();
  await tester.pumpAndSettle();
  container.read(routerProvider).go(path);
  await tester.pumpAndSettle();
  return container;
}

/// Scrolls the control into view first, since real pages are taller than the test screen.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle(); // let any scrolling from typing finish first
  // Centre it, so the floating bottom bar never covers it.
  await Scrollable.ensureVisible(tester.element(finder.first), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}
