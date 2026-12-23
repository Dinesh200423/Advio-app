import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/tokens.dart';
import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';
import 'report_logic.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportRange _range = ReportRange.month;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(nowProvider);
    final currency = ref.watch(businessProvider).currency;
    final period = Period.of(_range, now);

    final views = ref.watch(invoiceViewsProvider);
    final figures = [for (final v in views) (invoice: v.invoice, paid: v.paid, status: v.status)];
    final payments = ref.watch(paymentsProvider);

    final leads = leadReport(ref.watch(leadsProvider), period);
    final quotes = quotationReport(ref.watch(quotationsProvider), period, now);
    final cash = moneyReport(figures, payments, period, now);
    final spent = expensesTotal(ref.watch(expensesProvider), period);
    final customers = customerReport(ref.watch(customersProvider), figures, period);
    final tasks = taskReport(ref.watch(tasksProvider), now);

    String pct(double? v) => v == null ? 'No data' : '${(v * 100).round()}%';

    if (!ref.watch(currentMemberProvider).role.canSeeReports) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reports')),
        body: const SafeArea(
          child: Frame(
            child: Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: EmptyNote(
                title: 'Reports are for managers, admins and the owner',
                body: 'Your own leads and tasks are on the Today screen.',
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilterChips<ReportRange>(
                  options: [for (final r in ReportRange.values) (r, r.label)],
                  selected: _range,
                  onSelected: (r) => setState(() => _range = r),
                ),
                const SectionHeader('Money'),
                FigurePair(
                  Figure(money(cash.invoiced, currency), 'Invoiced'),
                  Figure(money(cash.received, currency), 'Received'),
                ),
                FigurePair(
                  Figure(money(cash.outstanding, currency), 'Outstanding now'),
                  Figure(money(cash.overdue, currency), 'Overdue now'),
                ),
                FigurePair(
                  Figure(money(spent, currency), 'Spent'),
                  Figure(money(cash.received - spent, currency), 'Profit'),
                ),
                const SizedBox(height: Gap.sm),
                Text(
                  'Invoiced is what you billed in this period. Received is what customers actually paid, and is what ADVIO counts as revenue. Profit is Received minus Spent. They differ whenever customers pay late. ${cash.collectionRate == null ? '' : '${pct(cash.collectionRate)} of this period\'s invoices have been paid so far.'}',
                  style: Type.small,
                ),
                const SizedBox(height: Gap.lg),
                Text(
                  'Last six months',
                  style: Type.small.copyWith(color: Palette.ink, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: Gap.sm),
                const Wrap(
                  spacing: Gap.md,
                  children: [_Key('Invoiced', Palette.mute), _Key('Received', Palette.ink)],
                ),
                const SizedBox(height: Gap.md),
                SizedBox(
                  height: 200,
                  child: _MonthChart(months: cash.months, currency: currency),
                ),
                const SectionHeader('Leads'),
                FigurePair(
                  Figure('${leads.created}', 'Leads added'),
                  Figure(pct(leads.conversionRate), 'Became customers'),
                ),
                const SizedBox(height: Gap.sm),
                Text(
                  'By stage',
                  style: Type.small.copyWith(color: Palette.ink, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: Gap.xs),
                for (final s in LeadStage.values)
                  _BarRow(label: s.label, value: leads.byStage[s] ?? 0, max: leads.created),
                if (leads.bySource.isNotEmpty) ...[
                  const SizedBox(height: Gap.md),
                  Text(
                    'By source',
                    style: Type.small.copyWith(color: Palette.ink, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: Gap.xs),
                  for (var i = 0; i < leads.bySource.length; i++)
                    RuledRow(
                      title: leads.bySource[i].source.label,
                      subtitle: leads.bySource[i].won == 0
                          ? null
                          : '${leads.bySource[i].won} became customers',
                      trailing: Text('${leads.bySource[i].leads}', style: Type.figure),
                      last: i == leads.bySource.length - 1,
                    ),
                ],
                const SectionHeader('Quotations'),
                FigurePair(
                  Figure(pct(quotes.acceptanceRate), 'Acceptance rate'),
                  Figure(money(quotes.valueAccepted, currency), 'Value accepted'),
                ),
                FigurePair(
                  Figure(money(quotes.valueSent, currency), 'Value quoted'),
                  Figure('${quotes.counts[QuotationStatus.sent] ?? 0}', 'Waiting for a reply'),
                ),
                const SizedBox(height: Gap.xs),
                Text(
                  'Acceptance is accepted out of every quotation that was accepted, rejected or ran out of time.',
                  style: Type.micro,
                ),
                const SectionHeader('Customers'),
                FigurePair(
                  Figure('${customers.total}', 'Customers'),
                  Figure('${customers.added}', 'Added in this period'),
                ),
                if (customers.top.isNotEmpty) ...[
                  const SizedBox(height: Gap.sm),
                  Text(
                    'Most invoiced',
                    style: Type.small.copyWith(color: Palette.ink, fontWeight: FontWeight.w600),
                  ),
                  for (var i = 0; i < customers.top.length; i++)
                    RuledRow(
                      title: customers.top[i].customer.displayName,
                      trailing: Text(
                        money(customers.top[i].invoiced, currency),
                        style: Type.figure,
                      ),
                      last: i == customers.top.length - 1,
                    ),
                ],
                const SectionHeader('Tasks'),
                FigurePair(
                  Figure(pct(tasks.completionRate), 'Completed'),
                  Figure('${tasks.open}', 'Still open'),
                ),
                FigurePair(
                  Figure('${tasks.overdue}', 'Overdue'),
                  Figure('${tasks.total}', 'In total'),
                ),
                const SizedBox(height: Gap.xs),
                const Text(
                  'Tasks are counted across all time, not just this period.',
                  style: Type.micro,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.value, required this.max});
  final String label;
  final int value;
  final int max;

  @override
  Widget build(BuildContext context) {
    final fraction = max == 0 ? 0.0 : value / max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(width: 96, child: Text(label, style: Type.small)),
          Expanded(
            child: Stack(
              children: [
                Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: Palette.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: Palette.ink,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 32,
            child: Text('$value', textAlign: TextAlign.right, style: Type.figure),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 6),
      Text(label, style: Type.small),
    ],
  );
}

class _MonthChart extends StatelessWidget {
  const _MonthChart({required this.months, required this.currency});
  final List<MonthTotals> months;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final peak = months.fold(
      0.0,
      (m, x) => [m, x.invoiced, x.received].reduce((a, b) => a > b ? a : b),
    );
    final compact = NumberFormat.compact(locale: 'en_IN');
    return BarChart(
      BarChartData(
        maxY: peak == 0 ? 1 : peak * 1.15,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, _, rod, rodIndex) => BarTooltipItem(
              money(rod.toY, currency),
              const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (v, meta) => v == meta.max
                  ? const SizedBox.shrink()
                  : Text(compact.format(v), style: Type.micro),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(DateFormat('MMM').format(months[v.toInt()].month), style: Type.micro),
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < months.length; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 3,
              barRods: [
                BarChartRodData(
                  toY: months[i].invoiced,
                  width: 9,
                  color: Palette.mute,
                  borderRadius: BorderRadius.circular(2),
                ),
                BarChartRodData(
                  toY: months[i].received,
                  width: 9,
                  color: Palette.ink,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
