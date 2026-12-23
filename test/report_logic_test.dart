import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/features/reports/report_logic.dart';

void main() {
  final now = DateTime(2026, 12, 23, 10);

  group('periods', () {
    test('this month starts on the 1st and includes today', () {
      final p = Period.of(ReportRange.month, now);
      expect(p.contains(DateTime(2026, 12, 1)), isTrue);
      expect(p.contains(DateTime(2026, 12, 23, 23, 59)), isTrue);
      expect(p.contains(DateTime(2026, 11, 30)), isFalse);
      expect(p.contains(DateTime(2026, 12, 24)), isFalse);
    });

    test('last 30 days is thirty calendar days ending today', () {
      final p = Period.of(ReportRange.last30, now);
      expect(p.contains(DateTime(2026, 11, 24)), isTrue);
      expect(p.contains(DateTime(2026, 11, 23)), isFalse);
    });

    test('all time has no limits', () {
      expect(Period.of(ReportRange.all, now).contains(DateTime(2001)), isTrue);
    });
  });

  group('leads', () {
    Lead lead(String id, LeadSource s, LeadStage st, DateTime at, {String? customer}) =>
        Lead(id: id, name: id, source: s, stage: st, createdAt: at, customerId: customer);

    test('conversion is customers made out of the leads created in the period', () {
      final leads = [
        lead('a', LeadSource.website, LeadStage.won, DateTime(2026, 12, 2), customer: 'c'),
        lead('b', LeadSource.website, LeadStage.newLead, DateTime(2026, 12, 5)),
        lead('c', LeadSource.referral, LeadStage.lost, DateTime(2026, 12, 6)),
        lead('old', LeadSource.referral, LeadStage.won, DateTime(2026, 10, 6)),
      ];
      final r = leadReport(leads, Period.of(ReportRange.month, now));
      expect(r.created, 3);
      expect(r.converted, 1);
      expect(r.conversionRate, closeTo(1 / 3, 1e-9));
      expect(r.byStage[LeadStage.lost], 1);
      expect(r.bySource.first.source, LeadSource.website);
      expect(r.bySource.first.leads, 2);
      expect(r.bySource.first.won, 1);
    });

    test('no leads means no rate rather than a division by zero', () {
      expect(leadReport([], Period.of(ReportRange.month, now)).conversionRate, isNull);
    });

    test('archived leads are left out', () {
      final archived = Lead(
        id: 'x',
        name: 'x',
        source: LeadSource.other,
        createdAt: DateTime(2026, 12, 2),
        archived: true,
      );
      expect(leadReport([archived], Period.of(ReportRange.all, now)).created, 0);
    });
  });

  group('quotations', () {
    Quotation q(String id, QuotationStatus s, double rate, {DateTime? until}) => Quotation(
      id: id,
      number: id,
      customerId: 'c',
      date: DateTime(2026, 12, 3),
      validUntil: until ?? DateTime(2027, 1, 3),
      status: s,
      items: [LineItem(description: 'x', rate: rate)],
    );

    test('acceptance counts accepted out of accepted, rejected and expired', () {
      final r = quotationReport(
        [
          q('1', QuotationStatus.accepted, 1000),
          q('2', QuotationStatus.rejected, 500),
          q('3', QuotationStatus.sent, 400, until: DateTime(2026, 12, 10)), // lapsed, so expired
          q('4', QuotationStatus.sent, 300), // still open: not decided yet
          q('5', QuotationStatus.draft, 9999),
        ],
        Period.of(ReportRange.month, now),
        now,
      );
      expect(r.counts[QuotationStatus.expired], 1);
      expect(r.decided, 3);
      expect(r.acceptanceRate, closeTo(1 / 3, 1e-9));
      expect(r.valueSent, 2200); // drafts do not count as sent
      expect(r.valueAccepted, 1000);
    });
  });

  group('money', () {
    InvoiceFigures inv(
      String id,
      DateTime issued,
      double amount,
      double paid,
      InvoiceStatus status,
    ) => (
      invoice: Invoice(
        id: id,
        number: id,
        customerId: 'c',
        issueDate: issued,
        dueDate: issued.add(const Duration(days: 15)),
        items: [LineItem(description: 'x', rate: amount)],
        status: InvoiceStatus.issued,
      ),
      paid: paid,
      status: status,
    );

    test('invoiced, received and outstanding are three different figures', () {
      final invoices = [
        inv('a', DateTime(2026, 12, 2), 1000, 400, InvoiceStatus.partiallyPaid),
        inv('b', DateTime(2026, 11, 2), 2000, 2000, InvoiceStatus.paid),
        inv('c', DateTime(2026, 12, 4), 500, 0, InvoiceStatus.overdue),
        inv('draft', DateTime(2026, 12, 5), 9999, 0, InvoiceStatus.draft),
      ];
      final payments = [
        Payment(id: 'p1', invoiceId: 'a', amount: 400, date: DateTime(2026, 12, 10)),
        Payment(
          id: 'p2',
          invoiceId: 'b',
          amount: 2000,
          date: DateTime(2026, 12, 12),
        ), // paid late, for a November invoice
      ];
      final r = moneyReport(invoices, payments, Period.of(ReportRange.month, now), now);
      expect(r.invoiced, 1500); // a + c, issued in December
      expect(r.received, 2400); // both payments landed in December
      expect(r.paidOnInvoiced, 400);
      expect(r.collectionRate, closeTo(400 / 1500, 1e-9));
      expect(r.outstanding, 1100); // 600 + 500
      expect(r.overdue, 500);
    });

    test('the six month series ends with this month and puts each amount in its own month', () {
      final invoices = [inv('a', DateTime(2026, 10, 9), 700, 0, InvoiceStatus.issued)];
      final payments = [Payment(id: 'p', invoiceId: 'a', amount: 300, date: DateTime(2026, 12, 1))];
      final r = moneyReport(invoices, payments, Period.of(ReportRange.all, now), now);
      expect(r.months, hasLength(6));
      expect(r.months.first.month, DateTime(2026, 7));
      expect(r.months.last.month, DateTime(2026, 12));
      expect(r.months[3].invoiced, 700); // October
      expect(r.months[5].received, 300);
    });

    test('collection rate is null with nothing invoiced', () {
      expect(moneyReport([], [], Period.of(ReportRange.all, now), now).collectionRate, isNull);
    });
  });

  test('top customers are ranked by what they were invoiced in the period', () {
    final customers = [
      Customer(id: 'a', name: 'A', createdAt: DateTime(2026, 12, 1)),
      Customer(id: 'b', name: 'B', createdAt: DateTime(2026, 1, 1)),
      Customer(id: 'z', name: 'Z', createdAt: DateTime(2026, 1, 1), archived: true),
    ];
    InvoiceFigures inv(String c, double amount) => (
      invoice: Invoice(
        id: '$c$amount',
        number: 'x',
        customerId: c,
        issueDate: DateTime(2026, 12, 3),
        dueDate: DateTime(2026, 12, 18),
        items: [LineItem(description: 'x', rate: amount)],
      ),
      paid: 0.0,
      status: InvoiceStatus.issued,
    );
    final r = customerReport(customers, [
      inv('a', 100),
      inv('b', 900),
      inv('z', 5000),
    ], Period.of(ReportRange.month, now));
    expect(r.total, 2);
    expect(r.added, 1);
    expect(r.top.map((x) => x.customer.id), ['b', 'a']);
  });

  test('task report', () {
    final tasks = [
      const Task(id: '1', title: 'a', status: TaskStatus.completed),
      Task(id: '2', title: 'b', due: DateTime(2026, 12, 1)),
      Task(id: '3', title: 'c', due: DateTime(2027, 1, 1)),
    ];
    final r = taskReport(tasks, now);
    expect((r.total, r.completed, r.open, r.overdue), (3, 1, 2, 1));
    expect(r.completionRate, closeTo(1 / 3, 1e-9));
  });
}
