import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/lookup.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key, this.showInvoices = false});
  final bool showInvoices;
  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  late bool _invoices = widget.showInvoices;
  QuotationStatus? _quoteFilter;
  InvoiceStatus? _invoiceFilter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(currentMemberProvider).role.canSeeMoney) {
      return const SafeArea(
        child: Frame(
          child: Padding(
            padding: EdgeInsets.all(Gap.lg),
            child: EmptyNote(
              title: 'Billing is for managers, admins and the owner',
              body: 'Quotations, invoices and payments are hidden from staff accounts.',
            ),
          ),
        ),
      );
    }
    return PageScroll(
      onRefresh: ref.read(refreshAllProvider),
      top: Gap.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentSwitch<bool>(
            options: const [(false, 'Quotations'), (true, 'Invoices')],
            selected: _invoices,
            onSelected: (v) => setState(() => _invoices = v),
          ),
          const SizedBox(height: Gap.lg),
          if (_invoices) ..._invoiceList(context) else ..._quotations(context),
        ],
      ),
    );
  }

  List<Widget> _quotations(BuildContext context) {
    final all = ref.watch(quotationsProvider);
    final customers = ref.watch(customersProvider);
    final currency = ref.watch(businessProvider).currency;
    final now = ref.watch(nowProvider);

    bool matches(Quotation q) {
      if (_quoteFilter != null && q.effectiveStatus(now) != _quoteFilter) return false;
      final text = _query.trim().toLowerCase();
      if (text.isEmpty) return true;
      return q.number.toLowerCase().contains(text) ||
          (customers.nameOf(q.customerId) ?? '').toLowerCase().contains(text);
    }

    final visible = all.where(matches).toList()..sort((a, b) => b.date.compareTo(a.date));
    final open = all
        .where((q) => q.effectiveStatus(now) == QuotationStatus.sent)
        .fold(0.0, (s, q) => s + q.totals.total);

    return [
      PageSummary(
        figure: all.isEmpty ? null : money(open, currency),
        label: all.isEmpty
            ? 'Quotes you send will be tracked here until they are accepted.'
            : 'waiting on a reply',
        action: 'New quotation',
        onAction: () => context.push('/billing/quotations/new'),
      ),
      const SizedBox(height: Gap.md),
      TextField(
        decoration: searchDecoration('Search by number or customer'),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: Gap.md),
      FilterChips<QuotationStatus?>(
        options: [(null, 'All'), for (final s in QuotationStatus.values) (s, s.label)],
        selected: _quoteFilter,
        countOf: (s) =>
            s == null ? all.length : all.where((q) => q.effectiveStatus(now) == s).length,
        onSelected: (v) => setState(() => _quoteFilter = v),
      ),
      const SizedBox(height: Gap.md),
      if (visible.isEmpty)
        all.isEmpty
            ? EmptyNote(
                title: 'No quotations yet',
                body: 'Price the work for a customer, send it, and track whether they accept.',
                action: 'Create your first quotation',
                onAction: () => context.push('/billing/quotations/new'),
              )
            : const EmptyNote(title: 'No quotations match', body: 'Try another search or filter.')
      else
        RowList(
          key: ValueKey('$_quoteFilter|$_query'),
          count: visible.length,
          builder: (i) {
            final q = visible[i];
            final status = q.effectiveStatus(now);
            return _DocumentRow(
              customer: customers.nameOf(q.customerId) ?? 'Unknown customer',
              detail: '${q.number}, valid until ${shortDate(q.validUntil, now)}',
              amount: money(q.totals.total, currency),
              status: StatusLabel(status.label, color: quotationStatusColor(status)),
              onTap: () => context.push('/billing/quotations/${q.id}'),
            );
          },
        ),
    ];
  }

  List<Widget> _invoiceList(BuildContext context) {
    final views = ref.watch(invoiceViewsProvider);
    final customers = ref.watch(customersProvider);
    final currency = ref.watch(businessProvider).currency;
    final now = ref.watch(nowProvider);

    bool matches(InvoiceView v) {
      if (_invoiceFilter != null && v.status != _invoiceFilter) return false;
      final text = _query.trim().toLowerCase();
      if (text.isEmpty) return true;
      return v.invoice.number.toLowerCase().contains(text) ||
          (customers.nameOf(v.invoice.customerId) ?? '').toLowerCase().contains(text);
    }

    final visible = views.where(matches).toList()
      ..sort((a, b) => b.invoice.issueDate.compareTo(a.invoice.issueDate));
    final owed = views.where((v) => v.isOwed).fold(0.0, (s, v) => s + v.balance);
    final overdue = views
        .where((v) => v.status == InvoiceStatus.overdue)
        .fold(0.0, (s, v) => s + v.balance);

    return [
      PageSummary(
        figure: views.isEmpty ? null : money(owed, currency),
        label: views.isEmpty
            ? 'Invoices you issue and the payments against them are tracked here.'
            : 'outstanding',
        warning: overdue > 0 ? '${money(overdue, currency)} overdue' : null,
        action: 'New invoice',
        onAction: () => context.push('/billing/invoices/new'),
      ),
      const SizedBox(height: Gap.md),
      TextField(
        decoration: searchDecoration('Search by number or customer'),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: Gap.md),
      FilterChips<InvoiceStatus?>(
        options: [(null, 'All'), for (final s in InvoiceStatus.values) (s, s.label)],
        selected: _invoiceFilter,
        countOf: (s) => s == null ? views.length : views.where((v) => v.status == s).length,
        onSelected: (v) => setState(() => _invoiceFilter = v),
      ),
      const SizedBox(height: Gap.md),
      if (visible.isEmpty)
        views.isEmpty
            ? EmptyNote(
                title: 'No invoices yet',
                body: 'Bill a customer for finished work, or turn an accepted quotation into an invoice.',
                action: 'Create your first invoice',
                onAction: () => context.push('/billing/invoices/new'),
              )
            : const EmptyNote(title: 'No invoices match', body: 'Try another search or filter.')
      else
        RowList(
          key: ValueKey('$_invoiceFilter|$_query'),
          count: visible.length,
          builder: (i) {
            final v = visible[i];
            final partly = v.isOwed && v.paid > 0;
            return _DocumentRow(
              customer: customers.nameOf(v.invoice.customerId) ?? 'Unknown customer',
              detail: '${v.invoice.number}, due ${shortDate(v.invoice.dueDate, now)}',
              amount: partly ? '${money(v.balance, currency)} left' : money(v.total, currency),
              status: StatusLabel(v.status.label, color: invoiceStatusColor(v.status)),
              onTap: () => context.push('/billing/invoices/${v.invoice.id}'),
            );
          },
        ),
    ];
  }
}

/// A quotation or invoice in the list: who it is for first, then how much and where it stands.
class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    required this.customer,
    required this.detail,
    required this.amount,
    required this.status,
    required this.onTap,
  });
  final String customer;
  final String detail;
  final String amount;
  final Widget status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RuledRow(
    title: customer,
    subtitle: detail,
    trailing: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(amount, style: Type.figure),
        const SizedBox(height: Gap.xs),
        status,
      ],
    ),
    onTap: onTap,
  );
}
