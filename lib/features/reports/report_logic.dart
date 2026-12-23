import '../../domain/entities.dart';
import '../../domain/enums.dart';

enum ReportRange {
  month('This month'),
  last30('Last 30 days'),
  year('This year'),
  all('All time');

  const ReportRange(this.label);
  final String label;
}

/// A span of time, with an open end when it runs to the present or has no start.
class Period {
  const Period(this.from, this.to);
  final DateTime? from;

  /// Exclusive.
  final DateTime? to;

  bool contains(DateTime d) =>
      (from == null || !d.isBefore(from!)) && (to == null || d.isBefore(to!));

  static Period of(ReportRange range, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    return switch (range) {
      ReportRange.month => Period(DateTime(now.year, now.month), tomorrow),
      ReportRange.last30 => Period(today.subtract(const Duration(days: 29)), tomorrow),
      ReportRange.year => Period(DateTime(now.year), tomorrow),
      ReportRange.all => const Period(null, null),
    };
  }
}

class SourceRow {
  const SourceRow(this.source, this.leads, this.won);
  final LeadSource source;
  final int leads;
  final int won;
}

class LeadReport {
  const LeadReport({
    required this.created,
    required this.converted,
    required this.byStage,
    required this.bySource,
  });
  final int created;
  final int converted;
  final Map<LeadStage, int> byStage;
  final List<SourceRow> bySource;

  /// Share of the leads created in the period that became customers. Null when there were none.
  double? get conversionRate => created == 0 ? null : converted / created;
}

LeadReport leadReport(List<Lead> leads, Period p) {
  final inPeriod = leads.where((l) => !l.archived && p.contains(l.createdAt)).toList();
  final byStage = {for (final s in LeadStage.values) s: inPeriod.where((l) => l.stage == s).length};
  final rows = <SourceRow>[
    for (final s in LeadSource.values)
      if (inPeriod.any((l) => l.source == s))
        SourceRow(
          s,
          inPeriod.where((l) => l.source == s).length,
          inPeriod
              .where((l) => l.source == s && (l.stage == LeadStage.won || l.customerId != null))
              .length,
        ),
  ]..sort((a, b) => b.leads.compareTo(a.leads));
  return LeadReport(
    created: inPeriod.length,
    converted: inPeriod.where((l) => l.stage == LeadStage.won || l.customerId != null).length,
    byStage: byStage,
    bySource: rows,
  );
}

class QuotationReport {
  const QuotationReport({
    required this.counts,
    required this.valueSent,
    required this.valueAccepted,
  });
  final Map<QuotationStatus, int> counts;

  /// Value of everything that left draft, and of what was accepted.
  final double valueSent;
  final double valueAccepted;

  int get decided =>
      (counts[QuotationStatus.accepted] ?? 0) +
      (counts[QuotationStatus.rejected] ?? 0) +
      (counts[QuotationStatus.expired] ?? 0);

  /// Accepted out of every quotation that got an answer, or ran out without one.
  double? get acceptanceRate =>
      decided == 0 ? null : (counts[QuotationStatus.accepted] ?? 0) / decided;
}

QuotationReport quotationReport(List<Quotation> quotations, Period p, DateTime now) {
  final inPeriod = quotations.where((q) => p.contains(q.date)).toList();
  final counts = {
    for (final s in QuotationStatus.values)
      s: inPeriod.where((q) => q.effectiveStatus(now) == s).length,
  };
  final sent = inPeriod.where((q) => q.status != QuotationStatus.draft);
  return QuotationReport(
    counts: counts,
    valueSent: sent.fold(0.0, (s, q) => s + q.totals.total),
    valueAccepted: inPeriod
        .where((q) => q.status == QuotationStatus.accepted)
        .fold(0.0, (s, q) => s + q.totals.total),
  );
}

class MonthTotals {
  const MonthTotals(this.month, this.invoiced, this.received);
  final DateTime month;
  final double invoiced;
  final double received;
}

class MoneyReport {
  const MoneyReport({
    required this.invoiced,
    required this.received,
    required this.paidOnInvoiced,
    required this.outstanding,
    required this.overdue,
    required this.months,
  });

  /// Value of invoices issued in the period (drafts and cancelled ones do not count).
  final double invoiced;

  /// Payments recorded in the period. This is the figure ADVIO treats as revenue.
  final double received;

  /// How much of the period's invoices has been paid so far, whenever the payment came.
  final double paidOnInvoiced;

  /// What customers owe right now, whatever the period.
  final double outstanding;
  final double overdue;
  final List<MonthTotals> months;

  double? get collectionRate => invoiced == 0 ? null : (paidOnInvoiced / invoiced).clamp(0, 1);
}

/// The invoices and payments the report needs, already matched up.
typedef InvoiceFigures = ({Invoice invoice, double paid, InvoiceStatus status});

MoneyReport moneyReport(
  List<InvoiceFigures> invoices,
  List<Payment> payments,
  Period p,
  DateTime now,
) {
  bool counts(InvoiceFigures v) =>
      v.status != InvoiceStatus.draft && v.status != InvoiceStatus.cancelled;
  final issued = invoices.where((v) => counts(v) && p.contains(v.invoice.issueDate)).toList();

  final owed = invoices.where(
    (v) =>
        v.status == InvoiceStatus.issued ||
        v.status == InvoiceStatus.partiallyPaid ||
        v.status == InvoiceStatus.overdue,
  );
  double balance(InvoiceFigures v) => (v.invoice.totals.total - v.paid).clamp(0, double.infinity);

  final months = <MonthTotals>[
    for (var back = 5; back >= 0; back--)
      () {
        final start = DateTime(now.year, now.month - back);
        final end = DateTime(now.year, now.month - back + 1);
        final month = Period(start, end);
        return MonthTotals(
          start,
          invoices
              .where((v) => counts(v) && month.contains(v.invoice.issueDate))
              .fold(0.0, (s, v) => s + v.invoice.totals.total),
          payments.where((x) => month.contains(x.date)).fold(0.0, (s, x) => s + x.amount),
        );
      }(),
  ];

  return MoneyReport(
    invoiced: issued.fold(0.0, (s, v) => s + v.invoice.totals.total),
    received: payments.where((x) => p.contains(x.date)).fold(0.0, (s, x) => s + x.amount),
    paidOnInvoiced: issued.fold(0.0, (s, v) => s + v.paid.clamp(0, v.invoice.totals.total)),
    outstanding: owed.fold(0.0, (s, v) => s + balance(v)),
    overdue: owed
        .where((v) => v.status == InvoiceStatus.overdue)
        .fold(0.0, (s, v) => s + balance(v)),
    months: months,
  );
}

class CustomerRow {
  const CustomerRow(this.customer, this.invoiced);
  final Customer customer;
  final double invoiced;
}

class CustomerReport {
  const CustomerReport({required this.total, required this.added, required this.top});
  final int total;
  final int added;
  final List<CustomerRow> top;
}

CustomerReport customerReport(List<Customer> customers, List<InvoiceFigures> invoices, Period p) {
  final active = customers.where((c) => !c.archived).toList();
  final rows = <CustomerRow>[
    for (final c in active)
      CustomerRow(
        c,
        invoices
            .where(
              (v) =>
                  v.invoice.customerId == c.id &&
                  v.status != InvoiceStatus.draft &&
                  v.status != InvoiceStatus.cancelled &&
                  p.contains(v.invoice.issueDate),
            )
            .fold(0.0, (s, v) => s + v.invoice.totals.total),
      ),
  ].where((r) => r.invoiced > 0).toList()..sort((a, b) => b.invoiced.compareTo(a.invoiced));
  return CustomerReport(
    total: active.length,
    added: active.where((c) => p.contains(c.createdAt)).length,
    top: rows.take(5).toList(),
  );
}

class TaskReport {
  const TaskReport({
    required this.total,
    required this.completed,
    required this.open,
    required this.overdue,
  });
  final int total;
  final int completed;
  final int open;
  final int overdue;
  double? get completionRate => total == 0 ? null : completed / total;
}

TaskReport taskReport(List<Task> tasks, DateTime now) => TaskReport(
  total: tasks.length,
  completed: tasks.where((t) => t.status == TaskStatus.completed).length,
  open: tasks.where((t) => t.status != TaskStatus.completed).length,
  overdue: tasks.where((t) => t.isOverdue(now)).length,
);

/// What the business paid out in the period.
double expensesTotal(List<Expense> expenses, Period p) =>
    expenses.where((e) => p.contains(e.date)).fold(0.0, (s, e) => s + e.amount);
