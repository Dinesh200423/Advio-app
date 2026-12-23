import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/backend/codecs.dart';
import 'package:freelance_os/data/seed.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';

/// The columns the database lets the app write, read straight from the migration, so the app
/// and the grants can never drift apart unnoticed.
Map<String, ({Set<String> insert, Set<String> update})> grantsFromMigration() {
  final sql = [
    for (final f in Directory('supabase/migrations').listSync().whereType<File>())
      if (f.path.endsWith('.sql')) f.readAsStringSync(),
  ].join('\n');
  final out = <String, ({Set<String> insert, Set<String> update})>{};
  final grant = RegExp(r'grant\s+(.*?)\s+on public\.(\w+) to authenticated;', dotAll: true);
  for (final m in grant.allMatches(sql)) {
    final body = m.group(1)!;
    Set<String> cols(String verb) {
      final c = RegExp('$verb \\(([^)]*)\\)').firstMatch(body);
      return c == null ? {} : c.group(1)!.split(',').map((s) => s.trim()).toSet();
    }

    // Column grants add up across migrations.
    final before = out[m.group(2)!];
    out[m.group(2)!] = (
      insert: {...?before?.insert, ...cols('insert')},
      update: {...?before?.update, ...cols('update')},
    );
  }
  return out;
}

void main() {
  final seed = Seed(DateTime(2026, 12, 23, 10));
  final grants = grantsFromMigration();

  test('every column the app sends is one the database grants', () {
    void check<T>(Codec<T> codec, T sample, {bool inserts = true, bool patches = true}) {
      final g = grants[codec.table]!;
      if (inserts) {
        final keys = codec.insert(sample, 'biz').keys.toSet();
        expect(keys.difference(g.insert), isEmpty, reason: '${codec.table} insert');
      }
      if (patches) {
        final keys = codec.patch(sample).keys.toSet();
        expect(keys.difference(g.update), isEmpty, reason: '${codec.table} update');
      }
    }

    check(leadCodec, seed.leads.first);
    check(customerCodec, seed.customers.first);
    check(projectCodec, seed.projects.first);
    check(taskCodec, seed.tasks.first);
    check(quotationCodec, seed.quotations.first);
    check(invoiceCodec, seed.invoices.first);
    check(paymentCodec, seed.payments.first, patches: false);
    check(expenseCodec, seed.expenses.first);
    check(catalogCodec, seed.catalog.first);
    check(memberCodec, seed.members.first, inserts: false);
    check(notificationCodec, seed.notifications.first, inserts: false);
    expect(
      businessPatch(const Business(name: 'x', type: 'y')).keys
          .toSet()
          .difference(grants['businesses']!.update),
      isEmpty,
    );
  });

  test('records survive a trip to the database and back', () {
    Map<String, dynamic> stored<T>(Codec<T> c, T item) => {
      ...c.insert(item, 'biz'),
      'created_at': '2026-12-23T04:30:00Z',
    };

    final lead = seed.leads.firstWhere((l) => l.followUp != null);
    final back = leadCodec.fromRow(stored(leadCodec, lead));
    expect(back.name, lead.name);
    expect(back.stage, lead.stage);
    expect(back.source, lead.source);
    expect(back.value, lead.value);
    expect(back.followUp, DateTime(lead.followUp!.year, lead.followUp!.month, lead.followUp!.day));

    final q = seed.quotations.first;
    final qBack = quotationCodec.fromRow({...stored(quotationCodec, q), 'number': q.number});
    expect(qBack.items.length, q.items.length);
    expect(qBack.totals.total, closeTo(q.totals.total, 0.001));
    expect(qBack.validUntil, DateTime(q.validUntil.year, q.validUntil.month, q.validUntil.day));

    final p = seed.projects.firstWhere((p) => p.milestones.isNotEmpty);
    final pBack = projectCodec.fromRow(stored(projectCodec, p));
    expect(
      [for (final m in pBack.milestones) (m.title, m.done)],
      [for (final m in p.milestones) (m.title, m.done)],
    );
  });

  test('derived statuses are never stored', () {
    final inv = seed.invoices.first.copyWith(status: InvoiceStatus.overdue);
    expect(invoiceCodec.patch(inv)['status'], 'issued');
    expect(invoiceCodec.patch(inv.copyWith(status: InvoiceStatus.paid))['status'], 'issued');
    expect(invoiceCodec.patch(inv.copyWith(status: InvoiceStatus.draft))['status'], 'draft');
    final q = seed.quotations.first.copyWith(status: QuotationStatus.expired);
    expect(quotationCodec.patch(q)['status'], 'sent');
  });

  test('dates go as calendar dates, timelines come back newest first', () {
    final task = Task(id: 't', title: 'Call', due: DateTime(2027, 1, 5, 18, 30));
    expect(taskCodec.patch(task)['due'], '2027-01-05');
    final back = taskCodec.fromRow({
      ...taskCodec.insert(task, 'biz'),
      'activities': [
        {'at': '2026-12-20T10:00:00Z', 'body': 'older', 'by_id': 'm1'},
        {'at': '2026-12-22T10:00:00Z', 'body': 'newer', 'by_id': 'm1'},
      ],
    });
    expect(back.comments.map((c) => c.text), ['newer', 'older']);
    expect(back.due, DateTime(2027, 1, 5));
  });

  test('unknown values from the server fall back safely', () {
    final m = memberCodec.fromRow({
      'id': 'x',
      'name': 'N',
      'email': 'e@x.co',
      'role': 'superuser',
      'active': true,
    });
    expect(m.role, Role.staff);
    final s = subscriptionFromRow({
      'state': 'mystery',
      'trial_ends_at': '2026-12-30T00:00:00Z',
      'renews_at': null,
    });
    expect(s.state, SubscriptionState.expired);
  });
}
