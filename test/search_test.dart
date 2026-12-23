import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/seed.dart';
import 'package:freelance_os/features/search/search_logic.dart';
import 'package:freelance_os/features/search/search_screen.dart';

import 'helpers.dart';

List<SearchHit> run(String q, {bool money = true}) {
  final s = Seed(DateTime(2026, 12, 23, 10));
  return searchEverything(
    q,
    leads: s.leads,
    customers: s.customers,
    quotations: s.quotations,
    invoices: s.invoices,
    projects: s.projects,
    tasks: s.tasks,
    canSeeMoney: money,
  );
}

void main() {
  group('search logic', () {
    test('needs at least two characters', () {
      expect(run(''), isEmpty);
      expect(run('d'), isEmpty);
    });

    test('finds a customer by company, contact name, phone and email', () {
      for (final q in ['kreative', 'divya', '98840 22110', '9884022110', 'divya@kreativekids']) {
        expect(run(q).any((h) => h.kind == HitKind.customer && h.id == 'c1'), isTrue, reason: q);
      }
    });

    test('every word must match, in any order', () {
      expect(run('krishnan divya').any((h) => h.id == 'c1'), isTrue);
      expect(run('divya zzzz'), isEmpty);
    });

    test('finds invoices by number and by the customer name', () {
      final byNumber = run('INV-0002');
      expect(byNumber.where((h) => h.kind == HitKind.invoice), isNotEmpty);
      expect(run('pillai').any((h) => h.kind == HitKind.invoice), isTrue);
    });

    test('money documents are hidden from people who cannot see money', () {
      final hits = run('pillai', money: false);
      expect(hits.any((h) => h.kind == HitKind.invoice || h.kind == HitKind.quotation), isFalse);
      expect(hits.any((h) => h.kind == HitKind.customer), isTrue);
    });

    test('a name that starts with the word ranks above one that only contains it', () {
      final hits = run('rao').where((h) => h.kind == HitKind.customer).toList();
      expect(hits, isNotEmpty);
      for (var i = 1; i < hits.length; i++) {
        expect(hits[i].score, greaterThanOrEqualTo(hits[i - 1].score));
      }
    });

    test('each hit says where to open', () {
      expect(run('kreative').firstWhere((h) => h.id == 'c1').route, '/customers/c1');
    });
  });

  group('search screen', () {
    testWidgets('opens from the dashboard, finds a customer and opens it', (tester) async {
      await pumpDemo(tester, '/');
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      expect(find.text('Find anything'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'kreative');
      await tester.pumpAndSettle();
      expect(find.text('Kreative Kids'), findsWidgets); // the result, among pages beneath it
      // Results are grouped under a heading per kind.
      final inSearch = find.byType(SearchScreen);
      expect(find.descendant(of: inSearch, matching: find.text('Customers')), findsOneWidget);
      await tester.tap(find.descendant(of: inSearch, matching: find.byType(InkWell)).first);
      await tester.pumpAndSettle();
      expect(inSearch.hitTestable(), findsNothing); // moved on to the record
    });

    testWidgets('says so when nothing matches', (tester) async {
      await pumpDemo(tester, '/search');
      await tester.enterText(find.byType(TextField), 'qqqqzz');
      await tester.pumpAndSettle();
      expect(find.text('No matches'), findsOneWidget);
    });
  });
}
